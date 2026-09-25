using System.Security.Claims;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>
/// Phase 0 (SEC-04): جلوگیری از ارتقای دسترسی در مدیریت کاربران.
/// - فراخواننده فقط نقش‌هایی را می‌تواند اعطا کند که تمام دسترسی‌هایشان را خودش دارد.
/// - نقش مالک (<c>*</c>) را فقط مالک می‌تواند اعطا کند و حساب مالک را فقط مالک می‌تواند تغییر دهد.
/// - هیچ‌کس نقش یا وضعیت حساب خودش را از مدیریت کاربران تغییر نمی‌دهد.
/// - شناسه نقش باید متعلق به همان آموزشگاه باشد.
/// </summary>
public static class PrivilegeGuard
{
    public const string OwnerWildcard = "*";

    public static Guid? CallerUserId(ClaimsPrincipal user)
    {
        var sub = user.FindFirst("sub")?.Value ?? user.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return Guid.TryParse(sub, out var id) ? id : null;
    }

    public static HashSet<string> CallerPermissions(ClaimsPrincipal user) =>
        user.FindAll("perm").Select(c => c.Value).ToHashSet(StringComparer.Ordinal);

    /// <summary>توکن مالک، <c>*</c> را به کل فهرست AppPermissions.All باز می‌کند؛ پس مالک = داشتن همه آن‌ها.</summary>
    public static bool CallerIsOwner(ClaimsPrincipal user)
    {
        var perms = CallerPermissions(user);
        return AppPermissions.All.All(perms.Contains);
    }

    public static bool IsOwnerRole(AppRole role) => role.Permissions.Contains(OwnerWildcard);

    /// <summary>نقش‌ها را فقط از همان آموزشگاه بارگذاری می‌کند؛ اگر شناسه‌ای پیدا نشود null برمی‌گرداند.</summary>
    public static async Task<List<AppRole>?> LoadTenantRolesAsync(AppDbContext db, Guid tenantId, IEnumerable<Guid> roleIds)
    {
        var ids = roleIds.Distinct().ToList();
        if (ids.Count == 0) return new List<AppRole>();

        var roles = await db.Roles.Where(r => r.TenantId == tenantId && ids.Contains(r.Id)).ToListAsync();
        return roles.Count == ids.Count ? roles : null;
    }

    public static bool CanGrant(ClaimsPrincipal caller, IEnumerable<AppRole> roles)
    {
        var callerIsOwner = CallerIsOwner(caller);
        var callerPerms = CallerPermissions(caller);
        foreach (var role in roles)
        {
            if (IsOwnerRole(role))
            {
                if (!callerIsOwner) return false;
                continue;
            }
            if (!role.Permissions.All(callerPerms.Contains)) return false;
        }
        return true;
    }

    /// <summary>آیا فراخواننده اجازه تغییر (ویرایش، غیرفعال‌سازی، حذف، بازنشانی رمز) این کاربر را دارد؟</summary>
    public static async Task<bool> CanManageUserAsync(ClaimsPrincipal caller, AppDbContext db, AppUser target)
    {
        var targetRoles = await LoadTenantRolesAsync(db, target.TenantId, target.RoleIds)
            ?? await db.Roles.Where(r => r.TenantId == target.TenantId && target.RoleIds.Contains(r.Id)).ToListAsync();
        return CanGrant(caller, targetRoles);
    }

    public static IResult Forbidden(string code, string message) =>
        Results.Json(new { error = code, message }, statusCode: StatusCodes.Status403Forbidden);
}
