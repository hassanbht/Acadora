using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>
/// Phase 1 — Identity &amp; Access Scope. Answers "which data may this caller act on?", separately from
/// capabilities ("what may they do?"). Built once per authenticated request by <see cref="AccessScopeMiddleware"/>
/// from the authenticated user row in the database (never from request bodies or client headers).
/// </summary>
public enum DataScopeKind
{
    /// <summary>Authenticated, but no person-/branch-bound data (e.g. staff account without data permissions).</summary>
    None = 0,
    /// <summary>Owner or holder of <c>scope.all_branches</c>: every row of the caller's tenant.</summary>
    AcademyWide = 1,
    /// <summary>Staff restricted to explicitly assigned branches.</summary>
    Branch = 2,
    /// <summary>Teacher: assigned classes/sessions and students actively enrolled in them.</summary>
    Teacher = 3,
    /// <summary>Student: own records only.</summary>
    Student = 4,
    /// <summary>Guardian: students linked through GuardianStudentLink (per-relationship flags).</summary>
    Guardian = 5
}

/// <summary>Which GuardianStudentLink flag a guardian needs for a given kind of data.</summary>
public enum GuardianAccess
{
    /// <summary>Any link (identity/basic profile of the child).</summary>
    Any = 0,
    /// <summary>HasEducationalAccess — enrollments, classes, sessions, attendance.</summary>
    Educational = 1,
    /// <summary>HasFinancialAccess — invoices, installments, payments.</summary>
    Financial = 2
}

public interface IAccessScope
{
    bool IsAuthenticated { get; }
    Guid UserId { get; }
    Guid TenantId { get; }
    Guid? PersonId { get; }
    PersonType? PersonType { get; }
    IReadOnlyCollection<Guid> BranchIds { get; }
    DataScopeKind Kind { get; }
    IReadOnlyList<string> Warnings { get; }

    bool IsAcademyWide { get; }
    bool IsBranchScoped { get; }
    bool IsTeacher { get; }
    bool IsStudent { get; }
    bool IsGuardian { get; }

    bool CanAccessBranch(Guid branchId);

    /// <summary>Student person ids the caller may see; <c>null</c> = unrestricted within the tenant.</summary>
    IQueryable<Guid>? StudentIds(AppDbContext db, GuardianAccess need = GuardianAccess.Any);
    /// <summary>ClassGroup ids the caller may see; <c>null</c> = unrestricted within the tenant.</summary>
    IQueryable<Guid>? ClassGroupIds(AppDbContext db);
    /// <summary>ClassSession ids the caller may see; <c>null</c> = unrestricted within the tenant.</summary>
    IQueryable<Guid>? SessionIds(AppDbContext db);
    /// <summary>Enrollment ids the caller may see; <c>null</c> = unrestricted within the tenant.</summary>
    IQueryable<Guid>? EnrollmentIds(AppDbContext db);
    /// <summary>Phase 2: students allowed to contribute to aggregates (branch-exclusive); <c>null</c> = unrestricted.</summary>
    IQueryable<Guid>? AggregateStudentIds(AppDbContext db);
    /// <summary>
    /// Phase 3: invoices that contribute to the caller's financial aggregates. Registration invoices are attributed to
    /// the registration's branch (Invoice → Registration → Class → Branch), so a multi-branch student's revenue is
    /// split correctly; legacy invoices without a registration keep the Phase 2 exclusive student rule.
    /// </summary>
    IQueryable<Invoice> AggregateInvoices(AppDbContext db, IQueryable<Invoice> invoices);

    Task<bool> CanAccessStudentAsync(AppDbContext db, Guid studentPersonId, GuardianAccess need = GuardianAccess.Any, CancellationToken ct = default);
    Task<bool> CanAccessClassAsync(AppDbContext db, Guid classGroupId, CancellationToken ct = default);
    Task<bool> CanAccessSessionAsync(AppDbContext db, Guid sessionId, CancellationToken ct = default);
    Task<bool> CanAccessInvoiceAsync(AppDbContext db, Guid invoiceId, CancellationToken ct = default);
    Task<bool> CanAccessEnrollmentAsync(AppDbContext db, Guid enrollmentId, CancellationToken ct = default);
}

