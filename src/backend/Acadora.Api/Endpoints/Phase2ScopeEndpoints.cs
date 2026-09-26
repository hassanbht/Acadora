using Acadora.Api.Authorization;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

public sealed record AssignStudentBranchDto(Guid BranchId);

/// <summary>
/// Phase 2 — scope-complete read paths that did not exist before:
/// <list type="bullet">
/// <item>P3 unassigned students: an explicit, minimal intake queue + audited assign-branch workflow (students with
/// no enrollment and no home branch are no longer visible through normal branch endpoints).</item>
/// <item>P4 placement tests: scoped list/detail (staff by branch scope, teacher only as assessor, student own,
/// guardian by HasEducationalAccess).</item>
/// <item>P5 renewal offers: scoped list (staff by class/branch scope, student own, guardian by HasFinancialAccess).</item>
/// </list>
/// Identity always comes from <see cref="IAccessScope"/>; ids in routes are target resources and are scope-checked.
/// </summary>
public static class Phase2ScopeEndpoints
{
    public static void MapPhase2ScopeEndpoints(this WebApplication app)
    {
        MapUnassignedStudents(app);
        MapPlacementReads(app);
        MapRenewalOfferReads(app);
    }

    // ── P3 ───────────────────────────────────────────────────────────────────────────────────────
    private static void MapUnassignedStudents(WebApplication app)
    {
        var people = app.MapGroup("/api/v1/people/students").WithTags("Unassigned Students (Phase 2)");

        // Minimal fields only (no national code / address / medical): enough to find and claim a fresh intake.
        people.MapGet("/unassigned", async (IAccessScope scope, AppDbContext db, string? q) =>
        {
            if (!FileAccessPolicy.IsStaff(scope))
                return PrivilegeGuard.Forbidden("scope.staff_required", "فقط کارکنان دارای دامنه شعبه/آموزشگاه");

            var unassigned = AccessScope.UnassignedStudentIds(db);
            var persons = await db.Persons.AsNoTracking()
                .Where(p => unassigned.Contains(p.Id))
                .OrderByDescending(p => p.CreatedAtUtc)
                .Take(500)
                .ToListAsync();
            if (!string.IsNullOrWhiteSpace(q))
            {
                var term = PersianTextNormalizer.NormalizeForSearch(q);
                persons = persons.Where(p => PersianTextNormalizer.NormalizeForSearch($"{p.FirstName} {p.LastName}").Contains(term)).ToList();
            }

            return Results.Ok(persons.Take(100).Select(p => new
            {
                personId = p.Id,
                fullName = $"{p.FirstName} {p.LastName}".Trim(),
                mobileLast4 = p.MobilePhone?.Value is { Length: >= 4 } m ? m[^4..] : null,
                createdAtUtc = p.CreatedAtUtc
            }));
        }).RequireCapability(AppPermissions.StudentsUpdate);

        // Claim / assign. Branch-scoped staff may assign only unassigned students and only to their own branches;
        // academy-wide staff may also move a home branch. Audited through AuditSaveChangesInterceptor (StudentProfile).
        people.MapPost("/{studentId:guid}/assign-branch", async (Guid studentId, AssignStudentBranchDto dto, IAccessScope scope, AppDbContext db) =>
        {
            if (!FileAccessPolicy.IsStaff(scope))
                return PrivilegeGuard.Forbidden("scope.staff_required", "فقط کارکنان دارای دامنه شعبه/آموزشگاه");
            if (dto.BranchId == Guid.Empty || !scope.CanAccessBranch(dto.BranchId) || !await db.Branches.AnyAsync(b => b.Id == dto.BranchId))
                return ScopeEndpointFilters.OutOfScope("branch.not_found", "شعبه یافت نشد");

            var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == studentId);
            if (profile == null)
                return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

            var isUnassigned = await AccessScope.UnassignedStudentIds(db).AnyAsync(id => id == studentId);
            if (!isUnassigned && !scope.IsAcademyWide)
            {
                // Already attributed: visible-in-scope staff get a clear conflict, everyone else the uniform 404.
                return await scope.CanAccessStudentAsync(db, studentId)
                    ? Results.Conflict(new { error = "student.already_assigned", message = "این هنرجو قبلاً به شعبه‌ای تخصیص یافته است" })
                    : ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");
            }

            var previous = profile.HomeBranchId;
            var result = profile.AssignHomeBranch(dto.BranchId);
            if (result.IsFailure)
                return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });
            await db.SaveChangesAsync();

