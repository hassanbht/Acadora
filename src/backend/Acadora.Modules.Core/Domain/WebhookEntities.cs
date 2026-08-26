using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class WebhookSubscription : AggregateRoot<Guid>
{
    public string TargetUrl { get; private set; } = string.Empty;
    public string SubscribedEvents { get; private set; } = string.Empty; // comma-separated (e.g. "invoice.paid, student.enrolled")
    public string SecretKey { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;

    private WebhookSubscription() { }

    public static WebhookSubscription Create(
        Guid tenantId,
        string targetUrl,
        string subscribedEvents,
        string? secretKey = null,
        bool isActive = true)
    {
        return new WebhookSubscription
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TargetUrl = targetUrl.Trim(),
            SubscribedEvents = subscribedEvents.Trim(),
            SecretKey = string.IsNullOrWhiteSpace(secretKey) ? Guid.NewGuid().ToString("N") : secretKey.Trim(),
            IsActive = isActive,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public bool IsSubscribedTo(string eventName)
    {
        if (!IsActive) return false;
        var events = SubscribedEvents.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        return events.Contains("*") || events.Any(e => string.Equals(e, eventName, StringComparison.OrdinalIgnoreCase));
    }
}

public sealed record WebhookPayload(
    Guid EventId,
    string EventName,
    Guid TenantId,
    string DataJson,
    DateTime TimestampUtc);

public sealed record WebhookDispatchResult(
    bool IsSuccess,
    int StatusCode,
    string Signature,
    string? ErrorMessage = null);

public sealed class WebhookDispatcher
{
    public string ComputeHmacSignature(string payloadJson, string secretKey)
    {
        var keyBytes = Encoding.UTF8.GetBytes(secretKey);
        var payloadBytes = Encoding.UTF8.GetBytes(payloadJson);

        using var hmac = new HMACSHA256(keyBytes);
        var hash = hmac.ComputeHash(payloadBytes);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }

    public Task<WebhookDispatchResult> DispatchAsync(
        WebhookSubscription subscription,
        WebhookPayload payload,
        CancellationToken cancellationToken = default)
    {
        if (!subscription.IsSubscribedTo(payload.EventName))
        {
            return Task.FromResult(new WebhookDispatchResult(false, 400, string.Empty, "اشتراک برای این رویداد فعال نیست"));
        }

        var json = JsonSerializer.Serialize(payload);
        var signature = ComputeHmacSignature(json, subscription.SecretKey);

        // In production, this would make an HTTP POST request with header X-Acadora-Signature
        return Task.FromResult(new WebhookDispatchResult(true, 200, signature));
    }
}
