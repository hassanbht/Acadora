using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class AcadoraApiTestFactory : WebApplicationFactory<Program>
{
    private readonly string _dbName = "AcadoraIntegrationTestDb_" + Guid.NewGuid();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.ConfigureAppConfiguration((context, config) =>
        {
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["UseInMemoryDatabase"] = "true",
                ["InMemoryDbName"] = _dbName
            });
        });
        builder.ConfigureTestServices(UseSystemContextOutsideHttpRequests);
    }

    /// <summary>
    /// Phase 1 (tenant fail-closed): an empty tenant no longer bypasses EF query filters. Tests that seed or
    /// assert directly through <c>Services.CreateScope()</c> run outside any HTTP request, so — and only then —
    /// the scope is marked as an explicit system context. Requests through the HTTP client are unaffected.
    /// </summary>
    internal static void UseSystemContextOutsideHttpRequests(IServiceCollection services)
    {
        services.AddScoped(sp => new TenantContext
        {
            IsSystemContext = sp.GetService<IHttpContextAccessor>()?.HttpContext == null
        });
    }
}