public sealed class AccessScope : IAccessScope
{
    // Permissions that make an account "staff" for data-scope purposes. Holding any of them without
    // scope.all_branches means branch scope. Teacher/Student/Guardian default roles hold none of them.
    public static readonly IReadOnlySet<string> StaffDataPermissions = new HashSet<string>
    {
        AppPermissions.StudentsRead, AppPermissions.StudentsCreate, AppPermissions.StudentsUpdate, AppPermissions.StudentsDelete,
        AppPermissions.GuardiansRead, AppPermissions.GuardiansManage,
        AppPermissions.TeachersRead, AppPermissions.TeachersManage, AppPermissions.StaffManage,
        AppPermissions.FinanceRead, AppPermissions.FinanceInvoicesManage, AppPermissions.FinanceCollect, AppPermissions.FinanceRefund,
        AppPermissions.ClassesManage, AppPermissions.ClassesSchedule, AppPermissions.SessionsManage, AppPermissions.AttendanceCorrect,
        AppPermissions.UsersRead, AppPermissions.UsersManage,
        AppPermissions.CrmLeadsRead, AppPermissions.CrmLeadsManage,
        AppPermissions.ReportsView, AppPermissions.ReportsFinance
    };

    private static readonly EnrollmentStatus[] ActiveEnrollmentStatuses = [EnrollmentStatus.PendingPayment, EnrollmentStatus.Confirmed];

    private readonly List<string> _warnings = new();
    private IReadOnlyCollection<Guid> _branchIds = Array.Empty<Guid>();

    public bool IsAuthenticated { get; private set; }
    public Guid UserId { get; private set; }
    public Guid TenantId { get; private set; }
    public Guid? PersonId { get; private set; }
    public PersonType? PersonType { get; private set; }
    public IReadOnlyCollection<Guid> BranchIds => _branchIds;
    public DataScopeKind Kind { get; private set; } = DataScopeKind.None;
    public IReadOnlyList<string> Warnings => _warnings;

    public bool IsAcademyWide => Kind == DataScopeKind.AcademyWide;
    public bool IsBranchScoped => Kind == DataScopeKind.Branch;
    public bool IsTeacher => Kind == DataScopeKind.Teacher;
    public bool IsStudent => Kind == DataScopeKind.Student;
    public bool IsGuardian => Kind == DataScopeKind.Guardian;

    /// <summary>
    /// Pure scope decision (unit-testable). Precedence:
    /// 1. Person type Student/Guardian → personal scope, whatever the role says (a family account can never become tenant-wide);
    /// 2. owner / scope.all_branches → academy-wide;
    /// 3. any staff data permission → branch scope (explicit assignments only; none assigned = no branch data);
    /// 4. teacher person/profile → assigned classes;
    /// 5. otherwise none.
    /// </summary>
    public static DataScopeKind Decide(PersonType? personType, bool hasTeacherProfile, IReadOnlySet<string> permissions)
    {
        if (personType == Modules.Core.Domain.PersonType.Student) return DataScopeKind.Student;
        if (personType == Modules.Core.Domain.PersonType.Guardian) return DataScopeKind.Guardian;
        if (permissions.Contains("*") || permissions.Contains(AppPermissions.ScopeAllBranches)) return DataScopeKind.AcademyWide;
        if (permissions.Any(StaffDataPermissions.Contains)) return DataScopeKind.Branch;
        if (personType == Modules.Core.Domain.PersonType.Teacher || hasTeacherProfile) return DataScopeKind.Teacher;
        return DataScopeKind.None;
    }

