using System.Net;
using System.Text;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 7 (§21–§23) backup → restore drill on real PostgreSQL 16, with data produced by the real API flows under the
/// restricted (NOBYPASSRLS) application role: counter-paid registrations, an online payment settled through verify,
/// a partial refund and the resulting ledger/enrollment rows. It runs the production scripts themselves
/// (db/ops/backup.sh, restore-verify.sh, integrity.sql) inside the database container and requires:
/// checksum OK, restored fingerprint identical (counts, rial totals, latest migration), every invariant 0, and the
/// live database untouched.
/// </summary>
public class Phase7BackupRestoreDrillTests : IClassFixture<Phase4PostgresFixture>
{
    private readonly Phase4PostgresFixture _f;
    public Phase7BackupRestoreDrillTests(Phase4PostgresFixture fixture) => _f = fixture;

    private static string OpsDir()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir != null && !Directory.Exists(Path.Combine(dir.FullName, "db", "ops"))) dir = dir.Parent;
        return dir == null ? throw new DirectoryNotFoundException("db/ops not found above test output") : Path.Combine(dir.FullName, "db", "ops");
    }

    private async Task<(long ExitCode, string Stdout, string Stderr)> ExecAsync(params string[] command)
    {
        var r = await _f.Factory.Container.ExecAsync(command);
        return (r.ExitCode ?? -1, r.Stdout, r.Stderr);
    }

    [Fact]
    public async Task Backup_ThenRestoreToIsolatedDatabase_FingerprintIdentical_InvariantsHold()
    {
        // 1. Production-like data through the real endpoints.
        var paid = new List<(Guid InvoiceId, long Final)>();
        for (var i = 0; i < 2; i++)
        {
            var reg = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p3_recep_a", new
            {
                newStudent = new { firstName = "پشتیبان", lastName = $"آزمون{i}", birthDateUtc = DateTime.UtcNow.AddYears(-20) },
                classGroupId = _f.Data.ClassP4, paymentPlan = "Full"
            }), HttpStatusCode.Created);
            var invoiceId = Phase4Api.Id(reg, "invoice", "id");
            var final = Phase4Api.Long(reg, "pricing", "finalAmountRials");
            await _f.Api.PayCounterAsync(invoiceId, final);
            paid.Add((invoiceId, final));
        }

        var online = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p4_guardian_f", Phase3Api.Existing(_f.Data.ChildF2, _f.Data.ClassP4b)), HttpStatusCode.Created);
        var onlineInvoice = Phase4Api.Id(online, "invoice", "id");
        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(_f.Api, "p4_guardian_f", onlineInvoice));
        Assert.Equal(HttpStatusCode.OK, (await Phase4Api.VerifyAsync(_f.Api, "p4_guardian_f", Phase4Api.Str(init, "paymentCode"))).StatusCode);

        await _f.Api.TokenAsync("p4_accountant");
        Assert.Equal(HttpStatusCode.OK, (await Phase4Api.RefundAsync(_f.Api, "p4_accountant",
            new { invoiceId = paid[0].InvoiceId, amountRials = paid[0].Final / 5, reason = "تمرین بازیابی" })).StatusCode);

        // 2. Ship the production scripts into the database container.
        var ops = OpsDir();
        foreach (var file in new[] { "backup.sh", "restore-verify.sh", "integrity.sql" })
        {
            var content = (await File.ReadAllTextAsync(Path.Combine(ops, file))).Replace("\r\n", "\n");
            await _f.Factory.Container.CopyAsync(Encoding.UTF8.GetBytes(content), $"/backup/scripts/{file}");
        }

        // 3. Backup.
        var backup = await ExecAsync("sh", "/backup/scripts/backup.sh");
        Assert.True(backup.ExitCode == 0, backup.Stderr);
        var dump = backup.Stdout.Trim().Split('\n').Last().Trim();
        Assert.EndsWith(".dump", dump);
        var meta = (await ExecAsync("cat", dump.Replace(".dump", ".meta"))).Stdout;
        Assert.Contains("postgres_version=16.", meta);
        Assert.Contains("latest_migration=", meta);

        var fingerprint = (await ExecAsync("cat", dump.Replace(".dump", ".integrity.txt"))).Stdout;
        var metrics = fingerprint.Split('\n', StringSplitOptions.RemoveEmptyEntries)
            .Select(l => l.Split('|')).ToDictionary(p => p[0], p => p[1]);
        // Three settled registrations; the partially refunded one is no longer "Paid".
        Assert.True(long.Parse(metrics["invoice.paid_count"]) >= 2, fingerprint);
        Assert.True(long.Parse(metrics["invoice.paid_amount_sum"]) > 0, fingerprint);
        Assert.True(long.Parse(metrics["payment_transaction.verified_count"]) >= 1, fingerprint);
        Assert.True(long.Parse(metrics["refund_record.count"]) >= 1, fingerprint);
        Assert.True(long.Parse(metrics["account_ledger.count"]) >= 4, fingerprint);
        Assert.True(long.Parse(metrics["enrollment.count"]) >= 3, fingerprint);
        Assert.All(metrics.Where(m => m.Key.StartsWith("invariant.") || m.Key.StartsWith("rls.")), m => Assert.Equal("0", m.Value));

        // 4. Restore into an isolated database and compare.
        var restore = await ExecAsync("sh", "/backup/scripts/restore-verify.sh", dump, "--keep");
        Assert.True(restore.ExitCode == 0, restore.Stdout + restore.Stderr);
        Assert.Contains("RESTORE VERIFIED", restore.Stdout);
        Assert.Contains("OK", restore.Stdout); // sha256sum -c

        // 5. The restored copy is a separate database; the live one is unchanged and still serves the API.
        var restoredTables = await ExecAsync("psql", "-U", "postgres", "-d", "acadora_restore_check", "-tAc",
            "SELECT count(*) FROM pg_tables WHERE schemaname='public' AND rowsecurity");
        Assert.True(int.Parse(restoredTables.Stdout.Trim()) > 100, restoredTables.Stdout + restoredTables.Stderr);

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(long.Parse(metrics["invoice.count"]), await db.Invoices.IgnoreQueryFilters().LongCountAsync());

        // 6. A corrupted dump is rejected by the checksum, never silently restored.
        await ExecAsync("sh", "-c", $"cp {dump} /tmp/bad.dump && cp {dump}.sha256 /tmp/bad.dump.sha256 && sed -i 's/{Path.GetFileName(dump)}/bad.dump/' /tmp/bad.dump.sha256 && printf 'x' >> /tmp/bad.dump && cp {dump.Replace(".dump", ".integrity.txt")} /tmp/bad.integrity.txt");
        var corrupted = await ExecAsync("sh", "/backup/scripts/restore-verify.sh", "/tmp/bad.dump");
        Assert.NotEqual(0, corrupted.ExitCode);
    }
}
