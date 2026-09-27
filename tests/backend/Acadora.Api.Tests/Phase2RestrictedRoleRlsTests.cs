using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Testcontainers.PostgreSql;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 2 (P7): the API itself runs against a real PostgreSQL 16 as a NOSUPERUSER NOBYPASSRLS role (like
/// docker-compose's acadora_app), with schema + RLS policies + grants applied through a separate owner connection
/// (<c>ConnectionStrings:MigrationConnection</c>) and <c>Database:RequireRlsEnforcedRole=true</c> — startup itself
/// fails if the role could bypass RLS. Pooling stays ON to exercise session reuse. Requires Docker.
/// </summary>
public sealed class AcadoraRestrictedRoleApiTestFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    public const string AppRole = "acadora_app_p2";
    private const string AppRolePassword = "AcadoraAppP2#2026";

    private readonly PostgreSqlContainer _container = new PostgreSqlBuilder("postgres:16-alpine").Build();

    /// <summary>Phase 7: the backup/restore drill runs db/ops scripts inside this container.</summary>
    public PostgreSqlContainer Container => _container;

    public Guid TenantBId { get; private set; }
    public Guid TenantBPersonId { get; private set; }

    public string OwnerConnectionString => _container.GetConnectionString();

    public string AppConnectionString => new NpgsqlConnectionStringBuilder(OwnerConnectionString)
    {
        Username = AppRole,
        Password = AppRolePassword,
        Pooling = true
    }.ConnectionString;

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("RlsIntegrationTesting");
        builder.ConfigureAppConfiguration((_, config) =>
        {
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["ConnectionStrings:DefaultConnection"] = AppConnectionString,
                ["ConnectionStrings:MigrationConnection"] = OwnerConnectionString,
                ["Database:RequireRlsEnforcedRole"] = "true"
            });
        });
        builder.ConfigureTestServices(AcadoraApiTestFactory.UseSystemContextOutsideHttpRequests);
    }

    public async Task InitializeAsync()
    {
        await _container.StartAsync();
        await using (var conn = new NpgsqlConnection(OwnerConnectionString))
        {
            await conn.OpenAsync();
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = $"CREATE ROLE {AppRole} LOGIN PASSWORD '{AppRolePassword}' NOSUPERUSER NOBYPASSRLS; GRANT USAGE ON SCHEMA public TO {AppRole};";
            await cmd.ExecuteNonQueryAsync();
        }

        // Building the host runs the real startup: schema + RLS + grants via the owner connection, seed as the app role
        // (system context), then the role check — which throws if the app role bypasses RLS.
        _ = Services;

        await using var ownerDb = CreateContext(OwnerConnectionString, new TenantContext { IsSystemContext = true });
        var tenantB = Tenant.Create("آموزشگاه RLS-B", "rls-b-" + Guid.NewGuid().ToString("N")[..6]).Value;
        ownerDb.Tenants.Add(tenantB);
        var person = Person.Create(tenantB.Id, "هنرجو", "RLS-B", PersonType.Student, PhoneNumber.Create("09120001122").Value).Value;
        ownerDb.Persons.Add(person);
        await ownerDb.SaveChangesAsync();
        TenantBId = tenantB.Id;
        TenantBPersonId = person.Id;
    }

    async Task IAsyncLifetime.DisposeAsync() => await _container.DisposeAsync();

    public static AppDbContext CreateContext(string connectionString, TenantContext tenant)
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseNpgsql(connectionString)
            .AddInterceptors(new PostgresTenantCommandInterceptor(tenant))
            .Options;
        return new AppDbContext(options, tenant, new SystemClock());
    }
}

public sealed class Phase2RestrictedRoleRlsTests : IClassFixture<AcadoraRestrictedRoleApiTestFactory>
{
    private readonly AcadoraRestrictedRoleApiTestFactory _factory;

    public Phase2RestrictedRoleRlsTests(AcadoraRestrictedRoleApiTestFactory factory) => _factory = factory;

