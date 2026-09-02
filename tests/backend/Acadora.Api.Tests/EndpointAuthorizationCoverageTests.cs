using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Regression guard for P0-027 (capability-based authorization): every mapped HTTP endpoint must
/// carry either an authorization requirement (.RequireAuthorization()/.RequireCapability(...)) or an
/// explicit [AllowAnonymous]/.AllowAnonymous() marker. An endpoint with neither is the "silently open"
/// bug the original audit found — this test fails loudly if a future endpoint reintroduces it.
/// </summary>
public class EndpointAuthorizationCoverageTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;

    public EndpointAuthorizationCoverageTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
    }

    [Fact]
    public void EveryMappedEndpoint_HasExplicitAuthorizationOrAllowAnonymous()
    {
        using var scope = _factory.Services.CreateScope();
        var dataSource = scope.ServiceProvider.GetRequiredService<EndpointDataSource>();

        var uncovered = new List<string>();

        foreach (var endpoint in dataSource.Endpoints)
        {
            if (endpoint is not RouteEndpoint routeEndpoint)
                continue;

            // Swagger/OpenAPI infrastructure endpoints aren't application routes.
            var pattern = routeEndpoint.RoutePattern.RawText ?? "";
            if (pattern.Contains("swagger", StringComparison.OrdinalIgnoreCase))
                continue;

            var hasAuthorizeData = routeEndpoint.Metadata.GetMetadata<IAuthorizeData>() != null;
            var hasAllowAnonymous = routeEndpoint.Metadata.GetMetadata<IAllowAnonymous>() != null;

            if (!hasAuthorizeData && !hasAllowAnonymous)
            {
                var methods = routeEndpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods;
                var methodsText = methods != null ? string.Join("/", methods) : "?";
                uncovered.Add($"{methodsText} {pattern}");
            }
        }

        Assert.True(uncovered.Count == 0,
            "The following endpoints have neither .RequireAuthorization()/.RequireCapability(...) nor " +
            ".AllowAnonymous() and are therefore silently open:\n" + string.Join("\n", uncovered));
    }
}
