using System.Security.Claims;
using Acadora.SharedKernel;

namespace Acadora.Api.Middleware;

public sealed class TenantMiddleware
{
    private readonly RequestDelegate _next;

    public TenantMiddleware(RequestDelegate next)
    {
        _next = next;
    }

    public async Task InvokeAsync(HttpContext context, TenantContext tenantContext)
    {
        var user = context.User;

        // 1. TenantId — Phase 1 (fail-closed, audit C-03):
        //    • درخواست احراز هویت‌شده: tenant فقط از Claim امضاشده «tid». هدر X-Tenant-Id هرگز آن را عوض نمی‌کند؛
        //      اگر هدر با Claim فرق کند درخواست ۴۰۳ می‌شود (قبلاً نبودِ Claim به هدر دلخواه کلاینت برمی‌گشت).
        //    • درخواست ناشناس (ارسال OTP، فرم‌های عمومی، ثبت‌نام در صورت فعال بودن): هدر فقط «آموزشگاه مقصد» را
        //      مشخص می‌کند و هیچ داده‌ای را بدون مجوز باز نمی‌کند؛ endpointهای ناشناس خودشان محدودند.
        var isAuthenticated = user.Identity?.IsAuthenticated == true;
        var tidClaim = user.FindFirst("tid")?.Value;
        var hasHeader = context.Request.Headers.TryGetValue("X-Tenant-Id", out var headerTid);
        if (isAuthenticated)
        {
            if (string.IsNullOrEmpty(tidClaim) || !Guid.TryParse(tidClaim, out var tenantId) || tenantId == Guid.Empty)
            {
                context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                await context.Response.WriteAsJsonAsync(new { error = "auth.tenant_claim_missing", message = "توکن فاقد آموزشگاه معتبر است" });
                return;
            }

            if (hasHeader && !string.IsNullOrWhiteSpace(headerTid) &&
                (!Guid.TryParse(headerTid, out var headerTenant) || headerTenant != tenantId))
            {
                context.Response.StatusCode = StatusCodes.Status403Forbidden;
                await context.Response.WriteAsJsonAsync(new { error = "tenant.mismatch", message = "آموزشگاه درخواست با آموزشگاه حساب کاربری مطابقت ندارد" });
                return;
            }

            tenantContext.TenantId = tenantId;
        }
        else if (hasHeader && Guid.TryParse(headerTid, out var parsedHeaderTid))
        {
            tenantContext.TenantId = parsedHeaderTid;
        }

        // 2. UserId
        var uidClaim = user.FindFirst("uid")?.Value ?? user.FindFirst(ClaimTypes.NameIdentifier)?.Value ?? user.FindFirst("sub")?.Value;
        if (!string.IsNullOrEmpty(uidClaim) && Guid.TryParse(uidClaim, out var userId))
        {
            tenantContext.UserId = userId;
        }

        // 3. Username
        tenantContext.Username = user.FindFirst("username")?.Value ?? user.FindFirst(ClaimTypes.Name)?.Value;

        // 4. Roles
        var roles = user.FindAll(ClaimTypes.Role).Concat(user.FindAll("role")).Concat(user.FindAll("roles"))
            .Select(c => c.Value)
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        tenantContext.Roles = roles;

        // 5. Permissions
        var permissions = user.FindAll("perm").Concat(user.FindAll("perms")).Concat(user.FindAll("cap"))
            .Select(c => c.Value.ToLowerInvariant())
            .ToHashSet();
        tenantContext.Permissions = permissions;

        // 6. Branch scope and PersonId are resolved from the database by AccessScopeMiddleware (Phase 1);
        //    the "branch"/"pid" claims are informational for clients and never widen access.

        await _next(context);
    }
}
