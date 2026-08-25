using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class AuditLogEntry : Entity<Guid>
{
    public Guid? ActorUserId { get; private set; }
    public string? ActorUsername { get; private set; }
    public string Action { get; private set; } = string.Empty;
    public string EntityName { get; private set; } = string.Empty;
    public string EntityId { get; private set; } = string.Empty;
    public string? OldValuesJson { get; private set; }
    public string? NewValuesJson { get; private set; }
    public string? Reason { get; private set; }
    public string? ClientIp { get; private set; }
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
        string? clientIp = null)
    {
        return new AuditLogEntry
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ActorUserId = actorUserId,
            ActorUsername = actorUsername,
            Action = action.Trim(),
            EntityName = entityName.Trim(),
            EntityId = entityId.Trim(),
            OldValuesJson = oldValuesJson,
            NewValuesJson = newValuesJson,
            Reason = reason?.Trim(),
            ClientIp = clientIp?.Trim(),
            OccurredAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