    private async Task<(HttpClient Client, string Token)> LoginAdminAsync()
    {
        var client = _factory.CreateClient();
        var res = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        Assert.True(res.IsSuccessStatusCode, $"login under restricted role: {(int)res.StatusCode} {await res.Content.ReadAsStringAsync()}");
        var token = (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return (client, token);
    }

    [Fact]
    public async Task AppRole_DoesNotBypassRls_AndHealthReportsIt()
    {
        await using var conn = new NpgsqlConnection(_factory.AppConnectionString);
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT rolsuper OR rolbypassrls FROM pg_roles WHERE rolname = current_user";
        Assert.False((bool)(await cmd.ExecuteScalarAsync())!);

        var ready = await _factory.CreateClient().GetFromJsonAsync<JsonElement>("/healthz/ready");
        Assert.False(ready.GetProperty("dbRoleBypassesRls").GetBoolean());
    }

    [Fact]
    public async Task AnonymousLogin_AuthenticatedReadsAndWrites_WorkUnderRls_WithoutCrossTenantRows()
    {
        var (client, _) = await LoginAdminAsync();

        var me = await client.GetFromJsonAsync<JsonElement>("/api/v1/me");
        Assert.Equal(DbSeeder.DemoTenantId, me.GetProperty("tenantId").GetGuid());

        var students = await client.GetFromJsonAsync<JsonElement>("/api/v1/people/students");
        Assert.DoesNotContain(students.EnumerateArray(), s => s.GetProperty("personId").GetGuid() == _factory.TenantBPersonId);

        // A write under RLS WITH CHECK (stored_file row) and the ownership-checked read back.
        using var form = new MultipartFormDataContent
        {
            { new ByteArrayContent(Encoding.UTF8.GetBytes("rls")), "file", "rls.pdf" },
            { new StringContent("documents"), "category" }
        };
        var upload = await client.PostAsync("/api/v1/storage/upload", form);
        Assert.Equal(HttpStatusCode.Created, upload.StatusCode);
        var fileId = (await upload.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("fileId").GetGuid();
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync($"/api/v1/storage/files/{fileId}/metadata")).StatusCode);
    }

    [Fact]
    public async Task AppRole_TenantSession_CannotSeeOtherTenant_EvenIgnoringEfFilters()
    {
        await using var db = AcadoraRestrictedRoleApiTestFactory.CreateContext(_factory.AppConnectionString, new TenantContext { TenantId = DbSeeder.DemoTenantId });
        Assert.Empty(await db.Persons.IgnoreQueryFilters().Where(p => p.TenantId == _factory.TenantBId).ToListAsync());
        Assert.NotEmpty(await db.Persons.IgnoreQueryFilters().Where(p => p.TenantId == DbSeeder.DemoTenantId).ToListAsync());

        var rogue = Person.Create(_factory.TenantBId, "نفوذی", "RLS", PersonType.Student, PhoneNumber.Create("09120003344").Value).Value;
        db.Persons.Add(rogue);
        var ex = await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
        Assert.Equal("42501", Assert.IsType<PostgresException>(ex.InnerException).SqlState);
    }

    [Fact]
    public async Task PooledSession_NeverKeepsPreviousTenant_AndEmptyTenantFailsClosed()
    {
        // Same pool: first a tenant-A session, then a context with no tenant and no system flag must see nothing.
        await using (var a = AcadoraRestrictedRoleApiTestFactory.CreateContext(_factory.AppConnectionString, new TenantContext { TenantId = DbSeeder.DemoTenantId }))
            Assert.True(await a.Persons.IgnoreQueryFilters().AnyAsync());

        for (var i = 0; i < 3; i++)
        {
            await using var none = AcadoraRestrictedRoleApiTestFactory.CreateContext(_factory.AppConnectionString, new TenantContext());
            Assert.Equal(0, await none.Persons.IgnoreQueryFilters().CountAsync());
        }

        // Explicit system context (background jobs) is the only way to cross tenants.
        await using var system = AcadoraRestrictedRoleApiTestFactory.CreateContext(_factory.AppConnectionString, new TenantContext { IsSystemContext = true });
        Assert.True(await system.Persons.AnyAsync(p => p.TenantId == _factory.TenantBId));
        Assert.True(await system.Persons.AnyAsync(p => p.TenantId == DbSeeder.DemoTenantId));
    }

    [Fact]
    public async Task PublicCertificateVerification_StillWorks_UnderRls()
    {
        var res = await _factory.CreateClient().GetAsync("/api/v1/public/certificates/UNKNOWN-CODE");
        Assert.True(res.StatusCode is HttpStatusCode.NotFound or HttpStatusCode.OK or HttpStatusCode.BadRequest,
            $"public verify must answer normally (not 500) under RLS: {(int)res.StatusCode}");
    }
}
