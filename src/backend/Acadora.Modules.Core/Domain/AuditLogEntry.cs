using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AuditActionType
{
    Create = 1,
    Update = 2,
    SoftDelete = 3,
    FinancialTransaction = 4,
    SecurityEvent = 5
}

public sealed class AuditLogEntry : AggregateRoot<Guid>
{
    public Guid? ActorUserId { get; private set; }
    public string? ActorUsername { get; private set; }
    public string? ActorRole { get; private set; }
    public string Action { get; private set; } = string.Empty;
    public AuditActionType ActionType { get; private set; } = AuditActionType.Update;
    public string EntityName { get; private set; } = string.Empty;
    public string EntityId { get; private set; } = string.Empty;
    public string? OldValuesJson { get; private set; }
    public string? NewValuesJson { get; private set; }
    public string? Reason { get; private set; }
    public string? ClientIp { get; private set; }
    public string? UserAgent { get; private set; }
    public DateTime OccurredAtUtc { get; private set; }

    internal AuditLogEntry() { }

    public static AuditLogEntry Create(
        Guid tenantId,
        Guid? actorUserId,
        string? actorUsername,
        string action,
        string entityName,
        string entityId,
        string? oldValuesJson = null,
        string? newValuesJson = null,
        string? reason = null,
        string? clientIp = null,
        AuditActionType actionType = AuditActionType.Update,
        string? userAgent = null)
    {
        return new AuditLogEntry
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ActorUserId = actorUserId,
            ActorUsername = actorUsername,
            ActorRole = actorUsername,
            Action = action.Trim(),
            ActionType = actionType,
            EntityName = entityName.Trim(),
            EntityId = entityId.Trim(),
            OldValuesJson = AuditSanitizer.Sanitize(oldValuesJson),
            NewValuesJson = AuditSanitizer.Sanitize(newValuesJson),
            Reason = reason,
            ClientIp = clientIp,
            UserAgent = userAgent,
            OccurredAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public static class AuditSanitizer
{
    private static readonly string[] SensitiveKeys =
    {
        "password", "pass", "token", "otp", "code", "secret", "apikey",
        "cardnumber", "card_number", "pan", "cvv", "cvv2", "pin",
        // Phase 7 (§35): keys are matched exactly, so entity property names that the audit interceptor serializes
        // (AppUser.PasswordHash, Person.NationalCode, …) were stored and returned by /api/v1/audit/logs unredacted.
        "passwordhash", "codehash", "tokenhash", "refreshtoken", "fcmtoken", "nationalcode", "national_code",
        "encryptedcredentials", "secretkey", "signkey", "keydata", "cardnumbermasked"
    };

    // Regex for 16-digit card numbers: 1234-5678-9012-3456 or 1234567890123456
    private static readonly Regex CardNumberRegex = new(@"\b(?:\d[ -]*?){13,16}\b", RegexOptions.Compiled);

    public static string? Sanitize(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
            return json;

        var sanitized = json;

        // Mask JSON keys matching sensitive patterns: "key": "value" -> "key": "[REDACTED]"
        foreach (var key in SensitiveKeys)
        {
            var pattern = $@"""({key})""\s*:\s*""([^""]+)""";
            sanitized = Regex.Replace(sanitized, pattern, @"""$1"": ""[REDACTED]""", RegexOptions.IgnoreCase);

            var numericPattern = $@"""({key})""\s*:\s*(\d+)";
            sanitized = Regex.Replace(sanitized, numericPattern, @"""$1"": ""[REDACTED]""", RegexOptions.IgnoreCase);
        }

        // Mask raw 16-digit card numbers: keep last 4 digits
        sanitized = CardNumberRegex.Replace(sanitized, match =>
        {
            var digitsOnly = Regex.Replace(match.Value, @"\D", string.Empty);
            if (digitsOnly.Length == 16)
            {
                return $"****-****-****-{digitsOnly[^4..]}";
            }
            return match.Value;
        });

        return sanitized;
    }
}
