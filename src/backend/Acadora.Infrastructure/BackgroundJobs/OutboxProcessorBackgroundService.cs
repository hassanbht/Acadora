using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.BackgroundJobs;

public sealed class OutboxProcessorBackgroundService : BackgroundService
{
    private readonly IServiceProvider _serviceProvider;
    private readonly ILogger<OutboxProcessorBackgroundService> _logger;
    private readonly TimeSpan _pollingInterval;

    public const int MaxRetryLimit = 5;

    public OutboxProcessorBackgroundService(
        IServiceProvider serviceProvider,
        ILogger<OutboxProcessorBackgroundService> logger,
        TimeSpan? pollingInterval = null)
    {
        _serviceProvider = serviceProvider;
        _logger = logger;
        _pollingInterval = pollingInterval ?? TimeSpan.FromSeconds(5);
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        _logger.LogInformation("Outbox Processor Service started.");

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = _serviceProvider.CreateScope();
                var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

                await ProcessPendingMessagesAsync(db, stoppingToken);
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                _logger.LogError(ex, "Error occurred during Outbox processing cycle.");
            }

            await Task.Delay(_pollingInterval, stoppingToken);
        }

        _logger.LogInformation("Outbox Processor Service stopped.");
    }

    public static async Task<int> ProcessPendingMessagesAsync(AppDbContext db, CancellationToken ct = default)
    {
        var nowUtc = DateTime.UtcNow;

        var pendingMessages = await db.OutboxMessages
            .Where(m => m.ProcessedAtUtc == null && m.RetryCount < MaxRetryLimit)
            .OrderBy(m => m.OccurredAtUtc)
            .Take(50)
            .ToListAsync(ct);

        if (pendingMessages.Count == 0)
        {
            return 0;
        }

        int processedCount = 0;

        foreach (var message in pendingMessages)
        {
            try
            {
                // Dispatch domain event based on type (e.g., SMS alerts, webhook notifications)
                await DispatchMessageAsync(message, ct);

                message.ProcessedAtUtc = nowUtc;
                message.ErrorMessage = null;
                processedCount++;
            }
            catch (Exception ex)
            {
                message.RetryCount++;
                message.ErrorMessage = ex.Message;
            }
        }

        await db.SaveChangesAsync(ct);
        return processedCount;
    }

    private static Task DispatchMessageAsync(OutboxMessage message, CancellationToken ct)
    {
        // Safe dispatch simulation for SMS / Email / Push Notifications
        if (string.IsNullOrWhiteSpace(message.EventType))
        {
            throw new InvalidOperationException("Outbox message event type is missing.");
        }

        return Task.CompletedTask;
    }
}
