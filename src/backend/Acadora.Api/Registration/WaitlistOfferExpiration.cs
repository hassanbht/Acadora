using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Registration;

public sealed record WaitlistExpirationRun(Guid TenantId, int ClassesProcessed, int OffersExpired, int OffersMade);

/// <summary>
/// Phase 4 (P7) — expires waitlist seat offers whose 48-hour window has passed, even when no other seat event happens,
/// and hands the freed seat to the next Waiting registration of the class (same policy as <see cref="RegistrationWorkflow.ReleaseSeatAsync"/>).
/// <list type="bullet">
/// <item><b>Tenant-safe:</b> runs per tenant with an explicit tenant context (query filters + PostgreSQL RLS tenant); the
/// tenant list is the only cross-tenant read.</item>
/// <item><b>Concurrency/retry-safe:</b> each class is processed in its own transaction under the class row lock (the same
/// lock registrations use); guarded transitions (OfferedSeat→Expired, Waiting→OfferedSeat) make a re-run a no-op.</item>
/// <item><b>Idempotent notifications:</b> one notification per (entry, event) — keyed in <c>TemplateKey</c>.</item>
/// </list>
/// </summary>
public static class WaitlistOfferExpiration
{
    /// <summary>Tenants that currently have an expired, unprocessed offer (system-context read).</summary>
    public static Task<List<Guid>> TenantsWithExpiredOffersAsync(AppDbContext db, DateTime utcNow, CancellationToken ct = default) =>
        db.CourseWaitlistEntries.IgnoreQueryFilters()
            .Where(w => w.DeletedAtUtc == null && w.Status == WaitlistStatus.OfferedSeat && w.SeatOfferExpiryUtc != null && w.SeatOfferExpiryUtc <= utcNow)
            .Select(w => w.TenantId).Distinct().ToListAsync(ct);

    /// <summary>Processes one tenant; <paramref name="db"/> must be scoped to that tenant.</summary>
    public static async Task<WaitlistExpirationRun> RunForTenantAsync(AppDbContext db, Guid tenantId, DateTime utcNow, CancellationToken ct = default)
    {
        var classIds = await db.CourseWaitlistEntries
            .Where(w => w.TenantId == tenantId && w.ClassGroupId != null && w.Status == WaitlistStatus.OfferedSeat && w.SeatOfferExpiryUtc != null && w.SeatOfferExpiryUtc <= utcNow)
            .Select(w => w.ClassGroupId!.Value).Distinct().ToListAsync(ct);
        int expired = 0, offered = 0;
        foreach (var classId in classIds)
        {
            await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
            await RegistrationWorkflow.LockRowAsync(db, "class_group", classId, ct);
            var outcome = await RegistrationWorkflow.ReleaseSeatAsync(db, classId, utcNow, ct);
            await db.SaveChangesAsync(ct);
            if (tx != null) await tx.CommitAsync(ct);
            db.ChangeTracker.Clear();
            expired += outcome.Expired;
            offered += outcome.Offered;
        }
        return new WaitlistExpirationRun(tenantId, classIds.Count, expired, offered);
    }
}

/// <summary>Hosted loop (not registered in the Testing environment; tests call the engine directly).</summary>
public sealed class WaitlistOfferExpirationBackgroundService : BackgroundService
{
    private readonly IServiceProvider _services;
    private readonly ILogger<WaitlistOfferExpirationBackgroundService> _logger;
    private readonly TimeSpan _interval;

    public WaitlistOfferExpirationBackgroundService(IServiceProvider services, ILogger<WaitlistOfferExpirationBackgroundService> logger, TimeSpan? interval = null)
    {
        _services = services;
        _logger = logger;
        _interval = interval ?? TimeSpan.FromMinutes(5);
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await RunOnceAsync(_services, stoppingToken);
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                _logger.LogError(ex, "Waitlist offer expiration cycle failed.");
            }
            await Task.Delay(_interval, stoppingToken);
        }
    }

    /// <summary>One cycle: list tenants in system context, then process each tenant in its own tenant-scoped DI scope.</summary>
    public static async Task<List<WaitlistExpirationRun>> RunOnceAsync(IServiceProvider services, CancellationToken ct = default)
    {
        List<Guid> tenants;
        DateTime now;
        using (var listing = services.CreateScope())
        {
            listing.ServiceProvider.GetRequiredService<TenantContext>().IsSystemContext = true;
            now = listing.ServiceProvider.GetRequiredService<IClock>().UtcNow;
            tenants = await WaitlistOfferExpiration.TenantsWithExpiredOffersAsync(listing.ServiceProvider.GetRequiredService<AppDbContext>(), now, ct);
        }
        var runs = new List<WaitlistExpirationRun>();
        foreach (var tenantId in tenants)
        {
            using var scope = services.CreateScope();
            var context = scope.ServiceProvider.GetRequiredService<TenantContext>();
            context.IsSystemContext = false;
            context.TenantId = tenantId;
            runs.Add(await WaitlistOfferExpiration.RunForTenantAsync(scope.ServiceProvider.GetRequiredService<AppDbContext>(), tenantId, now, ct));
        }
        return runs;
    }
}
