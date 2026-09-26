using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Testcontainers.PostgreSql;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 6 (§34) — the migration chain itself is under test. Every other PostgreSQL fixture builds its schema with
/// EnsureCreated (RlsIntegrationTesting), so a model change without a migration went unnoticed in Phase 5
/// (<c>tenant_payment_config</c> existed in the model but in no migration: on a migrated database every gateway
/// configuration query failed, and EF refuses <c>Migrate()</c> while the model has pending changes).
/// </summary>
public class Phase6MigrationGuardTests
{
    [Fact]
    public void Model_HasNoChanges_MissingFromMigrations()
    {
        // No connection is opened: EF compares the current model with the last migration's snapshot.
        var options = new DbContextOptionsBuilder<AppDbContext>().UseNpgsql("Host=localhost;Database=acadora_model_check").Options;
        using var db = new AppDbContext(options, new TenantContext { IsSystemContext = true }, new SystemClock());
        Assert.False(db.Database.HasPendingModelChanges(),
            "The EF model has changes that no migration contains — add a migration (dotnet ef migrations add ...).");
    }
}

/// <summary>A fresh PostgreSQL 16 container migrated exclusively through the real migration chain (no EnsureCreated).</summary>
public sealed class Phase6MigrationFixture : IAsyncLifetime
{
    public const string AppRole = "acadora_app_p6";
    private const string AppRolePassword = "AcadoraAppP6#2026";
    private readonly PostgreSqlContainer _container = new PostgreSqlBuilder("postgres:16-alpine").Build();

    public string OwnerConnectionString => _container.GetConnectionString();
    public string AppConnectionString => new NpgsqlConnectionStringBuilder(OwnerConnectionString)
    {
        Username = AppRole, Password = AppRolePassword, Pooling = false
    }.ConnectionString;

    public AppDbContext Owner() => AcadoraRestrictedRoleApiTestFactory.CreateContext(OwnerConnectionString, new TenantContext { IsSystemContext = true });

    public async Task InitializeAsync()
    {
        await _container.StartAsync();
        await using (var db = Owner()) await db.Database.MigrateAsync();
        await ExecAsync(DatabaseIsolation.PolicySql);
        await ExecAsync($"CREATE ROLE {AppRole} LOGIN PASSWORD '{AppRolePassword}' NOSUPERUSER NOBYPASSRLS;" + DatabaseIsolation.GrantSql(AppRole));
    }

    public Task DisposeAsync() => _container.DisposeAsync().AsTask();

    public async Task ExecAsync(string sql)
    {
        await using var conn = new NpgsqlConnection(OwnerConnectionString);
        await conn.OpenAsync();
        await using var cmd = new NpgsqlCommand(sql, conn);
        await cmd.ExecuteNonQueryAsync();
    }

    public async Task<object?> ScalarAsync(string sql, string? connectionString = null)
    {
        await using var conn = new NpgsqlConnection(connectionString ?? OwnerConnectionString);
        await conn.OpenAsync();
        await using var cmd = new NpgsqlCommand(sql, conn);
        return await cmd.ExecuteScalarAsync();
    }

    public async Task MigrateToAsync(string target)
    {
        await using var db = Owner();
        await db.GetService<IMigrator>().MigrateAsync(target);
    }
}

[Collection("Phase6 migrations")]
public class Phase6MigrationPostgresTests : IClassFixture<Phase6MigrationFixture>
{
    private const string Phase4 = "20260926123525_Phase4RegistrationCompletion";
    private readonly Phase6MigrationFixture _f;

    public Phase6MigrationPostgresTests(Phase6MigrationFixture fixture) => _f = fixture;

    private Task<object?> IndexExists(string name) => _f.ScalarAsync($"SELECT count(*) FROM pg_indexes WHERE indexname = '{name}'");
    private Task<object?> DeleteRule(string fk) => _f.ScalarAsync($"SELECT confdeltype::text FROM pg_constraint WHERE conname = '{fk}'");

