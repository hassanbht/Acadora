namespace Acadora.SharedKernel;

public interface IClock
{
    DateTime UtcNow { get; }
}

public sealed class SystemClock : IClock
{
    public DateTime UtcNow => DateTime.UtcNow;
}

public interface ITenantContext
{
    /// <summary>
    /// Phase 1 (tenant fail-closed): TenantId خالی دیگر به معنای «همه tenantها» نیست. فقط کد سیستمی صریح
    /// (BackgroundServiceها، Seed هنگام Startup) این پرچم را روشن می‌کند تا Query Filterها دور زده شوند.
    /// </summary>
    bool IsSystemContext { get; }
    /// <summary>
    /// Phase 2 (P7): PostgreSQL RLS only — lets a reviewed anonymous endpoint (login, OTP, token refresh, onboarding,
    /// public certificate verification / showcase, payment callback, health) read across tenants at the database
    /// level, because it must find the tenant first. EF query filters are NOT affected (those handlers already use
    /// IgnoreQueryFilters with explicit predicates). Set per request by <c>AllowCrossTenantLookup()</c>; never for
    /// authenticated routes.
    /// </summary>
    bool AllowCrossTenantDbLookup { get; }
    Guid TenantId { get; }
    /// <summary>شخص (Person) کاربر احراز هویت‌شده — از دیتابیس/Claim، هرگز از بدنه درخواست.</summary>
    Guid? PersonId { get; }
    Guid? BranchId { get; }
    Guid? UserId { get; }
    string? Username { get; }
    IReadOnlySet<string> Roles { get; }
    IReadOnlySet<string> Permissions { get; }
    IReadOnlySet<Guid> AllowedBranchIds { get; }
    bool HasPermission(string permission);
    bool CanAccessBranch(Guid branchId);
}

public class TenantContext : ITenantContext
{
    public bool IsSystemContext { get; set; }
    public bool AllowCrossTenantDbLookup { get; set; }
    public Guid TenantId { get; set; }
    public Guid? PersonId { get; set; }
    /// <summary>
    /// true فقط وقتی دسترسی کاربر کل آموزشگاه است (مالک یا scope.all_branches) — توسط AccessScopeMiddleware تنظیم می‌شود.
    /// </summary>
    public bool HasAllBranchAccess { get; set; }
    public Guid? BranchId { get; set; }
    public Guid? UserId { get; set; }
    public string? Username { get; set; }
    public IReadOnlySet<string> Roles { get; set; } = new HashSet<string>();
    public IReadOnlySet<string> Permissions { get; set; } = new HashSet<string>();
    public IReadOnlySet<Guid> AllowedBranchIds { get; set; } = new HashSet<Guid>();

    public bool HasPermission(string permission)
    {
        // Owner or wildcard has all permissions
        if (Roles.Contains("AcademyOwner") || Permissions.Contains("*") || Permissions.Contains(permission))
            return true;

        return false;
    }

    public bool CanAccessBranch(Guid branchId)
    {
        // Phase 1 (H-01): قبلاً «بدون شعبه تخصیص‌یافته» = دسترسی به همه شعبه‌ها (fail-open) بود.
        // اکنون فقط کاربر کل‌آموزشگاهی یا کسی که شعبه صریحاً به او تخصیص یافته دسترسی دارد.
        if (IsSystemContext || HasAllBranchAccess || Roles.Contains("AcademyOwner")
            || Permissions.Contains("*") || Permissions.Contains(AppPermissions.ScopeAllBranches))
            return true;

        return AllowedBranchIds.Contains(branchId);
    }
}
