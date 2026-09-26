using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Primitives;

namespace Acadora.Api.Security;

/// <summary>
/// Phase 1 — object-level scope as reusable endpoint filters (instead of one-off checks in every handler).
/// Each filter reads the target id from the route (or, if absent there, from the query string), asks
/// <see cref="IAccessScope"/> whether the caller may act on it, and answers 404 when not — the same answer
/// as for a non-existent record, so ids of other people's data cannot be probed.
/// Capability checks (<c>RequireCapability</c>) still decide WHAT the caller may do; these decide ON WHICH record.
/// </summary>
public static class ScopeEndpointFilters
{
    /// <summary>
    /// Phase 2 (P6): marks an endpoint as data-scoped so tests can prove that no export/report/download route exists
    /// without a declared scope. Added automatically by every Require*Scope filter; handlers that check scope inside
    /// the handler (e.g. storage download via FileAccessPolicy) declare it with <see cref="DeclaresDataScope{TBuilder}"/>.
    /// </summary>
    public sealed record DataScopeMetadata(string Kind);

    public static TBuilder DeclaresDataScope<TBuilder>(this TBuilder builder, string how)
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata(how));

    public static TBuilder RequireStudentScope<TBuilder>(this TBuilder builder, string key = "studentId", GuardianAccess need = GuardianAccess.Any)
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Student")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            return await scope.CanAccessStudentAsync(db, id, need, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("student.not_found", "هنرجو یافت نشد");
        });

    public static TBuilder RequireClassScope<TBuilder>(this TBuilder builder, string key = "id")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Class")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            return await scope.CanAccessClassAsync(db, id, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("class.not_found", "کلاس یافت نشد");
        });

    public static TBuilder RequireSessionScope<TBuilder>(this TBuilder builder, string key = "sessionId")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Session")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            return await scope.CanAccessSessionAsync(db, id, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("session.not_found", "جلسه یافت نشد");
        });

    public static TBuilder RequireInvoiceScope<TBuilder>(this TBuilder builder, string key = "id")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Invoice")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            return await scope.CanAccessInvoiceAsync(db, id, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("invoice.not_found", "فاکتور یافت نشد");
        });

    public static TBuilder RequireEnrollmentScope<TBuilder>(this TBuilder builder, string key = "id")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Enrollment")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            return await scope.CanAccessEnrollmentAsync(db, id, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("enrollment.not_found", "ثبت‌نام یافت نشد");
        });

    /// <summary>Branch id in route/query must be one of the caller's branches (or caller is academy-wide).</summary>
    public static TBuilder RequireBranchScope<TBuilder>(this TBuilder builder, string key = "branchId")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Branch")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var scope = ctx.HttpContext.RequestServices.GetRequiredService<IAccessScope>();
            return scope.CanAccessBranch(id) ? await next(ctx) : OutOfScope("branch.not_found", "شعبه یافت نشد");
        });

    /// <summary>
    /// Target student taken from the request body (e.g. <c>dto.StudentPersonId</c>) must be in scope — used where the
    /// body names the student a write is about (feedback, waitlist, wallet, make-up, event registration...).
    /// For Student/Guardian callers this means "yourself / your linked child"; for staff, the branch/class scope.
    /// </summary>
    public static RouteHandlerBuilder RequireStudentScopeFromBody<TDto>(this RouteHandlerBuilder builder, Func<TDto, Guid?> selector, GuardianAccess need = GuardianAccess.Any) =>
        builder.WithMetadata(new DataScopeMetadata("Student")).AddEndpointFilter(async (ctx, next) =>
        {
            var dto = ctx.Arguments.OfType<TDto>().FirstOrDefault();
            if (dto == null) return await next(ctx);
            var id = selector(dto);
            var (scope, db) = Resolve(ctx.HttpContext);
            if (id is not { } studentId || studentId == Guid.Empty)
                return scope.IsAcademyWide ? await next(ctx) : OutOfScope("student.not_found", "هنرجو یافت نشد");
            return await scope.CanAccessStudentAsync(db, studentId, need, ctx.HttpContext.RequestAborted)
                ? await next(ctx)
                : OutOfScope("student.not_found", "هنرجو یافت نشد");
        });

    /// <summary>Homework assignment: its class must be in the caller's class scope.</summary>
    public static TBuilder RequireAssignmentScope<TBuilder>(this TBuilder builder, string key = "id")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Assignment")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            var classIds = scope.ClassGroupIds(db);
            if (classIds == null) return await next(ctx);
            var inScope = await db.HomeworkAssignments.AnyAsync(a => a.Id == id && classIds.Contains(a.ClassGroupId), ctx.HttpContext.RequestAborted);
            return inScope ? await next(ctx) : OutOfScope("assignment.not_found", "تکلیف یافت نشد");
        });

    /// <summary>Report card (ProgressReportCard): its class must be in the caller's class scope (H-14).</summary>
    public static TBuilder RequireReportCardScope<TBuilder>(this TBuilder builder, string key = "id")
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("ReportCard")).AddEndpointFilter(async (ctx, next) =>
        {
            if (!TryGetId(ctx.HttpContext, key, out var id)) return await next(ctx);
            var (scope, db) = Resolve(ctx.HttpContext);
            var classIds = scope.ClassGroupIds(db);
            if (classIds == null) return await next(ctx);
            var inScope = await db.ProgressReportCards.AnyAsync(r => r.Id == id && classIds.Contains(r.ClassGroupId), ctx.HttpContext.RequestAborted);
            return inScope ? await next(ctx) : OutOfScope("report_card.not_found", "کارنامه یافت نشد");
        });

    /// <summary>
    /// Academy-level aggregates (analytics, cashflow, custom reports, inter-branch settlement) that are not yet
    /// computed per branch: only academy-wide callers get them; branch-scoped staff get 403 instead of
    /// tenant-wide figures (fail-closed until each aggregate is made branch-aware).
    /// </summary>
    public static TBuilder RequireAcademyWideScope<TBuilder>(this TBuilder builder)
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("AcademyWide")).AddEndpointFilter(async (ctx, next) =>
        {
            var scope = ctx.HttpContext.RequestServices.GetRequiredService<IAccessScope>();
            return scope.IsAcademyWide
                ? await next(ctx)
                : PrivilegeGuard.Forbidden("scope.academy_wide_required", "این گزارش فقط در سطح کل آموزشگاه در دسترس است");
        });

    /// <summary>
    /// Phase 2 (P2): aggregate report computed server-side for the caller's scope — academy-wide, or restricted to
    /// assigned branches (a branch account with no assignment gets 403 rather than an empty-looking "zero" report).
    /// Teacher / family / scope-less accounts get 403: aggregates are never computed over their data.
    /// </summary>
    public static TBuilder RequireAggregateScope<TBuilder>(this TBuilder builder)
        where TBuilder : IEndpointConventionBuilder =>
        builder.WithMetadata(new DataScopeMetadata("Aggregate")).AddEndpointFilter(async (ctx, next) =>
        {
            var scope = ctx.HttpContext.RequestServices.GetRequiredService<IAccessScope>();
            if (scope.IsAcademyWide || (scope.IsBranchScoped && scope.BranchIds.Count > 0))
                return await next(ctx);
            return scope.IsBranchScoped
                ? PrivilegeGuard.Forbidden("scope.branch_assignment_required", "برای مشاهده گزارش، ابتدا باید شعبه‌ای به حساب شما تخصیص داده شود")
                : PrivilegeGuard.Forbidden("scope.aggregate_not_available", "این گزارش تجمیعی برای نوع حساب شما در دسترس نیست");
        });

    public static IResult OutOfScope(string code, string message) =>
        Results.NotFound(new { error = code, message });

    private static (IAccessScope Scope, AppDbContext Db) Resolve(HttpContext http) =>
        (http.RequestServices.GetRequiredService<IAccessScope>(), http.RequestServices.GetRequiredService<AppDbContext>());

    private static bool TryGetId(HttpContext http, string key, out Guid id)
    {
        id = Guid.Empty;
        if (http.Request.RouteValues.TryGetValue(key, out var routeValue) && routeValue != null)
            return Guid.TryParse(routeValue.ToString(), out id);
        if (http.Request.Query.TryGetValue(key, out StringValues q) && !StringValues.IsNullOrEmpty(q))
            return Guid.TryParse(q.ToString(), out id);
        return false;
    }
}