    internal void Initialize(Guid userId, Guid tenantId, Guid? personId, PersonType? personType,
        IEnumerable<Guid> branchIds, DataScopeKind kind)
    {
        IsAuthenticated = true;
        UserId = userId;
        TenantId = tenantId;
        PersonId = personId;
        PersonType = personType;
        Kind = kind;
        _branchIds = branchIds.Distinct().ToArray();

        if (personId == null)
            _warnings.Add("identity.person_not_linked");
        if (kind == DataScopeKind.Branch && _branchIds.Count == 0)
            _warnings.Add("scope.branch_assignment_required");
    }

    public bool CanAccessBranch(Guid branchId) => Kind switch
    {
        DataScopeKind.AcademyWide => true,
        DataScopeKind.Branch => _branchIds.Contains(branchId),
        _ => false
    };

    public IQueryable<Guid>? StudentIds(AppDbContext db, GuardianAccess need = GuardianAccess.Any)
    {
        var pid = PersonId ?? Guid.Empty;
        switch (Kind)
        {
            case DataScopeKind.AcademyWide:
                return null;
            case DataScopeKind.Branch:
            {
                var branchIds = _branchIds.ToList();
                var branchClassIds = db.ClassGroups.Where(c => branchIds.Contains(c.BranchId)).Select(c => c.Id);
                var inBranch = db.Enrollments.Where(e => branchClassIds.Contains(e.ClassGroupId)).Select(e => e.StudentPersonId);
                // Phase 2 (P3): branch membership = an enrollment in a class of the branch OR an explicit home branch
                // (StudentProfile.HomeBranchId, set through the audited assign-branch workflow). A student with
                // neither is "unassigned" and is NOT visible through normal branch endpoints any more — only through
                // GET /api/v1/people/students/unassigned (minimal fields) until staff assign a branch.
                // Phase 3: a registration in one of the branches (e.g. PendingPayment, not yet enrolled) also makes the
                // student visible to that branch's staff, who must be able to process it.
                var registeredInBranch = db.Registrations.Where(r => branchIds.Contains(r.BranchId)).Select(r => r.StudentPersonId);
                return db.StudentProfiles
                    .Where(s => inBranch.Contains(s.PersonId) || registeredInBranch.Contains(s.PersonId)
                                || (s.HomeBranchId != null && branchIds.Contains(s.HomeBranchId.Value)))
                    .Select(s => s.PersonId);
            }
            case DataScopeKind.Teacher:
            {
                if (need == GuardianAccess.Financial) return Empty(db);
                var classIds = TeacherClassIds(db, pid);
                return db.Enrollments
                    .Where(e => classIds.Contains(e.ClassGroupId) && ActiveEnrollmentStatuses.Contains(e.Status))
                    .Select(e => e.StudentPersonId);
            }
            case DataScopeKind.Student:
                return db.Persons.Where(p => p.Id == pid && p.Type == Modules.Core.Domain.PersonType.Student).Select(p => p.Id);
            case DataScopeKind.Guardian:
            {
                var links = db.GuardianStudentLinks.Where(l => l.GuardianPersonId == pid);
                links = need switch
                {
                    GuardianAccess.Educational => links.Where(l => l.HasEducationalAccess),
                    GuardianAccess.Financial => links.Where(l => l.HasFinancialAccess),
                    _ => links
                };
                return links.Select(l => l.StudentPersonId);
            }
            default:
                return Empty(db);
        }
    }

    public IQueryable<Guid>? ClassGroupIds(AppDbContext db)
    {
        var pid = PersonId ?? Guid.Empty;
        switch (Kind)
        {
            case DataScopeKind.AcademyWide:
                return null;
            case DataScopeKind.Branch:
            {
                var branchIds = _branchIds.ToList();
                return db.ClassGroups.Where(c => branchIds.Contains(c.BranchId)).Select(c => c.Id);
            }
            case DataScopeKind.Teacher:
                return TeacherClassIds(db, pid);
            case DataScopeKind.Student:
            case DataScopeKind.Guardian:
            {
                var students = StudentIds(db, GuardianAccess.Educational)!;
                return db.Enrollments
                    .Where(e => students.Contains(e.StudentPersonId) && e.Status != EnrollmentStatus.Cancelled)
                    .Select(e => e.ClassGroupId);
            }
            default:
                return EmptyClassIds(db);
        }
    }

