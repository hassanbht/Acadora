using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class RefreshToken : Entity<Guid>
{
    public Guid UserId { get; private set; }
    public string TokenHash { get; private set; } = string.Empty;
    public DateTime ExpiresAtUtc { get; private set; }
    public DateTime? RevokedAtUtc { get; private set; }
    public Guid? ReplacedByTokenId { get; private set; }
    public string? DeviceId { get; private set; }

    private RefreshToken() { }

    public static RefreshToken Create(
        Guid tenantId,
        Guid userId,
        string tokenHash,
        DateTime nowUtc,
        string? deviceId = null,
        int ttlDays = 30)
    {
        return new RefreshToken
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            UserId = userId,
            TokenHash = tokenHash,
            ExpiresAtUtc = nowUtc.AddDays(ttlDays),
            DeviceId = deviceId,
            CreatedAtUtc = nowUtc
        };
    }

    public bool IsActive(DateTime nowUtc) => RevokedAtUtc == null && nowUtc <= ExpiresAtUtc;

    public void Revoke(DateTime nowUtc, Guid? replacedByTokenId = null)
    {
        RevokedAtUtc = nowUtc;
        ReplacedByTokenId = replacedByTokenId;
    }
}
