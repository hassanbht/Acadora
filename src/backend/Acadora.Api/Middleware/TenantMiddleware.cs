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

        // 1. TenantId
        var tidClaim = user.FindFirst("tid")?.Value ?? user.FindFirst("tenantId")?.Value ?? user.FindFirst("tenant_id")?.Value;
        if (!string.IsNullOrEmpty(tidClaim) && Guid.TryParse(tidClaim, out var tenantId))
        {
            tenantContext.TenantId = tenantId;
        }
        else if (context.Request.Headers.TryGetValue("X-Tenant-Id", out var headerTid) && Guid.TryParse(headerTid, out var parsedHeaderTid))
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

        // 6. Branch Scoping
        var allowedBranches = new HashSet<Guid>();
        foreach (var branchClaim in user.FindAll("branch").Concat(user.FindAll("branches")))
        {
            if (Guid.TryParse(branchClaim.Value, out var branchId))
            {
                allowedBranches.Add(branchId);
            }
        }
        tenantContext.AllowedBranchIds = allowedBranches;

        await _next(context);
    }
}