    public IQueryable<Guid>? SessionIds(AppDbContext db)
    {
        var pid = PersonId ?? Guid.Empty;
        var classIds = ClassGroupIds(db);
        if (classIds == null) return null;
        if (Kind == DataScopeKind.Teacher)
        {
            // A substitute teacher operates only the substituted session, not the whole class.
            return db.ClassSessions
                .Where(s => classIds.Contains(s.ClassGroupId) || s.TeacherPersonId == pid || s.SubstituteTeacherPersonId == pid)
                .Select(s => s.Id);
        }
        return db.ClassSessions.Where(s => classIds.Contains(s.ClassGroupId)).Select(s => s.Id);
    }

    public IQueryable<Guid>? EnrollmentIds(AppDbContext db)
    {
        switch (Kind)
        {
            case DataScopeKind.AcademyWide:
                return null;
            case DataScopeKind.Branch:
            case DataScopeKind.Teacher:
            {
                // Staff/teacher see enrollments of the classes in their scope (not a student's enrollments elsewhere).
                var classIds = ClassGroupIds(db)!;
                return db.Enrollments.Where(e => classIds.Contains(e.ClassGroupId)).Select(e => e.Id);
            }
            case DataScopeKind.Student:
            case DataScopeKind.Guardian:
            {
                var students = StudentIds(db, GuardianAccess.Educational)!;
                return db.Enrollments.Where(e => students.Contains(e.StudentPersonId)).Select(e => e.Id);
            }
            default:
                return db.Enrollments.Where(e => false).Select(e => e.Id);
        }
    }

    /// <summary>
    /// Phase 2 (P2): students whose data may contribute to an AGGREGATE for this caller. For branch scope a student
    /// counts only when every non-cancelled enrollment is in an allowed branch (or, with no enrollment, the home
    /// branch is allowed) — so a student also enrolled in another branch never adds that branch's money/attendance
    /// to this branch's totals. Invoices have no branch/enrollment column, so this exclusive rule is what keeps
    /// Branch B revenue out of Branch A totals. <c>null</c> = unrestricted (academy-wide).
    /// </summary>
    public IQueryable<Guid>? AggregateStudentIds(AppDbContext db)
    {
        if (Kind == DataScopeKind.AcademyWide) return null;
        if (Kind != DataScopeKind.Branch) return StudentIds(db, GuardianAccess.Financial) ?? Empty(db);

        var branchIds = _branchIds.ToList();
        var outsideClassIds = db.ClassGroups.Where(c => !branchIds.Contains(c.BranchId)).Select(c => c.Id);
        var insideClassIds = db.ClassGroups.Where(c => branchIds.Contains(c.BranchId)).Select(c => c.Id);
        var liveEnrollments = db.Enrollments.Where(e => e.Status != EnrollmentStatus.Cancelled);
        var enrolledOutside = liveEnrollments.Where(e => outsideClassIds.Contains(e.ClassGroupId)).Select(e => e.StudentPersonId);
        var enrolledInside = liveEnrollments.Where(e => insideClassIds.Contains(e.ClassGroupId)).Select(e => e.StudentPersonId);
        var enrolledAnywhere = liveEnrollments.Select(e => e.StudentPersonId);
        return db.StudentProfiles
            .Where(s => !enrolledOutside.Contains(s.PersonId) &&
                        (enrolledInside.Contains(s.PersonId) ||
                         (!enrolledAnywhere.Contains(s.PersonId) && s.HomeBranchId != null && branchIds.Contains(s.HomeBranchId.Value))))
            .Select(s => s.PersonId);
    }

