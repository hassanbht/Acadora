using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public interface ISyncStateProvider
{
    bool IsSessionFinalized(Guid sessionId);
    bool IsSessionCancelled(Guid sessionId);
    string GetSessionServerStateJson(Guid sessionId);
}

public sealed class DefaultSyncStateProvider : ISyncStateProvider
{
    private readonly HashSet<Guid> _finalizedSessions = new();
    private readonly HashSet<Guid> _cancelledSessions = new();

    public void MarkFinalized(Guid sessionId) => _finalizedSessions.Add(sessionId);
    public void MarkCancelled(Guid sessionId) => _cancelledSessions.Add(sessionId);

    public bool IsSessionFinalized(Guid sessionId) => _finalizedSessions.Contains(sessionId);
    public bool IsSessionCancelled(Guid sessionId) => _cancelledSessions.Contains(sessionId);

    public string GetSessionServerStateJson(Guid sessionId)
    {
        if (IsSessionFinalized(sessionId))
            return "{\"isFinalized\":true,\"status\":\"Finalized\",\"finalizedBy\":\"teacher-web\"}";
        if (IsSessionCancelled(sessionId))
            return "{\"isCancelled\":true,\"status\":\"Cancelled\",\"reason\":\"تعطیلی رسمی\"}";

        return "{\"status\":\"Scheduled\"}";
    }
}

public sealed class OfflineSyncEngine
{
    private readonly Dictionary<Guid, SyncCommandResult> _processedCommands = new();
    private readonly List<SyncChangeFeedItem> _changeFeed = new();
    private long _currentSequence = 1000;

    public IReadOnlyList<SyncCommandResult> ProcessCommands(
        Guid tenantId,
        IReadOnlyList<SyncCommandEnvelope> commands,
        ISyncStateProvider stateProvider)
    {
        var results = new List<SyncCommandResult>();

        foreach (var cmd in commands)
        {
            // 1. Idempotency Check: if command was already processed, return Duplicate
            if (_processedCommands.TryGetValue(cmd.CommandId, out var existingResult))
            {
                var duplicateResult = new SyncCommandResult(
                    cmd.CommandId,
                    SyncCommandStatus.Duplicate,
                    existingResult.AppliedResultJson,
                    existingResult.ServerStateJson,
                    "دستور قبلاً پردازش شده است",
                    DateTime.UtcNow);

                results.Add(duplicateResult);
                continue;
            }

            // 2. Process Command Based on Type & Conflict Rules
            SyncCommandResult result;

            if (cmd.CommandType == "attendance.finalize" && cmd.AggregateId.HasValue)
            {
                var sessionId = cmd.AggregateId.Value;

                if (stateProvider.IsSessionCancelled(sessionId))
                {
                    result = new SyncCommandResult(
                        cmd.CommandId,
                        SyncCommandStatus.Rejected,
                        ErrorMessage: "جلسه سمت سرور لغو شده است و امکان ثبت حضور و غیاب وجود ندارد",
                        ProcessedAtUtc: DateTime.UtcNow);
                }
                else if (stateProvider.IsSessionFinalized(sessionId))
                {
                    // Conflict Rule: First Finalize Wins -> Conflict with server state for human review
                    result = new SyncCommandResult(
                        cmd.CommandId,
                        SyncCommandStatus.Conflict,
                        ServerStateJson: stateProvider.GetSessionServerStateJson(sessionId),
                        ErrorMessage: "جلسه قبلاً توسط کاربر دیگری در سرور نهایی‌سازی شده است",
                        ProcessedAtUtc: DateTime.UtcNow);
                }
                else
                {
                    // Success
                    result = new SyncCommandResult(
                        cmd.CommandId,
                        SyncCommandStatus.Applied,
                        AppliedResultJson: "{\"status\":\"Finalized\",\"finalizedAt\":\"" + DateTime.UtcNow.ToString("O") + "\"}",
                        ProcessedAtUtc: DateTime.UtcNow);

                    if (stateProvider is DefaultSyncStateProvider defaultProvider)
                        defaultProvider.MarkFinalized(sessionId);
                }
            }
            else
            {
                // Normal command (attendance.record, notes.save, form.submit, etc.)
                result = new SyncCommandResult(
                    cmd.CommandId,
                    SyncCommandStatus.Applied,
                    AppliedResultJson: "{\"applied\":true}",
                    ProcessedAtUtc: DateTime.UtcNow);
            }

            _processedCommands[cmd.CommandId] = result;
            results.Add(result);
        }

        return results;
    }

    public (IReadOnlyList<SyncChangeFeedItem> changes, long nextCursor) PullChanges(
        Guid tenantId,
        long cursorSequence,
        int batchSize = 50)
    {
        var changes = _changeFeed
            .Where(c => c.SequenceNumber > cursorSequence)
            .OrderBy(c => c.SequenceNumber)
            .Take(batchSize)
            .ToList();

        var nextCursor = changes.Count > 0
            ? changes.Max(c => c.SequenceNumber)
            : cursorSequence;

        return (changes, nextCursor);
    }

    public void AppendServerChange(string entityType, Guid entityId, ChangeFeedAction action, string dataJson)
    {
        _currentSequence++;
        _changeFeed.Add(new SyncChangeFeedItem(
            _currentSequence,
            entityType,
            entityId,
            action,
            dataJson,
            DateTime.UtcNow));
    }
}
