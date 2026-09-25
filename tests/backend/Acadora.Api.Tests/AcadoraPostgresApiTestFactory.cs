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
/// Spins up a real, ephemeral PostgreSQL 16 container (Testcontainers) and points the API at it,
/// so Program.cs's real (non-InMemory) startup path runs for real: db.Database.Migrate(), the RLS
/// bootstrap SQL ("RLS policies applied to all tenant-scoped tables"), and DbSeeder (Tenant A).
/// Local prerequisite: a reachable Docker daemon. No `docker compose up` needed — this container is
/// self-contained, ephemeral, and disposed after the test class runs.
/// </summary>
public sealed class AcadoraPostgresApiTestFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    private const string RlsProbeRole = "acadora_rls_probe";
    private const string RlsProbeRolePassword = "AcadoraRlsProbe#2026";

    private readonly PostgreSqlContainer _container = new PostgreSqlBuilder("postgres:16-alpine").Build();

    public Guid TenantBId { get; private set; }
    public Guid TenantBStudentPersonId { get; private set; }

    public string ConnectionString => _container.GetConnectionString();

    /// <summary>
    /// Connects as a dedicated, non-superuser Postgres role (NOSUPERUSER, NOBYPASSRLS) so raw-SQL
    /// assertions actually exercise the RLS policies instead of silently bypassing them the way a
    /// superuser connection (e.g. the container's default admin role) always does.
    /// </summary>
    public string RestrictedRoleConnectionString
    {
        get
        {
            var csb = new NpgsqlConnectionStringBuilder(ConnectionString)
            {
                Username = RlsProbeRole,
                Password = RlsProbeRolePassword,
                // Pooling would let a later connection reuse a physical session on which an
                // earlier test already touched the app.tenant_id GUC via SET LOCAL — Postgres
                // then reports it back as '' (not NULL), breaking the "never set" scenario.
                Pooling = false
            };
            return csb.ConnectionString;
        }
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("RlsIntegrationTesting");
        builder.ConfigureAppConfiguration((_, config) =>
        {
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["ConnectionStrings:DefaultConnection"] = ConnectionString
            });
        });
        builder.ConfigureTestServices(AcadoraApiTestFactory.UseSystemContextOutsideHttpRequests);
    }

    public async Task InitializeAsync()
    {
        await _container.StartAsync();

        // First access to Services builds the host, which runs Program.cs's startup bootstrap
        // (Migrate + RLS SQL + DbSeeder for Tenant A) against the container synchronously.
        using var scope = Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (TenantBId, TenantBStudentPersonId) = await SeedTenantBAsync(db);

        await CreateRlsProbeRoleAsync();
    }

    async Task IAsyncLifetime.DisposeAsync()
    {
        await _container.DisposeAsync();
    }

    private static async Task<(Guid TenantId, Guid StudentPersonId)> SeedTenantBAsync(AppDbContext db)
    {
        var tenantBId = Guid.NewGuid();
        var tenantB = Tenant.Create(
            "آموزشگاه البرز کرج",
            "شعبه مرکزی",
            "alborz-" + Guid.NewGuid().ToString("N")[..6],
            "02633333333",
            "info@alborz.ir").Value;
        typeof(Entity<Guid>).GetProperty("Id")!.SetValue(tenantB, tenantBId);
        db.Tenants.Add(tenantB);

        var studentPerson = Person.Create(
            tenantBId, "سهراب", "سپهری", PersonType.Student,
            PhoneNumber.Create("09129990002").Value).Value;
        db.Persons.Add(studentPerson);

        await db.SaveChangesAsync();
        return (tenantBId, studentPerson.Id);
    }

    private async Task CreateRlsProbeRoleAsync()
    {
        await using var conn = new NpgsqlConnection(ConnectionString);
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = $@"
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '{RlsProbeRole}') THEN
    CREATE ROLE {RlsProbeRole} WITH LOGIN PASSWORD '{RlsProbeRolePassword}' NOSUPERUSER NOBYPASSRLS;
  END IF;
END $$;
GRANT USAGE ON SCHEMA public TO {RlsProbeRole};
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO {RlsProbeRole};
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO {RlsProbeRole};";
        await cmd.ExecuteNonQueryAsync();
    }
}
