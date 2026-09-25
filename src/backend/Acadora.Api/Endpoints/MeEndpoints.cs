using Acadora.Api.Authorization;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

/// <summary>
/// Phase 1 — self-service endpoints. The caller's identity (user → person) always comes from the
/// authenticated token + database (<see cref="IAccessScope"/>); none of these routes accepts a userId,
/// personId or studentId that decides WHO the caller is. The only ids in routes are target resources
/// (a guardian's child, a teacher's class), and each is checked against the caller's scope.
/// Denials on a specific object return 404 so that the existence of other people's records is not revealed.
/// </summary>
public static class MeEndpoints
{
    private static readonly EnrollmentStatus[] ActiveEnrollmentStatuses = [EnrollmentStatus.PendingPayment, EnrollmentStatus.Confirmed];

    public static void MapMeEndpoints(this WebApplication app)
    {
        var me = app.MapGroup("/api/v1/me").WithTags("Me (self-service, Phase 1)").RequireAuthorization();

        me.MapGet("", async (IAccessScope scope, ITenantContext tenant, AppDbContext db) =>
        {
            var person = scope.PersonId is { } pid
                ? await db.Persons.AsNoTracking().Where(p => p.Id == pid).Select(p => new { p.FirstName, p.LastName, p.PhotoUrl }).FirstOrDefaultAsync()
                : null;
            return Results.Ok(new
            {
                userId = scope.UserId,
                tenantId = scope.TenantId,
                personId = scope.PersonId,
                personType = scope.PersonType?.ToString(),
                fullName = person == null ? null : $"{person.FirstName} {person.LastName}".Trim(),
                photoUrl = person?.PhotoUrl,
                username = tenant.Username,
                roles = tenant.Roles,
                permissions = tenant.Permissions,
                dataScope = scope.Kind.ToString(),
                branchIds = scope.BranchIds,
                warnings = scope.Warnings
            });
        }).WithName("GetMe");

        // ── Student ──────────────────────────────────────────────────────────────────────────────
        me.MapGet("/student", async (IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsStudent || scope.PersonId is not { } pid) return NotAStudent();
            return Results.Ok(await StudentProfileDtoAsync(db, pid));
        }).WithName("GetMyStudentProfile");

        me.MapGet("/student/enrollments", async (IAccessScope scope, AppDbContext db) =>
            !scope.IsStudent || scope.PersonId is not { } pid ? NotAStudent() : Results.Ok(await EnrollmentsAsync(db, [pid])));

        me.MapGet("/student/sessions", async (DateTime? fromUtc, DateTime? toUtc, IAccessScope scope, AppDbContext db, IClock clock) =>
            !scope.IsStudent || scope.PersonId is not { } pid ? NotAStudent() : Results.Ok(await StudentSessionsAsync(db, pid, fromUtc, toUtc, clock)));

        me.MapGet("/student/attendance", async (IAccessScope scope, AppDbContext db) =>
            !scope.IsStudent || scope.PersonId is not { } pid ? NotAStudent() : Results.Ok(await AttendanceAsync(db, pid)));

        me.MapGet("/student/invoices", async (IAccessScope scope, AppDbContext db) =>
            !scope.IsStudent || scope.PersonId is not { } pid ? NotAStudent() : Results.Ok(await InvoicesAsync(db, [pid])));

