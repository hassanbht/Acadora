using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

/// وضعیت واقعی جلسه روی سرور را برمی‌گرداند (پیاده‌سازی EF-backed در Infrastructure، بر پایه همان جدول ClassSession که مسیر REST مستقیم می‌نویسد)
public interface ISyncStateProvider
{
    Task<bool> IsSessionFinalizedAsync(Guid sessionId);
    Task<bool> IsSessionCancelledAsync(Guid sessionId);
    Task<string> GetSessionServerStateJsonAsync(Guid sessionId);
}

/// تصمیم‌گیری خالص (Pure) درباره یک دستور آفلاین بر اساس وضعیت واقعی سرور.
/// Idempotency و ماندگاری فید تغییرات مسئولیت لایه API/Persistence است (P1-037 & P1-038)،
/// چون این پروژه (Modules.Core) به AppDbContext در Infrastructure دسترسی ندارد.
public sealed class OfflineSyncEngine
{
    public async Task<SyncCommandResult> ProcessCommandAsync(
        SyncCommandEnvelope cmd,
        ISyncStateProvider stateProvider)
    {
        if (cmd.CommandType == "attendance.finalize" && cmd.AggregateId.HasValue)
        {
            var sessionId = cmd.AggregateId.Value;

            if (await stateProvider.IsSessionCancelledAsync(sessionId))
            {
                return new SyncCommandResult(
                    cmd.CommandId,
                    SyncCommandStatus.Rejected,
                    ErrorMessage: "جلسه سمت سرور لغو شده است و امکان ثبت حضور و غیاب وجود ندارد",
                    ProcessedAtUtc: DateTime.UtcNow);
            }

            if (await stateProvider.IsSessionFinalizedAsync(sessionId))
            {
                // Conflict Rule: First Finalize Wins -> Conflict with server state for human review
                return new SyncCommandResult(
                    cmd.CommandId,
                    SyncCommandStatus.Conflict,
                    ServerStateJson: await stateProvider.GetSessionServerStateJsonAsync(sessionId),
                    ErrorMessage: "جلسه قبلاً توسط کاربر دیگری در سرور نهایی‌سازی شده است",
                    ProcessedAtUtc: DateTime.UtcNow);
            }

            return new SyncCommandResult(
                cmd.CommandId,
                SyncCommandStatus.Applied,
                AppliedResultJson: "{\"status\":\"Finalized\",\"finalizedAt\":\"" + DateTime.UtcNow.ToString("O") + "\"}",
                ProcessedAtUtc: DateTime.UtcNow);
        }

        // Normal command (attendance.record, notes.save, form.submit, etc.)
        return new SyncCommandResult(
            cmd.CommandId,
            SyncCommandStatus.Applied,
            AppliedResultJson: "{\"applied\":true}",
            ProcessedAtUtc: DateTime.UtcNow);
    }
}
