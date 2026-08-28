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
