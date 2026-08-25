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
        // 1. Check JWT claim "tid" (TenantId)
        var user = context.User;
        var tidClaim = user.FindFirst("tid")?.Value;

        if (!string.IsNullOrEmpty(tidClaim) && Guid.TryParse(tidClaim, out var tenantId))
        {
            tenantContext.TenantId = tenantId;
        }
        else if (context.Request.Headers.TryGetValue("X-Tenant-Id", out var headerTid) && Guid.TryParse(headerTid, out var parsedHeaderTid))
        {
            tenantContext.TenantId = parsedHeaderTid;
        }

        // Check user id claim "sub" or "uid"
        var uidClaim = user.FindFirst("uid")?.Value ?? user.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        if (!string.IsNullOrEmpty(uidClaim) && Guid.TryParse(uidClaim, out var userId))
        {
            tenantContext.UserId = userId;
        }

        // Capabilities
        var capabilities = user.FindAll("cap").Select(c => c.Value).ToHashSet();
        tenantContext.Capabilities = capabilities;

        await _next(context);
    }
}
