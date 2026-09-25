using Microsoft.AspNetCore.Authorization;
using Microsoft.Extensions.Options;

namespace Acadora.Api.Authorization;

/// <summary>
/// Authorization requirement satisfied when the caller's JWT carries a "perm" claim
/// equal to <see cref="Permission"/>. Values come from Acadora.SharedKernel.AppPermissions;
/// "perm" claims are issued at login from the user's real AppRole.Permissions (see
/// Program.cs ResolveRoleAndPermissionsAsync — a role's "*" wildcard is already expanded
/// to the full AppPermissions.All list there, so no wildcard handling is needed here).
/// </summary>
public sealed class CapabilityRequirement : IAuthorizationRequirement
{
    public string Permission { get; }

    /// <summary>هر یک از این دسترسی‌ها کافی است (policy "perm:a|b").</summary>
    public IReadOnlyList<string> AnyOf { get; }

    public CapabilityRequirement(string permission)
    {
        Permission = permission;
        AnyOf = permission.Split('|', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
    }
}

public sealed class CapabilityAuthorizationHandler : AuthorizationHandler<CapabilityRequirement>
{
    protected override Task HandleRequirementAsync(AuthorizationHandlerContext context, CapabilityRequirement requirement)
    {
        var hasPermission = context.User.Claims.Any(c =>
            c.Type == "perm" && requirement.AnyOf.Any(p => string.Equals(c.Value, p, StringComparison.OrdinalIgnoreCase)));

        if (hasPermission)
        {
            context.Succeed(requirement);
        }

        return Task.CompletedTask;
    }
}

/// <summary>
/// Resolves policy name "perm:&lt;permission&gt;" to a policy requiring a matching "perm" claim,
/// without hand-registering one AddPolicy call per AppPermissions constant. Falls back to the
/// default provider for every other policy name (e.g. plain RequireAuthorization()).
/// </summary>
public sealed class CapabilityAuthorizationPolicyProvider : IAuthorizationPolicyProvider
{
    private const string CapabilityPolicyPrefix = "perm:";

    private readonly DefaultAuthorizationPolicyProvider _fallbackPolicyProvider;

    public CapabilityAuthorizationPolicyProvider(IOptions<AuthorizationOptions> options)
    {
        _fallbackPolicyProvider = new DefaultAuthorizationPolicyProvider(options);
    }

    public Task<AuthorizationPolicy?> GetPolicyAsync(string policyName)
    {
        if (policyName.StartsWith(CapabilityPolicyPrefix, StringComparison.Ordinal))
        {
            var permission = policyName[CapabilityPolicyPrefix.Length..];
            var policy = new AuthorizationPolicyBuilder()
                .RequireAuthenticatedUser()
                .AddRequirements(new CapabilityRequirement(permission))
                .Build();
            return Task.FromResult<AuthorizationPolicy?>(policy);
        }

        return _fallbackPolicyProvider.GetPolicyAsync(policyName);
    }

    public Task<AuthorizationPolicy> GetDefaultPolicyAsync() => _fallbackPolicyProvider.GetDefaultPolicyAsync();

    public Task<AuthorizationPolicy?> GetFallbackPolicyAsync() => _fallbackPolicyProvider.GetFallbackPolicyAsync();
}

public static class CapabilityEndpointExtensions
{
    /// <summary>Shorthand for .RequireAuthorization($"perm:{permission}") on a route group or a single route.</summary>
    public static TBuilder RequireCapability<TBuilder>(this TBuilder builder, string permission)
        where TBuilder : IEndpointConventionBuilder
    {
        builder.RequireAuthorization($"perm:{permission}");
        return builder;
    }

    /// <summary>دسترسی با داشتن هر یک از capabilityها (مثلاً پرداخت آنلاین ولی یا صندوق‌دار).</summary>
    public static TBuilder RequireAnyCapability<TBuilder>(this TBuilder builder, params string[] permissions)
        where TBuilder : IEndpointConventionBuilder
    {
        builder.RequireAuthorization($"perm:{string.Join('|', permissions)}");
        return builder;
    }
}
