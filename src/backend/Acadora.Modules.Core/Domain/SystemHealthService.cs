namespace Acadora.Modules.Core.Domain;

public enum HealthStatus
{
    Healthy = 1,
    Degraded = 2,
    Unhealthy = 3
}

public sealed record ComponentHealthCheck(
    string ComponentName,
    HealthStatus Status,
    string? Description = null);

public sealed record SystemHealthReport(
    HealthStatus OverallStatus,
    bool IsReady,
    DateTime TimestampUtc,
    IReadOnlyList<ComponentHealthCheck> Checks);

public sealed class SystemHealthService
{
    private static readonly DateTime ServiceStartTimeUtc = DateTime.UtcNow;

    public (bool isLive, string status, TimeSpan uptime, DateTime timestampUtc) GetLivenessStatus()
    {
        var uptime = DateTime.UtcNow - ServiceStartTimeUtc;
        return (true, "Healthy", uptime, DateTime.UtcNow);
    }

    public SystemHealthReport GetReadinessStatus(
        bool isDatabaseConnected,
        bool isPaymentGatewayActive,
        bool isSmsGatewayActive)
    {
        var checks = new List<ComponentHealthCheck>
        {
            new("PostgreSQL Database (RLS Enforced)", isDatabaseConnected ? HealthStatus.Healthy : HealthStatus.Unhealthy, isDatabaseConnected ? "اتصال فعال و ایمن" : "عدم برقراری ارتباط با دیتابیس"),
            new("Payment Gateways (PayPing / BYOG)", isPaymentGatewayActive ? HealthStatus.Healthy : HealthStatus.Degraded, isPaymentGatewayActive ? "درگاه پرداخت فعال" : "تنظیمات درگاه در انتظار فعال‌سازی"),
            new("SMS Service (Kavenegar / Patterns)", isSmsGatewayActive ? HealthStatus.Healthy : HealthStatus.Degraded, isSmsGatewayActive ? "سرویس پیامک الگو در دسترس" : "کیف پول یا سرویس نیازمند شارژ")
        };

        var overallStatus = checks.Any(c => c.Status == HealthStatus.Unhealthy)
            ? HealthStatus.Unhealthy
            : (checks.Any(c => c.Status == HealthStatus.Degraded) ? HealthStatus.Degraded : HealthStatus.Healthy);

        var isReady = overallStatus != HealthStatus.Unhealthy;

        return new SystemHealthReport(overallStatus, isReady, DateTime.UtcNow, checks);
    }
}
