using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class UserDeviceToken : AggregateRoot<Guid>
{
    public Guid UserId { get; private set; }
    public string FcmToken { get; private set; } = string.Empty;
    public string DeviceType { get; private set; } = string.Empty;
    public string? DeviceId { get; private set; }
    public bool IsActive { get; private set; } = true;
    public DateTime LastSeenAtUtc { get; private set; }

    private UserDeviceToken() { }

    public static UserDeviceToken Create(
        Guid tenantId,
        Guid userId,
        string fcmToken,
        string deviceType,
        string? deviceId = null)
    {
        return new UserDeviceToken
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            UserId = userId,
            FcmToken = fcmToken.Trim(),
            DeviceType = string.IsNullOrWhiteSpace(deviceType) ? "unknown" : deviceType.Trim().ToLowerInvariant(),
            DeviceId = deviceId?.Trim(),
            IsActive = true,
            LastSeenAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateToken(string fcmToken, string deviceType, string? deviceId = null)
    {
        FcmToken = fcmToken.Trim();
        DeviceType = string.IsNullOrWhiteSpace(deviceType) ? DeviceType : deviceType.Trim().ToLowerInvariant();
        if (!string.IsNullOrWhiteSpace(deviceId)) DeviceId = deviceId.Trim();
        IsActive = true;
        LastSeenAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void TouchLastSeen()
    {
        LastSeenAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Deactivate()
    {
        IsActive = false;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