    [Fact]
    public async Task MigratedSchema_HasTenantPaymentConfig_WithForcedRls_AndTenantIsolation()
    {
        Assert.Equal(1L, await _f.ScalarAsync("SELECT count(*) FROM information_schema.tables WHERE table_name = 'tenant_payment_config'"));
        Assert.Equal(true, await _f.ScalarAsync("SELECT relforcerowsecurity FROM pg_class WHERE relname = 'tenant_payment_config'"));

        var (a, b) = (Guid.NewGuid(), Guid.NewGuid());
        var protector = new Acadora.Infrastructure.Services.PaymentCredentialProtector(new byte[32]);
        await using (var owner = _f.Owner())
        {
            owner.TenantPaymentConfigs.Add(TenantPaymentConfig.CreatePayPing(a, "key-a", "A", false, protector).Value);
            owner.TenantPaymentConfigs.Add(TenantPaymentConfig.CreatePayPing(b, "key-b", "B", false, protector).Value);
            await owner.SaveChangesAsync();
        }

        // The application role sees only the rows of the tenant in app.tenant_id (FORCE RLS), even when the query asks
        // for everything and ignores EF filters.
        await using (var asA = AcadoraRestrictedRoleApiTestFactory.CreateContext(_f.AppConnectionString, new TenantContext { TenantId = a }))
        {
            var visible = await asA.TenantPaymentConfigs.IgnoreQueryFilters().Select(c => c.TenantId).ToListAsync();
            Assert.Equal(new[] { a }, visible.Distinct().ToArray());
        }
        await using (var asB = AcadoraRestrictedRoleApiTestFactory.CreateContext(_f.AppConnectionString, new TenantContext { TenantId = b }))
        {
            Assert.DoesNotContain(a, await asB.TenantPaymentConfigs.IgnoreQueryFilters().Select(c => c.TenantId).ToListAsync());
        }

        // Re-configuring a provider soft-deletes the old row and inserts a new one: the unique index covers live rows only.
        await using (var owner = _f.Owner())
        {
            var old = await owner.TenantPaymentConfigs.SingleAsync(c => c.TenantId == a);
            old.SoftDelete(DateTime.UtcNow);
            owner.TenantPaymentConfigs.Add(TenantPaymentConfig.CreatePayPing(a, "key-a2", "A2", false, protector).Value);
            await owner.SaveChangesAsync();
        }
    }

    [Fact]
    public async Task Phase6_Up_Down_Up_PreservesData_AndRestrictsFinancialDeletes()
    {
        Assert.Equal("r", await DeleteRule("FK_installment_invoice_InvoiceId"));
        Assert.Equal("r", await DeleteRule("FK_invoice_item_invoice_InvoiceId"));
        Assert.Equal("r", await DeleteRule("FK_attendance_record_class_session_ClassSessionId"));
        Assert.Equal("r", await DeleteRule("FK_class_session_class_group_ClassGroupId"));
        Assert.Equal(1L, await IndexExists("UX_attendance_record_session_student"));
        Assert.Equal(1L, await IndexExists("UX_installment_invoice_number"));
        Assert.Equal(1L, await IndexExists("UX_payment_transaction_gateway_code"));

        // Down: back to Phase 4 — cascade rules and the old lookup indexes return, the Phase 6 table goes away.
        await _f.MigrateToAsync(Phase4);
        Assert.Equal("c", await DeleteRule("FK_installment_invoice_InvoiceId"));
        Assert.Equal(0L, await _f.ScalarAsync("SELECT count(*) FROM information_schema.tables WHERE table_name = 'tenant_payment_config'"));
        Assert.Equal(1L, await IndexExists("IX_attendance_record_TenantId_ClassSessionId_StudentPersonId"));
        Assert.Equal(0L, await IndexExists("UX_attendance_record_session_student"));

        // Existing data that violates a new invariant: two attempts with the same gateway code. Up must not fail and must
        // not delete anything — it skips that one index (NOTICE) and keeps the lookup index.
        var tenant = Guid.NewGuid();
        await using (var owner = _f.Owner())
        {
            foreach (var key in new[] { "dup-1", "dup-2" })
            {
                var t = PaymentTransaction.Initiate(tenant, Guid.NewGuid(), Money.FromRials(1_000), key, "SizPay").Value;
                t.SetAuthority("SAME-TOKEN", "SAME-TOKEN");
                owner.PaymentTransactions.Add(t);
            }
            await owner.SaveChangesAsync();
        }

        await _f.MigrateToAsync("20260926172258_Phase6ConsolidationAndPaymentConfig");
        Assert.Equal(2L, await _f.ScalarAsync("SELECT count(*) FROM payment_transaction WHERE \"PaymentCode\" = 'SAME-TOKEN'"));
        Assert.Equal(0L, await IndexExists("UX_payment_transaction_gateway_code"));
        Assert.Equal(1L, await IndexExists("IX_payment_transaction_PaymentCode"));
        Assert.Equal(1L, await IndexExists("UX_attendance_record_session_student")); // unaffected invariants still created
        Assert.Equal("r", await DeleteRule("FK_installment_invoice_InvoiceId"));
        Assert.Equal(1L, await _f.ScalarAsync("SELECT count(*) FROM information_schema.tables WHERE table_name = 'tenant_payment_config'"));
        await _f.ExecAsync(DatabaseIsolation.PolicySql);
        Assert.Equal(true, await _f.ScalarAsync("SELECT relforcerowsecurity FROM pg_class WHERE relname = 'tenant_payment_config'"));
    }
}

[CollectionDefinition("Phase6 migrations", DisableParallelization = true)]
public sealed class Phase6MigrationCollection;
