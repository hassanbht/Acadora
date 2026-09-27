using Acadora.Api.Security;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Operations;

/// <summary>
/// Phase 7 (§24/§25): the single readiness check behind <c>/healthz/ready</c> and <c>/health/ready</c>. It really
/// checks the database, pending migrations and the storage volume, and answers 503 when any of them fails. The public
/// body carries only coarse states — no exception text, connection details, tenant counts or credentials; details go to
/// the log with the request's correlation id.
/// </summary>
public static class ReadinessProbe
{
    public static async Task<IResult> HandleAsync(AppDbContext db, IClock clock, DatabaseIsolationStatus isolation,
        LocalStorageOptions storage, ILoggerFactory loggerFactory, IHostEnvironment environment, CancellationToken ct)
    {
        var logger = loggerFactory.CreateLogger("Acadora.Health");
        var database = "Connected";
        var migrations = "UpToDate";
        var storageState = "Writable";

        try
        {
            if (!await db.Database.CanConnectAsync(ct))
                database = "Unavailable";
            // RlsIntegrationTesting builds its schema with EnsureCreated (no migration history), so there is nothing to compare.
            else if (db.Database.IsRelational() && !environment.IsEnvironment("RlsIntegrationTesting")
                     && (await db.Database.GetPendingMigrationsAsync(ct)).Any())
                migrations = "Pending";
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Readiness: database check failed");
            database = "Unavailable";
        }

        try
        {
            Directory.CreateDirectory(storage.RootDirectory);
            var probe = Path.Combine(storage.RootDirectory, ".readiness-probe");
            await File.WriteAllTextAsync(probe, clock.UtcNow.ToString("O"), ct);
            File.Delete(probe);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Readiness: storage check failed");
            storageState = "Unavailable";
        }

        var ready = database == "Connected" && migrations == "UpToDate" && storageState == "Writable";
        var body = new
        {
            status = ready ? "Ready" : "NotReady",
            database,
            migrations,
            storage = storageState,
            // Phase 2 (P7): true = the API's DB role bypasses RLS (defence-in-depth layer inactive).
            dbRoleBypassesRls = isolation.Checked ? isolation.RoleBypassesRls : (bool?)null,
            checkedAtUtc = clock.UtcNow
        };
        if (!ready) logger.LogWarning("Readiness: NotReady (database {Database}, migrations {Migrations}, storage {Storage})", database, migrations, storageState);
        return Results.Json(body, statusCode: ready ? StatusCodes.Status200OK : StatusCodes.Status503ServiceUnavailable);
    }
}
