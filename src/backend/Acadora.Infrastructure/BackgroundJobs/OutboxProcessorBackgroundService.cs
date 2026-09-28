using Acadora.SharedKernel;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.BackgroundJobs;

/// <summary>
/// AppDbContext.SaveChangesAsync پیام Outbox واقعی می‌نویسد (از AggregateRoot.DomainEvents، مثلاً
/// SessionFinalizedDomainEvent) و این سرویس آن را واقعاً Retry/Dead-letter می‌کرد — اما تا این اصلاح،
/// DispatchMessageAsync یک no-op صریح بود («Safe dispatch simulation») که همیشه پیام را «موفق» علامت
/// می‌زد بدون اینکه هرگز چیزی واقعاً تحویل داده شود. الان هر پیام به همان اشتراک‌های webhook تننت
/// (بر اساس EventType) تحویل داده می‌شود — دقیقاً همان مسیر واقعی که DispatchWebhookEventAsync در
/// Program.cs برای رویدادهای دستی استفاده می‌کند.
/// </summary>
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
                // Phase 1 (tenant fail-closed): این سرویس عمداً روی همه tenantها کار می‌کند؛ bypass صریح.
                scope.ServiceProvider.GetRequiredService<TenantContext>().IsSystemContext = true;
                var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                var webhooks = scope.ServiceProvider.GetRequiredService<WebhookDispatcherEngine>();

                await ProcessPendingMessagesAsync(db, webhooks, stoppingToken, _logger);
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                _logger.LogError(ex, "Error occurred during Outbox processing cycle.");
            }

            await Task.Delay(_pollingInterval, stoppingToken);
        }

        _logger.LogInformation("Outbox Processor Service stopped.");
    }

    public static async Task<int> ProcessPendingMessagesAsync(AppDbContext db, WebhookDispatcherEngine webhooks, CancellationToken ct = default, ILogger? logger = null)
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
                await DispatchMessageAsync(db, webhooks, message, ct);

                message.ProcessedAtUtc = nowUtc;
                message.ErrorMessage = null;
                processedCount++;
            }
            catch (Exception ex)
            {
                message.RetryCount++;
                message.ErrorMessage = ex.Message;
                // Phase 7 (§30): a failed delivery is never silent. Retries exhausted = dead-lettered (/healthz/outbox).
                if (message.RetryCount >= MaxRetryLimit)
                    logger?.LogError("Outbox message {OutboxMessageId} ({EventType}, tenant {TenantId}) dead-lettered after {RetryCount} attempts: {ErrorType}",
                        message.Id, message.EventType, message.TenantId, message.RetryCount, ex.GetType().Name);
                else
                    logger?.LogWarning("Outbox message {OutboxMessageId} ({EventType}, tenant {TenantId}) failed, attempt {RetryCount}/{MaxRetry}: {ErrorType}",
                        message.Id, message.EventType, message.TenantId, message.RetryCount, MaxRetryLimit, ex.GetType().Name);
            }
        }

        await db.SaveChangesAsync(ct);
        return processedCount;
    }

    private static async Task DispatchMessageAsync(AppDbContext db, WebhookDispatcherEngine webhooks, OutboxMessage message, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(message.EventType))
        {
            throw new InvalidOperationException("Outbox message event type is missing.");
        }

        var subscriptions = await db.WebhookSubscriptions
            .Where(s => s.TenantId == message.TenantId && s.IsActive)
            .ToListAsync(ct);

        var matching = subscriptions.Where(s => s.IsSubscribedTo(message.EventType)).ToList();
        if (matching.Count == 0)
        {
            return;
        }

        // Payload آماده رشته JSON است (SaveChangesAsync آن را سریالایز کرده) — با JsonElement دوباره‌سازی
        // می‌شود تا WebhookDispatcherEngine.DispatchAsync آن را دوباره encode نکند (که رشته escape‌شده می‌سازد).
        var payload = JsonSerializer.Deserialize<JsonElement>(message.Payload);

        // Phase 7 (§32): DispatchAsync reports failures in its result (it never throws), which used to be ignored — a
        // failed delivery was marked processed and silently lost. Any failed subscription now fails the message so it
        // is retried and, after MaxRetryLimit, dead-lettered (/healthz/outbox). The delivery id is stable per
        // message × subscription, so a receiver can de-duplicate the redelivery a retry causes.
        var failures = new List<string>();
        foreach (var subscription in matching)
        {
            var result = await webhooks.DispatchAsync(subscription.TargetUrl, message.EventType, payload, subscription.SecretKey, ct,
                deliveryId: $"{message.Id:N}-{subscription.Id:N}");
            if (!result.IsSuccess)
                failures.Add(result.StatusCode > 0 ? $"subscription {subscription.Id}: HTTP {result.StatusCode}" : $"subscription {subscription.Id}: unreachable");
        }
        if (failures.Count > 0)
            throw new InvalidOperationException($"Webhook delivery failed for {failures.Count}/{matching.Count}: {string.Join("; ", failures)}");
    }
}
