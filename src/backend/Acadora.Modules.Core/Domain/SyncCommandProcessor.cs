using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed record SyncCommandItem(
    string CommandId,
    string CommandType, // "MarkAttendance", "UpdateStudentNotes", "RecordJournal"
    string PayloadJson,
    DateTime ClientTimestampUtc,
    string IdempotencyKey);

public sealed record SyncCommandExecutionResult(
    string CommandId,
    bool IsSuccess,
    string? ErrorMessage,
    DateTime ExecutedAtUtc);

public sealed record SyncPullRequest(
    Guid TenantId,
    string ClientId,
    long CursorSequence,
    DateTime? SinceUtc);

public sealed record SyncPullDataPacket(
    long NewCursorSequence,
    List<object> ChangedEntities,
    DateTime ServerTimestampUtc,
    bool HasMore);

public sealed class SyncCommandProcessor
{
    private readonly HashSet<string> _processedIdempotencyKeys = new();

    public List<SyncCommandExecutionResult> ProcessBatch(
        Guid tenantId,
        List<SyncCommandItem> commands,
        Func<SyncCommandItem, Result> commandExecutor)
    {
        var results = new List<SyncCommandExecutionResult>();

        foreach (var cmd in commands)
        {
            if (_processedIdempotencyKeys.Contains(cmd.IdempotencyKey))
            {
                // Idempotent duplicate replay
                results.Add(new SyncCommandExecutionResult(
                    cmd.CommandId,
                    IsSuccess: true,
                    ErrorMessage: null,
                    ExecutedAtUtc: DateTime.UtcNow
                ));
                continue;
            }

            try
            {
                var execResult = commandExecutor(cmd);
                if (execResult.IsSuccess)
                {
                    _processedIdempotencyKeys.Add(cmd.IdempotencyKey);
                    results.Add(new SyncCommandExecutionResult(
                        cmd.CommandId,
                        IsSuccess: true,
                        ErrorMessage: null,
                        ExecutedAtUtc: DateTime.UtcNow
                    ));
                }
                else
                {
                    results.Add(new SyncCommandExecutionResult(
                        cmd.CommandId,
                        IsSuccess: false,
                        ErrorMessage: execResult.Error.Message,
                        ExecutedAtUtc: DateTime.UtcNow
                    ));
                }
            }
            catch (Exception ex)
            {
                results.Add(new SyncCommandExecutionResult(
                    cmd.CommandId,
                    IsSuccess: false,
                    ErrorMessage: ex.Message,
                    ExecutedAtUtc: DateTime.UtcNow
                ));
            }
        }

        return results;
    }
}
