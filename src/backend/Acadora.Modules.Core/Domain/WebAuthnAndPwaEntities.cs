using System.Security.Cryptography;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class WebAuthnCredential : AggregateRoot<Guid>
{
    public Guid UserId { get; private set; }
    public string CredentialIdBase64 { get; private set; } = string.Empty;
    public string PublicKeyBase64 { get; private set; } = string.Empty;
    public string DeviceFriendlyName { get; private set; } = string.Empty;
    public long SignCount { get; private set; } = 0;
    public DateTime RegisteredAtUtc { get; private set; }

    private WebAuthnCredential() { }

    public static WebAuthnCredential Create(
        Guid tenantId,
        Guid userId,
        string credentialIdBase64,
        string publicKeyBase64,
        string deviceFriendlyName)
    {
        return new WebAuthnCredential
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            UserId = userId,
            CredentialIdBase64 = credentialIdBase64.Trim(),
            PublicKeyBase64 = publicKeyBase64.Trim(),
            DeviceFriendlyName = deviceFriendlyName.Trim(),
            SignCount = 0,
            RegisteredAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void IncrementSignCount()
    {
        SignCount++;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class PwaPushSubscription : AggregateRoot<Guid>
{
    public Guid UserId { get; private set; }
    public string Endpoint { get; private set; } = string.Empty;
    public string P256dhKey { get; private set; } = string.Empty;
    public string AuthSecret { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;

    private PwaPushSubscription() { }

    public static PwaPushSubscription Create(
        Guid tenantId,
        Guid userId,
        string endpoint,
        string p256dhKey,
        string authSecret)
    {
        return new PwaPushSubscription
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            UserId = userId,
            Endpoint = endpoint.Trim(),
            P256dhKey = p256dhKey.Trim(),
            AuthSecret = authSecret.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class WebAuthnSecurityEngine
{
    public string GenerateRandomChallengeHex()
    {
        var bytes = RandomNumberGenerator.GetBytes(32);
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }

    public bool VerifyAssertionChallenge(string expectedChallengeHex, string receivedChallengeHex)
    {
        return string.Equals(expectedChallengeHex.Trim(), receivedChallengeHex.Trim(), StringComparison.OrdinalIgnoreCase);
    }
}
