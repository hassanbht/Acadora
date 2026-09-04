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

