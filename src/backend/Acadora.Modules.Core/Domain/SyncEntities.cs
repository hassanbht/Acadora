using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum SyncCommandStatus
{
    Applied = 1,
    Duplicate = 2,
    Rejected = 3,
    Conflict = 4
}

public sealed record SyncCommandEnvelope(
    Guid CommandId,
    string CommandType,
    Guid? AggregateId,
    string PayloadJson,
    DateTime ClientCreatedAtUtc,
    string DeviceId,
    int BaseVersion = 1,
    int AttemptsCount = 0);

public sealed record SyncCommandResult(
    Guid CommandId,
    SyncCommandStatus Status,
    string? AppliedResultJson = null,
    string? ServerStateJson = null,
    string? ErrorMessage = null,
    DateTime ProcessedAtUtc = default);

public sealed class SyncCommandLog : AggregateRoot<Guid>
{
    public Guid CommandId { get; private set; }
    public string CommandType { get; private set; } = string.Empty;
    public string DeviceId { get; private set; } = string.Empty;
    public SyncCommandStatus Status { get; private set; }
    public DateTime ServerProcessedAtUtc { get; private set; }
    public string? AppliedResultJson { get; private set; }
    public string? ErrorMessage { get; private set; }

    private SyncCommandLog() { }

    public static SyncCommandLog Record(
        Guid tenantId,
        Guid commandId,
        string commandType,
        string deviceId,
        SyncCommandStatus status,
        string? appliedResultJson = null,
        string? errorMessage = null)
    {
        return new SyncCommandLog
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            CommandId = commandId,
            CommandType = commandType.Trim(),
            DeviceId = deviceId.Trim(),
            Status = status,
            ServerProcessedAtUtc = DateTime.UtcNow,
            AppliedResultJson = appliedResultJson,
            ErrorMessage = errorMessage,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public enum ChangeFeedAction
{
    Upsert = 1,
    Delete = 2
}

public sealed record SyncChangeFeedItem(
    long SequenceNumber,
    string EntityType,
    Guid EntityId,
    ChangeFeedAction Action,
    string DataJson,
    DateTime OccurredAtUtc);