    public IQueryable<Invoice> AggregateInvoices(AppDbContext db, IQueryable<Invoice> invoices)
    {
        if (Kind == DataScopeKind.AcademyWide) return invoices;
        var legacyStudents = AggregateStudentIds(db) ?? Empty(db);
        if (Kind != DataScopeKind.Branch)
            return invoices.Where(i => legacyStudents.Contains(i.StudentPersonId));
        var branchIds = _branchIds.ToList();
        var branchRegistrations = db.Registrations.Where(r => branchIds.Contains(r.BranchId)).Select(r => r.Id);
        return invoices.Where(i => (i.RegistrationId != null && branchRegistrations.Contains(i.RegistrationId.Value))
                                   || (i.RegistrationId == null && legacyStudents.Contains(i.StudentPersonId)));
    }

    /// <summary>Phase 2 (P3): students with no enrollment and no home branch — not attributable to any branch.</summary>
    public static IQueryable<Guid> UnassignedStudentIds(AppDbContext db)
    {
        var enrolledAnywhere = db.Enrollments.Select(e => e.StudentPersonId);
        return db.StudentProfiles
            .Where(s => s.HomeBranchId == null && !enrolledAnywhere.Contains(s.PersonId))
            .Select(s => s.PersonId);
    }

    public async Task<bool> CanAccessEnrollmentAsync(AppDbContext db, Guid enrollmentId, CancellationToken ct = default)
    {
        var ids = EnrollmentIds(db);
        if (ids == null) return true;
        return await ids.AnyAsync(id => id == enrollmentId, ct);
    }

    public async Task<bool> CanAccessStudentAsync(AppDbContext db, Guid studentPersonId, GuardianAccess need = GuardianAccess.Any, CancellationToken ct = default)
    {
        var ids = StudentIds(db, need);
        if (ids == null) return true;
        return await ids.AnyAsync(id => id == studentPersonId, ct);
    }

    public async Task<bool> CanAccessClassAsync(AppDbContext db, Guid classGroupId, CancellationToken ct = default)
    {
        var ids = ClassGroupIds(db);
        if (ids == null) return true;
        return await ids.AnyAsync(id => id == classGroupId, ct);
    }

    public async Task<bool> CanAccessSessionAsync(AppDbContext db, Guid sessionId, CancellationToken ct = default)
    {
        var ids = SessionIds(db);
        if (ids == null) return true;
        return await ids.AnyAsync(id => id == sessionId, ct);
    }

    public async Task<bool> CanAccessInvoiceAsync(AppDbContext db, Guid invoiceId, CancellationToken ct = default)
    {
        var students = StudentIds(db, GuardianAccess.Financial);
        if (students == null) return true;
        return await db.Invoices.AnyAsync(i => i.Id == invoiceId && students.Contains(i.StudentPersonId), ct);
    }

    private static IQueryable<Guid> TeacherClassIds(AppDbContext db, Guid pid) =>
        db.ClassGroups
            .Where(c => pid != Guid.Empty && (c.TeacherPersonId == pid || c.AssistantTeacherPersonId == pid))
            .Select(c => c.Id);

    private static IQueryable<Guid> Empty(AppDbContext db) => db.Persons.Where(p => false).Select(p => p.Id);
    private static IQueryable<Guid> EmptyClassIds(AppDbContext db) => db.ClassGroups.Where(c => false).Select(c => c.Id);
}

/// <summary>
/// Phase 1: for authenticated requests, resolves the canonical identity (User → Person → Branches) from the
/// database and builds <see cref="IAccessScope"/>. A token whose user no longer exists, is deactivated or belongs
/// to another tenant is rejected here (closes the "deactivated user keeps an 8h access token" gap).
/// </summary>
public sealed class AccessScopeMiddleware
{
    private readonly RequestDelegate _next;

