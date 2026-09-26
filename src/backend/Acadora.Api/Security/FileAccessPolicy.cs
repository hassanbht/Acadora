using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>Where an uploaded file is attached, after the server has authorized the request.</summary>
public sealed record FileOwnershipDecision(Guid? OwnerPersonId, Guid? ClassGroupId, Guid? BranchId, StoredFileVisibility Visibility);

/// <summary>
/// Phase 2 (P0) — the single place that decides who may upload, read (download / preview / metadata / presigned URL)
/// and delete a stored file. It layers on <see cref="IAccessScope"/>; it never trusts storage file names, client ids
/// or request-body actor ids.
///
/// Read rules for a <see cref="StoredFileRecord"/> (tenant must always match):
/// <list type="bullet">
/// <item>The uploader can always read their own upload.</item>
/// <item><c>Academy</c> visibility — any authenticated user of the tenant.</item>
/// <item>Student-owned file — the student themself; a guardian through the link flag (financial categories need
/// HasFinancialAccess, everything else HasEducationalAccess); a teacher only for learning artefacts
/// (<see cref="TeacherReadableCategories"/>) of students actively enrolled in their classes; staff within their
/// branch/academy scope. <c>StaffOnly</c> hides the file from the student, guardians and teachers.</item>
/// <item>File owned by a non-student person (guardian/teacher/staff) — the owner, academy-wide staff, or branch staff
/// when the file is tagged with one of their branches.</item>
/// <item>Class file — anyone whose scope covers the class (teacher, enrolled students/guardians, branch staff);
/// <c>StaffOnly</c> class files — staff of that class's branch only.</item>
/// <item>Branch file — staff of that branch. Neither owner, class nor branch — academy-wide staff only.</item>
/// </list>
/// Delete: the uploader, or staff holding <c>files.manage</c> who can read the file. Always a soft delete.
/// </summary>
public static class FileAccessPolicy
{
    /// <summary>Learning artefacts a teacher may open for students enrolled in their classes (not identity/medical/finance papers).</summary>
    public static readonly IReadOnlySet<string> TeacherReadableCategories = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "assignments", "assignment", "homework", "submissions", "portfolio", "artworks", "artwork", "class-materials"
    };

    /// <summary>Categories that are financial papers — a guardian needs HasFinancialAccess for these.</summary>
    public static readonly IReadOnlySet<string> FinancialCategories = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "receipts", "receipt", "invoices", "invoice", "payments", "finance"
    };

    public static bool IsStaff(IAccessScope scope) => scope.IsAcademyWide || scope.IsBranchScoped;

    public static async Task<bool> CanReadAsync(StoredFileRecord file, IAccessScope scope, AppDbContext db, CancellationToken ct = default)
    {
        if (!scope.IsAuthenticated || file.TenantId != scope.TenantId || file.DeletedAtUtc != null)
            return false;
        if (file.UploadedByUserId == scope.UserId)
            return true;
        if (file.Visibility == StoredFileVisibility.Academy)
            return true;

        var staff = IsStaff(scope);
        if (file.Visibility == StoredFileVisibility.StaffOnly && !staff)
            return false;

        if (file.OwnerPersonId is { } owner)
        {
            if (owner == scope.PersonId)
                return file.Visibility != StoredFileVisibility.StaffOnly;

            var ownerIsStudent = await db.Persons.AnyAsync(p => p.Id == owner && p.Type == PersonType.Student, ct);
            if (ownerIsStudent)
            {
                if (staff)
                    return await scope.CanAccessStudentAsync(db, owner, GuardianAccess.Any, ct);
                if (scope.IsTeacher)
                    return TeacherReadableCategories.Contains(file.Category)
                           && await scope.CanAccessStudentAsync(db, owner, GuardianAccess.Educational, ct);
                if (scope.IsStudent || scope.IsGuardian)
                {
                    var need = FinancialCategories.Contains(file.Category) ? GuardianAccess.Financial : GuardianAccess.Educational;
                    return await scope.CanAccessStudentAsync(db, owner, need, ct);
                }
                return false;
            }

            if (scope.IsAcademyWide) return true;
            return scope.IsBranchScoped && file.BranchId is { } ownerBranch && scope.CanAccessBranch(ownerBranch);
        }

        if (file.ClassGroupId is { } classId)
        {
            if (file.Visibility == StoredFileVisibility.StaffOnly)
                return staff && await scope.CanAccessClassAsync(db, classId, ct);
            return await scope.CanAccessClassAsync(db, classId, ct);
        }

        if (file.BranchId is { } branchId)
            return staff && scope.CanAccessBranch(branchId);

        return scope.IsAcademyWide;
    }

    public static async Task<bool> CanDeleteAsync(StoredFileRecord file, IAccessScope scope, ITenantContext tenant, AppDbContext db, CancellationToken ct = default)
    {
        if (!scope.IsAuthenticated || file.TenantId != scope.TenantId || file.DeletedAtUtc != null)
            return false;
        if (file.UploadedByUserId == scope.UserId)
            return true;
        return tenant.HasPermission(AppPermissions.FilesManage) && IsStaff(scope) && await CanReadAsync(file, scope, db, ct);
    }

    /// <summary>
    /// Decides where a new upload is attached. The requested owner/class/branch are only *requests*: each is checked
    /// against the caller's scope, and family accounts can never create staff-only or academy-wide files.
    /// </summary>
    public static async Task<Result<FileOwnershipDecision>> DecideUploadAsync(
        IAccessScope scope, AppDbContext db,
        Guid? requestedOwnerPersonId, Guid? requestedClassGroupId, Guid? requestedBranchId, StoredFileVisibility? requestedVisibility,
        CancellationToken ct = default)
    {
        if (!scope.IsAuthenticated)
            return Error.Unauthorized("auth.required", "ورود الزامی است");

        var staff = IsStaff(scope);

        // Owner
        Guid? owner = requestedOwnerPersonId is { } o && o != Guid.Empty ? o : null;
        if (owner == null && (scope.IsStudent || scope.IsGuardian || scope.Kind == DataScopeKind.None))
            owner = scope.PersonId; // family / scope-less accounts upload their own files
        if (owner is { } ownerId && ownerId != scope.PersonId)
        {
            var ownerIsStudent = await db.Persons.AnyAsync(p => p.Id == ownerId && p.Type == PersonType.Student, ct);
            var allowed = ownerIsStudent
                ? !scope.IsStudent && await scope.CanAccessStudentAsync(db, ownerId, GuardianAccess.Educational, ct)
                : scope.IsAcademyWide && await db.Persons.AnyAsync(p => p.Id == ownerId, ct);
            if (!allowed)
                return Error.NotFound("person.not_found", "شخص یافت نشد");
        }

        // Class
        Guid? classId = requestedClassGroupId is { } c && c != Guid.Empty ? c : null;
        if (classId is { } cid && !await scope.CanAccessClassAsync(db, cid, ct))
            return Error.NotFound("class.not_found", "کلاس یافت نشد");

        // Branch (staff only)
        Guid? branchId = null;
        if (staff)
        {
            if (requestedBranchId is { } b && b != Guid.Empty)
            {
                if (!scope.CanAccessBranch(b))
                    return Error.NotFound("branch.not_found", "شعبه یافت نشد");
                branchId = b;
            }
            else if (scope.IsBranchScoped && scope.BranchIds.Count == 1 && owner == null && classId == null)
            {
                branchId = scope.BranchIds.First(); // internal file of a single-branch staff member stays visible to that branch
            }
        }

        // Visibility: family accounts can only create private files; StaffOnly requires staff.
        var visibility = requestedVisibility ?? StoredFileVisibility.Private;
        if (scope.IsStudent || scope.IsGuardian || scope.Kind == DataScopeKind.None)
            visibility = StoredFileVisibility.Private;
        else if (visibility == StoredFileVisibility.StaffOnly && !staff)
            return Error.Forbidden("storage.staff_only_requires_staff", "فقط کارکنان می‌توانند فایل «فقط کارکنان» ثبت کنند");

        return new FileOwnershipDecision(owner, classId, branchId, visibility);
    }
}