            return Results.Ok(new { studentId, homeBranchId = profile.HomeBranchId, previousHomeBranchId = previous, message = "هنرجو به شعبه تخصیص یافت" });
        }).RequireCapability(AppPermissions.StudentsUpdate);
    }

    // ── P4 ───────────────────────────────────────────────────────────────────────────────────────
    /// <summary>Placement tests the caller may see; <c>null</c> = unrestricted (academy-wide).</summary>
    public static IQueryable<PlacementTest>? ScopedPlacements(AppDbContext db, IAccessScope scope)
    {
        if (scope.IsAcademyWide) return null;
        if (scope.IsTeacher)
        {
            var pid = scope.PersonId ?? Guid.Empty;
            return db.PlacementTests.Where(p => pid != Guid.Empty && p.AssessorTeacherPersonId == pid);
        }
        var students = scope.StudentIds(db, GuardianAccess.Educational);
        return students == null ? null : db.PlacementTests.Where(p => students.Contains(p.StudentPersonId));
    }

    public static async Task<bool> CanAccessPlacementAsync(AppDbContext db, IAccessScope scope, Guid placementId)
    {
        var scoped = ScopedPlacements(db, scope);
        return scoped == null
            ? await db.PlacementTests.AnyAsync(p => p.Id == placementId)
            : await scoped.AnyAsync(p => p.Id == placementId);
    }

    private static object PlacementJson(PlacementTest p) => new
    {
        id = p.Id,
        studentPersonId = p.StudentPersonId,
        courseId = p.CourseId,
        assessorTeacherPersonId = p.AssessorTeacherPersonId,
        testDateUtc = p.TestDateUtc,
        status = p.Status.ToString(),
        score = p.Score,
        recommendedCourseLevelId = p.RecommendedCourseLevelId,
        assessorNotes = p.AssessorNotes,
        feeTomans = p.Fee.ToTomans()
    };

    private static void MapPlacementReads(WebApplication app)
    {
        var placements = app.MapGroup("/api/v1/academic/placements").WithTags("Placement Tests").RequireAuthorization();

        placements.MapGet("", async (IAccessScope scope, AppDbContext db, Guid? studentPersonId) =>
        {
            var query = ScopedPlacements(db, scope) ?? db.PlacementTests;
            if (studentPersonId.HasValue) query = query.Where(p => p.StudentPersonId == studentPersonId.Value); // narrows only
            var list = await query.AsNoTracking().OrderByDescending(p => p.TestDateUtc).Take(500).ToListAsync();
            return Results.Ok(list.Select(PlacementJson));
        });

        placements.MapGet("/{id:guid}", async (Guid id, IAccessScope scope, AppDbContext db) =>
        {
            var query = ScopedPlacements(db, scope) ?? db.PlacementTests;
            var placement = await query.AsNoTracking().FirstOrDefaultAsync(p => p.Id == id);
            return placement == null
                ? ScopeEndpointFilters.OutOfScope("placement.not_found", "آزمون تعیین سطح یافت نشد")
                : Results.Ok(PlacementJson(placement));
        });
    }

    // ── P5 ───────────────────────────────────────────────────────────────────────────────────────
    /// <summary>Renewal offers the caller may see; <c>null</c> = unrestricted. Offers are financial (price/discount).</summary>
    public static IQueryable<RenewalOffer>? ScopedRenewalOffers(AppDbContext db, IAccessScope scope)
    {
        if (scope.IsAcademyWide) return null;
        if (scope.IsBranchScoped || scope.IsTeacher)
        {
            var classIds = scope.ClassGroupIds(db)!;
            return db.RenewalOffers.Where(o => classIds.Contains(o.CurrentClassGroupId));
        }
        var students = scope.StudentIds(db, GuardianAccess.Financial);
        return students == null ? null : db.RenewalOffers.Where(o => students.Contains(o.StudentId));
    }

    private static void MapRenewalOfferReads(WebApplication app)
    {
        var renewals = app.MapGroup("/api/v1/academic/renewals").WithTags("Renewal Engine").RequireAuthorization();

        renewals.MapGet("/offers", async (IAccessScope scope, AppDbContext db, ITenantContext tenant) =>
        {
            // Staff need crm.leads.read; students/guardians read their own offers through this same scoped query.
            if ((scope.IsBranchScoped || scope.IsAcademyWide || scope.IsTeacher) && !tenant.HasPermission(AppPermissions.CrmLeadsRead))
                return PrivilegeGuard.Forbidden("auth.forbidden", "مجوز مشاهده پیشنهادهای تمدید را ندارید");

            var query = ScopedRenewalOffers(db, scope) ?? db.RenewalOffers;
            var list = await query.AsNoTracking().OrderByDescending(o => o.OfferedAtUtc).Take(500).ToListAsync();
            return Results.Ok(list.Select(o => new
            {
                id = o.Id,
                studentId = o.StudentId,
                currentClassGroupId = o.CurrentClassGroupId,
                targetCourseId = o.TargetCourseId,
                targetClassGroupId = o.TargetClassGroupId,
                discountPercentage = o.DiscountPercentage,
                specialPriceTomans = o.SpecialPrice.ToTomans(),
                status = o.Status.ToString(),
                offeredAtUtc = o.OfferedAtUtc,
                expiresAtUtc = o.ExpiresAtUtc
            }));
        });
    }
}
