using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Acadora.Api.Tests;

/// <summary>
/// Proves that PostgreSQL's Row-Level Security policies (applied at startup in Program.cs, see
/// "RLS policies applied to all tenant-scoped tables") actually block cross-tenant access at the
/// DATABASE layer — independent of the EF Core query filters in AppDbContext (HasQueryFilter),
/// which <see cref="AuthAndTenantIsolationIntegrationTests"/> already covers against InMemory.
/// Runs against a real, ephemeral Postgres 16 container (Testcontainers) — requires Docker.
/// </summary>
public sealed class PostgresRlsIntegrationTests : IClassFixture<AcadoraPostgresApiTestFactory>
{
    private readonly AcadoraPostgresApiTestFactory _factory;

    public PostgresRlsIntegrationTests(AcadoraPostgresApiTestFactory factory)
    {
        _factory = factory;
    }

    [Fact]
    public async Task RawSql_TenantASession_CannotReadTenantBRow()
    {
        var ids = await QueryPersonIdsAsync(setTenantId: DbSeeder.DemoTenantId, whereTenantId: _factory.TenantBId);
        Assert.Empty(ids);
    }

    [Fact]
    public async Task RawSql_TenantBSession_CanReadOwnRow()
    {
        var ids = await QueryPersonIdsAsync(setTenantId: _factory.TenantBId, whereTenantId: _factory.TenantBId);
        Assert.Contains(_factory.TenantBStudentPersonId, ids);
    }

    [Fact]
    public async Task RawSql_NoTenantSessionVariable_ReturnsNoRows_MatchingForceRls()
    {
        // No SET LOCAL app.tenant_id at all -> current_setting(...,true) is NULL ->
        // "TenantId = NULL" is never true -> FORCE ROW LEVEL SECURITY hides every row,
        // even for a query with no WHERE clause at all (fail-closed by default).
        await using var conn = new NpgsqlConnection(_factory.RestrictedRoleConnectionString);
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT COUNT(*) FROM person;";
        var count = (long)(await cmd.ExecuteScalarAsync())!;
        Assert.Equal(0, count);
    }

    [Fact]
    public async Task EfIgnoreQueryFilters_TenantASession_CannotReadTenantBRow()
    {
        // Simulates a bug (or a legitimate cross-tenant lookup like login) where the EF query
        // filter is deliberately bypassed. RLS must be the surviving line of defense.
        await using var db = CreateEfContextForRole(DbSeeder.DemoTenantId);

        var rows = await db.Persons
            .IgnoreQueryFilters()
            .Where(p => p.TenantId == _factory.TenantBId)
            .ToListAsync();

        Assert.Empty(rows);
    }

    [Fact]
    public async Task EfInsert_RogueTenantIdWhileImpersonatingTenantA_ViolatesRlsWithCheck()
    {
        // Even if application code has a bug and assigns the wrong TenantId on a new row,
        // RLS's WITH CHECK clause must reject the write outright.
        await using var db = CreateEfContextForRole(DbSeeder.DemoTenantId);

        var rogue = Person.Create(
            _factory.TenantBId, "قاچاق", "کاربر", PersonType.Student,
            PhoneNumber.Create("09120000099").Value).Value;
        db.Persons.Add(rogue);

        var ex = await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
        var pgEx = Assert.IsType<PostgresException>(ex.InnerException);
        Assert.Equal("42501", pgEx.SqlState); // insufficient_privilege — RLS WITH CHECK violation
    }

    private async Task<List<Guid>> QueryPersonIdsAsync(Guid setTenantId, Guid whereTenantId)
    {
        await using var conn = new NpgsqlConnection(_factory.RestrictedRoleConnectionString);
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        // Mirrors PostgresTenantCommandInterceptor: SET LOCAL only holds for the same implicit
        // transaction as the statement that follows it within the same command batch.
        cmd.CommandText =
            $"SET LOCAL app.tenant_id = '{setTenantId}'; " +
            $"SELECT \"Id\" FROM person WHERE \"TenantId\" = '{whereTenantId}';";

        var ids = new List<Guid>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            ids.Add(reader.GetGuid(0));
        }
        return ids;
    }

    private AppDbContext CreateEfContextForRole(Guid tenantId)
    {
        var tenantContext = new TenantContext { TenantId = tenantId };
        var interceptor = new PostgresTenantCommandInterceptor(tenantContext);
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseNpgsql(_factory.RestrictedRoleConnectionString)
            .AddInterceptors(interceptor)
            .Options;
        return new AppDbContext(options, tenantContext, new SystemClock());
    }
}