    public AccessScopeMiddleware(RequestDelegate next) => _next = next;

    public async Task InvokeAsync(HttpContext context, AccessScope scope, TenantContext tenantContext, AppDbContext db)
    {
        if (context.User.Identity?.IsAuthenticated != true)
        {
            await _next(context);
            return;
        }

        if (tenantContext.UserId is not { } userId || tenantContext.TenantId == Guid.Empty)
        {
            await Reject(context, StatusCodes.Status401Unauthorized, "auth.identity_incomplete", "هویت کاربر در توکن کامل نیست");
            return;
        }

        var tenantId = tenantContext.TenantId;
        // Entities (not projections): AssignedBranchIds is mapped through a backing field.
        var user = await db.Users.IgnoreQueryFilters().AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == userId && u.TenantId == tenantId && u.DeletedAtUtc == null, context.RequestAborted);

        if (user == null || !user.IsActive)
        {
            await Reject(context, StatusCodes.Status401Unauthorized, "auth.session_invalid", "حساب کاربری غیرفعال یا نامعتبر است");
            return;
        }

        Guid? personId = user.PersonId == Guid.Empty ? null : user.PersonId;
        PersonType? personType = null;
        var hasTeacherProfile = false;
        var branchIds = new HashSet<Guid>(user.AssignedBranchIds);

        if (personId is { } pid)
        {
            // Phase 2 (§31): person type + teacher-profile existence in ONE round trip (was two). Still per request —
            // nothing is cached across requests, so role/branch/deactivation changes apply on the next call.
            var personRow = await db.Persons.IgnoreQueryFilters().AsNoTracking()
                .Where(p => p.Id == pid && p.TenantId == tenantId && p.DeletedAtUtc == null)
                .Select(p => new
                {
                    p.Type,
                    HasTeacherProfile = db.TeacherProfiles.IgnoreQueryFilters()
                        .Any(t => t.PersonId == pid && t.TenantId == tenantId && t.DeletedAtUtc == null)
                })
                .FirstOrDefaultAsync(context.RequestAborted);
            personType = personRow?.Type;
            if (personRow == null)
            {
                personId = null; // person row missing / other tenant — treat as unlinked, never trust it
            }
            else
            {
                hasTeacherProfile = personRow.HasTeacherProfile;
                // Branch assignment is canonical on AppUser.AssignedBranchIds; the staff screen writes to
                // StaffProfile.AssignedBranchIds, so both are honoured.
                var staffProfile = await db.StaffProfiles.IgnoreQueryFilters().AsNoTracking()
                    .FirstOrDefaultAsync(s => s.PersonId == pid && s.TenantId == tenantId && s.DeletedAtUtc == null, context.RequestAborted);
                if (staffProfile != null) branchIds.UnionWith(staffProfile.AssignedBranchIds);
            }
        }

        // Only branches that really exist in this tenant count.
        if (branchIds.Count > 0)
        {
            var requested = branchIds.ToList();
            var valid = await db.Branches.IgnoreQueryFilters()
                .Where(b => requested.Contains(b.Id) && b.TenantId == tenantId && b.DeletedAtUtc == null)
                .Select(b => b.Id)
                .ToListAsync(context.RequestAborted);
            branchIds = valid.ToHashSet();
        }

        var kind = AccessScope.Decide(personType, hasTeacherProfile, tenantContext.Permissions);
        scope.Initialize(userId, tenantId, personId, personType, branchIds, kind);

        tenantContext.PersonId = personId;
        tenantContext.AllowedBranchIds = kind == DataScopeKind.Branch ? branchIds : new HashSet<Guid>();
        tenantContext.HasAllBranchAccess = kind == DataScopeKind.AcademyWide;

        await _next(context);
    }

    private static Task Reject(HttpContext context, int status, string code, string message)
    {
        context.Response.StatusCode = status;
        return context.Response.WriteAsJsonAsync(new { error = code, message });
    }
}