        me.MapGet("/student/invoices/{invoiceId:guid}", async (Guid invoiceId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsStudent || scope.PersonId is not { } pid) return NotAStudent();
            var list = await InvoicesAsync(db, [pid], invoiceId);
            return list.Count == 0 ? InvoiceNotFound() : Results.Ok(list[0]);
        });

        // ── Guardian ─────────────────────────────────────────────────────────────────────────────
        me.MapGet("/guardian", async (IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian || scope.PersonId is not { } pid) return NotAGuardian();
            var guardian = await db.Persons.AsNoTracking().Where(p => p.Id == pid)
                .Select(p => new { p.Id, p.FirstName, p.LastName, p.PhotoUrl }).FirstAsync();
            var children = await (from l in db.GuardianStudentLinks.AsNoTracking()
                                  join p in db.Persons.AsNoTracking() on l.StudentPersonId equals p.Id
                                  where l.GuardianPersonId == pid
                                  orderby l.PriorityOrder
                                  select new
                                  {
                                      studentPersonId = p.Id,
                                      fullName = p.FirstName + " " + p.LastName,
                                      photoUrl = p.PhotoUrl,
                                      relationship = l.Relationship,
                                      isPrimaryContact = l.IsPrimaryContact,
                                      canPickup = l.CanPickup,
                                      canViewEducational = l.HasEducationalAccess,
                                      canViewFinancial = l.HasFinancialAccess
                                  }).ToListAsync();
            return Results.Ok(new
            {
                personId = guardian.Id,
                fullName = $"{guardian.FirstName} {guardian.LastName}".Trim(),
                photoUrl = guardian.PhotoUrl,
                children
            });
        }).WithName("GetMyGuardianProfile");

        me.MapGet("/guardian/children/{studentId:guid}", async (Guid studentId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            if (!await scope.CanAccessStudentAsync(db, studentId)) return ChildNotFound();
            return Results.Ok(await StudentProfileDtoAsync(db, studentId));
        });

        me.MapGet("/guardian/children/{studentId:guid}/enrollments", async (Guid studentId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            if (!await scope.CanAccessStudentAsync(db, studentId, GuardianAccess.Educational)) return ChildNotFound();
            return Results.Ok(await EnrollmentsAsync(db, [studentId]));
        });

        me.MapGet("/guardian/children/{studentId:guid}/sessions", async (Guid studentId, DateTime? fromUtc, DateTime? toUtc, IAccessScope scope, AppDbContext db, IClock clock) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            if (!await scope.CanAccessStudentAsync(db, studentId, GuardianAccess.Educational)) return ChildNotFound();
            return Results.Ok(await StudentSessionsAsync(db, studentId, fromUtc, toUtc, clock));
        });

        me.MapGet("/guardian/children/{studentId:guid}/attendance", async (Guid studentId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            if (!await scope.CanAccessStudentAsync(db, studentId, GuardianAccess.Educational)) return ChildNotFound();
            return Results.Ok(await AttendanceAsync(db, studentId));
        });

        me.MapGet("/guardian/children/{studentId:guid}/invoices", async (Guid studentId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            if (!await scope.CanAccessStudentAsync(db, studentId, GuardianAccess.Financial)) return ChildNotFound();
            return Results.Ok(await InvoicesAsync(db, [studentId]));
        });

        me.MapGet("/guardian/invoices", async (IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            var studentIds = await scope.StudentIds(db, GuardianAccess.Financial)!.ToListAsync();
            return Results.Ok(await InvoicesAsync(db, studentIds));
        });

        me.MapGet("/guardian/invoices/{invoiceId:guid}", async (Guid invoiceId, IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsGuardian) return NotAGuardian();
            var studentIds = await scope.StudentIds(db, GuardianAccess.Financial)!.ToListAsync();
            var list = await InvoicesAsync(db, studentIds, invoiceId);
            return list.Count == 0 ? InvoiceNotFound() : Results.Ok(list[0]);
        });

        // ── Teacher ──────────────────────────────────────────────────────────────────────────────
        me.MapGet("/teacher", async (IAccessScope scope, AppDbContext db) =>
        {
            if (scope.PersonId is not { } pid || !await IsTeacherPersonAsync(db, scope, pid)) return NotATeacher();
            var person = await db.Persons.AsNoTracking().Where(p => p.Id == pid)
                .Select(p => new { p.Id, p.FirstName, p.LastName, p.PhotoUrl }).FirstAsync();
            var profile = await db.TeacherProfiles.AsNoTracking().FirstOrDefaultAsync(t => t.PersonId == pid);
            var classCount = await db.ClassGroups.CountAsync(c => c.TeacherPersonId == pid || c.AssistantTeacherPersonId == pid);
            return Results.Ok(new
            {
                personId = person.Id,
                fullName = $"{person.FirstName} {person.LastName}".Trim(),
                photoUrl = person.PhotoUrl,
                status = profile?.Status.ToString(),
                bio = profile?.Bio,
                skills = profile?.Skills ?? Array.Empty<string>(),
                assignedBranchIds = profile?.AssignedBranchIds ?? Array.Empty<Guid>(),
                assignedClassCount = classCount
            });
        }).WithName("GetMyTeacherProfile");

        me.MapGet("/teacher/classes", async (IAccessScope scope, AppDbContext db) =>
        {
            if (scope.PersonId is not { } pid || !await IsTeacherPersonAsync(db, scope, pid)) return NotATeacher();
            var classes = await db.ClassGroups.AsNoTracking()
                .Where(c => c.TeacherPersonId == pid || c.AssistantTeacherPersonId == pid)
                .OrderBy(c => c.StartDateUtc)
                .Select(c => new
                {
                    c.Id, c.Title, c.Code, c.BranchId, c.CourseLevelId, c.RoomId,
                    status = c.Status.ToString(), c.StartDateUtc, c.EndDateUtc, c.MaxCapacity,
                    isAssistant = c.AssistantTeacherPersonId == pid && c.TeacherPersonId != pid,
                    activeStudents = db.Enrollments.Count(e => e.ClassGroupId == c.Id && ActiveEnrollmentStatuses.Contains(e.Status))
                })
                .ToListAsync();
            return Results.Ok(classes);
        });

        me.MapGet("/teacher/sessions", async (DateTime? fromUtc, DateTime? toUtc, IAccessScope scope, AppDbContext db, IClock clock) =>
        {
            if (scope.PersonId is not { } pid || !await IsTeacherPersonAsync(db, scope, pid)) return NotATeacher();
            var (windowFrom, windowTo) = Window(fromUtc, toUtc, clock);
            var classIds = db.ClassGroups.Where(c => c.TeacherPersonId == pid || c.AssistantTeacherPersonId == pid).Select(c => c.Id);
            var sessions = await (from s in db.ClassSessions.AsNoTracking()
                                  join c in db.ClassGroups.AsNoTracking() on s.ClassGroupId equals c.Id
                                  where (classIds.Contains(s.ClassGroupId) || s.TeacherPersonId == pid || s.SubstituteTeacherPersonId == pid)
                                        && s.ScheduledStartUtc >= windowFrom && s.ScheduledStartUtc < windowTo
                                  orderby s.ScheduledStartUtc
                                  select new
                                  {
                                      s.Id, s.ClassGroupId, classTitle = c.Title, s.SessionNumber,
                                      s.ScheduledStartUtc, s.ScheduledEndUtc, status = s.Status.ToString(),
                                      s.RoomName, s.Topic,
                                      isSubstitute = s.SubstituteTeacherPersonId == pid,
                                      isFinalized = s.FinalizedAtUtc != null
                                  }).ToListAsync();
            return Results.Ok(sessions);
        });

        me.MapGet("/teacher/classes/{classId:guid}/students", async (Guid classId, IAccessScope scope, AppDbContext db) =>
        {
            if (scope.PersonId is not { } pid || !await IsTeacherPersonAsync(db, scope, pid)) return NotATeacher();
            var owns = await db.ClassGroups.AnyAsync(c => c.Id == classId && (c.TeacherPersonId == pid || c.AssistantTeacherPersonId == pid));
            if (!owns) return Results.NotFound(new { error = "class.not_found", message = "کلاس یافت نشد" });
            // Roster DTO: name/photo only — no phone, national code, address or financial data.
            var roster = await (from e in db.Enrollments.AsNoTracking()
                                join p in db.Persons.AsNoTracking() on e.StudentPersonId equals p.Id
                                where e.ClassGroupId == classId && ActiveEnrollmentStatuses.Contains(e.Status)
                                orderby p.LastName
                                select new { studentPersonId = p.Id, fullName = p.FirstName + " " + p.LastName, p.PhotoUrl, enrollmentStatus = e.Status.ToString() })
                               .ToListAsync();
            return Results.Ok(roster);
        });

        // ── Identity review (owner/admin): accounts that cannot be scoped safely ───────────────────
        app.MapGet("/api/v1/admin/identity-review", async (AppDbContext db, ITenantContext tenant) =>
        {
            var users = await db.Users.AsNoTracking().Where(u => u.TenantId == tenant.TenantId).ToListAsync();
            var personIds = users.Select(u => u.PersonId).Distinct().ToList();
            var persons = await db.Persons.AsNoTracking().Where(p => personIds.Contains(p.Id))
                .Select(p => new { p.Id, p.Type, p.FirstName, p.LastName }).ToDictionaryAsync(p => p.Id);
            var staffBranches = await db.StaffProfiles.AsNoTracking().Where(s => personIds.Contains(s.PersonId)).ToListAsync();
            var roleIds = users.SelectMany(u => u.RoleIds).Distinct().ToList();
            var roles = await db.Roles.AsNoTracking().Where(r => roleIds.Contains(r.Id)).ToListAsync();
            var branchIds = await db.Branches.AsNoTracking().Select(b => b.Id).ToListAsync();

            var items = new List<object>();
            foreach (var u in users)
            {
                var issues = new List<string>();
                persons.TryGetValue(u.PersonId, out var person);
                if (person == null) issues.Add("identity.person_not_linked");
                var perms = roles.Where(r => u.RoleIds.Contains(r.Id)).SelectMany(r => r.Permissions)
                    .Select(p => p == "*" ? "*" : p).ToHashSet();
                if (perms.Contains("*")) perms.UnionWith(AppPermissions.All);
                var hasTeacherProfile = person != null && person.Type == PersonType.Teacher;
                var kind = AccessScope.Decide(person?.Type, hasTeacherProfile, perms);
                var assigned = u.AssignedBranchIds
                    .Concat(staffBranches.Where(s => s.PersonId == u.PersonId).SelectMany(s => s.AssignedBranchIds))
                    .Where(branchIds.Contains).Distinct().ToList();
                if (kind == DataScopeKind.Branch && assigned.Count == 0) issues.Add("scope.branch_assignment_required");
                if (u.RoleIds.Count == 0) issues.Add("role.none_assigned");
                if (issues.Count == 0) continue;
                items.Add(new
                {
                    userId = u.Id,
                    username = u.Username,
                    fullName = person == null ? null : $"{person.FirstName} {person.LastName}".Trim(),
                    personType = person?.Type.ToString(),
                    isActive = u.IsActive,
                    dataScope = kind.ToString(),
                    issues
                });
            }
            return Results.Ok(new { count = items.Count, items });
        }).WithTags("Me (self-service, Phase 1)").RequireCapability(AppPermissions.UsersManage);
    }

    private static IResult NotAStudent() => Results.NotFound(new { error = "me.not_student", message = "حساب شما به پرونده هنرجو متصل نیست" });
    private static IResult NotAGuardian() => Results.NotFound(new { error = "me.not_guardian", message = "حساب شما به پرونده ولی متصل نیست" });
    private static IResult NotATeacher() => Results.NotFound(new { error = "me.not_teacher", message = "حساب شما به پرونده مدرس متصل نیست" });
    private static IResult ChildNotFound() => Results.NotFound(new { error = "guardian.child_not_found", message = "هنرجوی مورد نظر در فهرست فرزندان شما نیست" });
    private static IResult InvoiceNotFound() => Results.NotFound(new { error = "invoice.not_found", message = "فاکتور یافت نشد" });

    private static async Task<bool> IsTeacherPersonAsync(AppDbContext db, IAccessScope scope, Guid pid) =>
        scope.PersonType == PersonType.Teacher || await db.TeacherProfiles.AnyAsync(t => t.PersonId == pid);

    private static (DateTime From, DateTime To) Window(DateTime? fromUtc, DateTime? toUtc, IClock clock)
    {
        var from = fromUtc ?? clock.UtcNow.Date.AddDays(-7);
        var to = toUtc ?? clock.UtcNow.Date.AddDays(31);
        if (to <= from || (to - from).TotalDays > 366) to = from.AddDays(31);
        return (from, to);
    }

    /// <summary>Student-facing profile: excludes InternalNotes, national code and staff-only fields.</summary>
    private static async Task<object> StudentProfileDtoAsync(AppDbContext db, Guid studentPersonId)
    {
        var person = await db.Persons.AsNoTracking().FirstAsync(p => p.Id == studentPersonId);
        var profile = await db.StudentProfiles.AsNoTracking().FirstOrDefaultAsync(s => s.PersonId == studentPersonId);
        return new
        {
            personId = person.Id,
            firstName = person.FirstName,
            lastName = person.LastName,
            fullName = person.FullName,
            photoUrl = person.PhotoUrl,
            birthDateUtc = person.BirthDateUtc,
            mobilePhone = person.MobilePhone?.Value,
            email = person.Email,
            status = profile?.Status.ToString(),
            schoolName = profile?.SchoolName,
            gradeLevel = profile?.GradeLevel,
            mediaConsent = profile?.MediaConsent.ToString()
        };
    }

    private static async Task<List<object>> EnrollmentsAsync(AppDbContext db, List<Guid> studentIds)
    {
        var rows = await (from e in db.Enrollments.AsNoTracking()
                          join c in db.ClassGroups.AsNoTracking() on e.ClassGroupId equals c.Id
                          where studentIds.Contains(e.StudentPersonId)
                          orderby e.EnrolledAtUtc descending
                          select new { e, c.Title, c.Code, c.BranchId, c.StartDateUtc, c.EndDateUtc, ClassStatus = c.Status })
                         .ToListAsync();
        return rows.Select(r => (object)new
        {
            enrollmentId = r.e.Id,
            studentPersonId = r.e.StudentPersonId,
            classGroupId = r.e.ClassGroupId,
            classTitle = r.Title,
            classCode = r.Code,
            branchId = r.BranchId,
            classStartDateUtc = r.StartDateUtc,
            classEndDateUtc = r.EndDateUtc,
            classStatus = r.ClassStatus.ToString(),
            status = r.e.Status.ToString(),
            enrolledAtUtc = r.e.EnrolledAtUtc,
            totalSessionsAllocated = r.e.TotalSessionsAllocated,
            finalTuitionTomans = r.e.FinalTuitionAmount.ToTomans()
        }).ToList();
    }

    private static async Task<object> StudentSessionsAsync(AppDbContext db, Guid studentPersonId, DateTime? fromUtc, DateTime? toUtc, IClock clock)
    {
        var (windowFrom, windowTo) = Window(fromUtc, toUtc, clock);
        var classIds = db.Enrollments
            .Where(e => e.StudentPersonId == studentPersonId && e.Status != EnrollmentStatus.Cancelled)
            .Select(e => e.ClassGroupId);
        return await (from s in db.ClassSessions.AsNoTracking()
                      join c in db.ClassGroups.AsNoTracking() on s.ClassGroupId equals c.Id
                      where classIds.Contains(s.ClassGroupId) && s.ScheduledStartUtc >= windowFrom && s.ScheduledStartUtc < windowTo
                      orderby s.ScheduledStartUtc
                      select new
                      {
                          sessionId = s.Id, s.ClassGroupId, classTitle = c.Title, s.SessionNumber,
                          s.ScheduledStartUtc, s.ScheduledEndUtc, status = s.Status.ToString(), s.RoomName, s.Topic, s.Homework
                      }).ToListAsync();
    }

    private static async Task<object> AttendanceAsync(AppDbContext db, Guid studentPersonId)
    {
        return await (from a in db.AttendanceRecords.AsNoTracking()
                      join s in db.ClassSessions.AsNoTracking() on a.ClassSessionId equals s.Id
                      join c in db.ClassGroups.AsNoTracking() on s.ClassGroupId equals c.Id
                      where a.StudentPersonId == studentPersonId
                      orderby s.ScheduledStartUtc descending
                      select new
                      {
                          attendanceId = a.Id, sessionId = s.Id, s.ClassGroupId, classTitle = c.Title, s.SessionNumber,
                          s.ScheduledStartUtc, status = a.Status.ToString(), a.LateMinutes, a.ExcusedReason,
                          a.CheckInAtUtc, a.CheckOutAtUtc
                      }).ToListAsync();
    }

    private static async Task<List<object>> InvoicesAsync(AppDbContext db, List<Guid> studentIds, Guid? onlyInvoiceId = null)
    {
        var query = db.Invoices.AsNoTracking().Where(i => studentIds.Contains(i.StudentPersonId));
        if (onlyInvoiceId is { } id) query = query.Where(i => i.Id == id);
        var invoices = await query.OrderByDescending(i => i.IssuedAtUtc).ToListAsync();
        var invoiceIds = invoices.Select(i => i.Id).ToList();
        var installments = await db.Installments.AsNoTracking().Where(x => invoiceIds.Contains(x.InvoiceId)).ToListAsync();
        return invoices.Select(i => (object)new
        {
            invoiceId = i.Id,
            studentPersonId = i.StudentPersonId,
            invoiceNumber = i.InvoiceNumber,
            status = i.Status.ToString(),
            issuedAtUtc = i.IssuedAtUtc,
            dueDateUtc = i.DueDateUtc,
            totalTomans = i.TotalAmount.ToTomans(),
            discountTomans = i.DiscountAmount.ToTomans(),
            paidTomans = i.PaidAmount.ToTomans(),
            remainingTomans = i.RemainingAmount.ToTomans(),
            installments = installments.Where(x => x.InvoiceId == i.Id).OrderBy(x => x.InstallmentNumber).Select(x => new
            {
                installmentId = x.Id,
                x.InstallmentNumber,
                x.DueDateUtc,
                amountTomans = x.Amount.ToTomans(),
                paidTomans = x.PaidAmount.ToTomans(),
                penaltyTomans = x.PenaltyAmount.ToTomans(),
                status = x.Status.ToString(),
                x.PaidAtUtc
            })
        }).ToList();
    }
}
