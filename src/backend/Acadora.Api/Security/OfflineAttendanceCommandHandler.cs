using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>
/// Phase 2 (P1) — applies one offline command pushed to <c>POST /api/v1/sync/commands</c>. Before Phase 2 every
/// command except <c>attendance.finalize</c> was answered "Applied" without writing anything, so offline attendance
/// never reached the database. Commands now go through the same rules as the online endpoints
/// (<see cref="AttendanceWriteGuard"/>): capability, session scope (teacher ↔ class assignment from the token),
/// cancelled/finalized state and per-student enrollment validity. Idempotency stays in <c>sync_command_log</c>
/// (handled by the endpoint); this class only decides and stages changes — the caller saves them together with the
/// log row in one SaveChanges, so an applied command and its log entry are atomic.
///
/// Conflict policy (docs/07-OFFLINE-SYNC-SPEC.md §قواعد حل تعارض, <c>academy-offline-sync</c> skill):
/// duplicate commandId → duplicate; session finalized → conflict ("first finalize wins") with server state;
/// session cancelled → rejected. The spec does not define "offline Present vs. a newer online edit by someone else
/// on a non-finalized session". Following its rule "never silently merge — if in doubt, show the human", such a
/// command is returned as <c>conflict</c> with the server values and nothing is written. This is recorded as an open
/// DOMAIN DECISION in docs/07 and docs/09 (Phase 2), not an invented business rule.
/// </summary>
public static class OfflineAttendanceCommandHandler
{
    public static readonly IReadOnlySet<string> MarkCommandTypes =
        new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "MarkAttendance", "attendance.mark", "attendance.record" };

    public static readonly IReadOnlySet<string> ConfirmCommandTypes =
        new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "ConfirmSessionJournal", "attendance.confirm" };

    private sealed record MarkEntry(Guid StudentId, AttendanceStatus Status, int LateMinutes, string? Notes);

    public static async Task<SyncCommandResult> ApplyAsync(
        SyncCommandEnvelope cmd,
        AppDbContext db,
        IAccessScope scope,
        ITenantContext tenant,
        IClock clock,
        OfflineSyncEngine engine,
        ISyncStateProvider stateProvider,
        CancellationToken ct = default)
    {
        JsonElement payload;
        try
        {
            payload = string.IsNullOrWhiteSpace(cmd.PayloadJson)
                ? default
                : JsonDocument.Parse(cmd.PayloadJson).RootElement.Clone();
        }
        catch (JsonException)
        {
            return Rejected(cmd, clock, "sync.payload_invalid", "محتوای دستور قابل خواندن نیست");
        }

        var sessionId = cmd.AggregateId ?? ReadGuid(payload, "sessionId");

        if (MarkCommandTypes.Contains(cmd.CommandType))
            return await ApplyMarkAsync(cmd, payload, sessionId, db, scope, tenant, clock, stateProvider, ct);

        if (ConfirmCommandTypes.Contains(cmd.CommandType))
            return await ApplyConfirmAsync(cmd, payload, sessionId, db, scope, tenant, clock, stateProvider, ct);

        if (string.Equals(cmd.CommandType, "attendance.finalize", StringComparison.OrdinalIgnoreCase))
        {
            if (!tenant.HasPermission(AppPermissions.AttendanceFinalize))
                return Rejected(cmd, clock, "auth.forbidden", "مجوز نهایی‌سازی جلسه را ندارید");
            if (sessionId is not { } sid || !await scope.CanAccessSessionAsync(db, sid, ct))
                return Rejected(cmd, clock, "session.not_found", "جلسه کلاسی یافت نشد");

            // Cancelled → rejected, already finalized → conflict (existing pure decision in OfflineSyncEngine).
            var decision = await engine.ProcessCommandAsync(cmd with { AggregateId = sid }, stateProvider);
            if (decision.Status != SyncCommandStatus.Applied)
                return decision;
            // Finalization posts session-credit ledger entries (AGENTS.md rule 6); it is never faked offline.
            return Rejected(cmd, clock, "sync.finalize_online_only",
                "نهایی‌سازی جلسه فقط به‌صورت آنلاین (POST .../finalize) انجام می‌شود؛ حضور و غیاب همگام شد ولی جلسه هنوز نهایی نشده است");
        }

        return Rejected(cmd, clock, "sync.unsupported_command", $"نوع دستور «{cmd.CommandType}» پشتیبانی نمی‌شود");
    }

    private static async Task<SyncCommandResult> ApplyMarkAsync(
        SyncCommandEnvelope cmd, JsonElement payload, Guid? sessionId, AppDbContext db, IAccessScope scope,
        ITenantContext tenant, IClock clock, ISyncStateProvider stateProvider, CancellationToken ct)
    {
        if (!tenant.HasPermission(AppPermissions.AttendanceMark))
            return Rejected(cmd, clock, "auth.forbidden", "مجوز ثبت حضور و غیاب را ندارید");
        if (sessionId is not { } sid)
            return Rejected(cmd, clock, "sync.session_required", "شناسه جلسه در دستور مشخص نیست");

        var entries = ReadEntries(payload);
        if (entries == null || entries.Count == 0)
            return Rejected(cmd, clock, "sync.payload_invalid", "فهرست حضور و غیاب در دستور خالی یا نامعتبر است");

        var guard = await AttendanceWriteGuard.CheckAsync(db, scope, sid, entries.Select(e => e.StudentId).ToList(), ct);
        if (guard.Outcome == AttendanceGuardOutcome.SessionFinalized)
            return Conflict(cmd, clock, await stateProvider.GetSessionServerStateJsonAsync(sid),
                "جلسه قبلاً در سرور نهایی شده است (اولین نهایی‌سازی معتبر است)؛ برای تغییر از مسیر اصلاحیه استفاده کنید");
        if (!guard.IsAllowed)
        {
            var (code, message) = AttendanceWriteGuard.Describe(guard);
            var detail = guard.RejectedStudentIds.Count > 0 ? $" ({string.Join(", ", guard.RejectedStudentIds)})" : string.Empty;
            return Rejected(cmd, clock, code, message + detail);
        }

        var session = guard.Session!;
        var studentIds = entries.Select(e => e.StudentId).ToList();
        var existing = await db.AttendanceRecords
            .Where(a => a.ClassSessionId == sid && studentIds.Contains(a.StudentPersonId))
            .ToDictionaryAsync(a => a.StudentPersonId, ct);

        // Someone else already recorded a different value online → show the human, never overwrite silently.
        var me = tenant.UserId;
        var conflicts = entries
            .Where(e => existing.TryGetValue(e.StudentId, out var r) && r.RecordedByUserId != null && r.RecordedByUserId != me && r.Status != e.Status)
            .Select(e => existing[e.StudentId])
            .ToList();
        if (conflicts.Count > 0)
        {
            var serverState = JsonSerializer.Serialize(new
            {
                sessionId = sid,
                status = session.Status.ToString(),
                records = conflicts.Select(r => new { studentId = r.StudentPersonId, status = r.Status.ToString(), recordedByUserId = r.RecordedByUserId, updatedAtUtc = r.UpdatedAtUtc ?? r.CreatedAtUtc })
            });
            return Conflict(cmd, clock, serverState, "حضور و غیاب برخی هنرجویان پس از ثبت آفلاین شما توسط کاربر دیگری تغییر کرده است؛ لطفاً بررسی کنید");
        }

        foreach (var e in entries)
        {
            if (existing.TryGetValue(e.StudentId, out var record))
            {
                record.Update(e.Status, AttendanceChannelType.TeacherApp, clock.UtcNow, e.LateMinutes, null, e.Notes, me);
            }
            else
            {
                db.AttendanceRecords.Add(new AttendanceRecord(
                    session.TenantId, sid, e.StudentId, e.Status, AttendanceChannelType.TeacherApp,
                    clock.UtcNow, e.LateMinutes, null, e.Notes, me));
            }
        }

        return new SyncCommandResult(cmd.CommandId, SyncCommandStatus.Applied,
            AppliedResultJson: JsonSerializer.Serialize(new { applied = true, sessionId = sid, records = entries.Count }),
            ProcessedAtUtc: clock.UtcNow);
    }

    private static async Task<SyncCommandResult> ApplyConfirmAsync(
        SyncCommandEnvelope cmd, JsonElement payload, Guid? sessionId, AppDbContext db, IAccessScope scope,
        ITenantContext tenant, IClock clock, ISyncStateProvider stateProvider, CancellationToken ct)
    {
        if (!tenant.HasPermission(AppPermissions.AttendanceMark))
            return Rejected(cmd, clock, "auth.forbidden", "مجوز تأیید جلسه را ندارید");
        if (sessionId is not { } sid)
            return Rejected(cmd, clock, "sync.session_required", "شناسه جلسه در دستور مشخص نیست");

        var guard = await AttendanceWriteGuard.CheckAsync(db, scope, sid, Array.Empty<Guid>(), ct);
        if (guard.Outcome == AttendanceGuardOutcome.SessionFinalized)
            return Conflict(cmd, clock, await stateProvider.GetSessionServerStateJsonAsync(sid), "جلسه قبلاً در سرور نهایی شده است");
        if (!guard.IsAllowed)
        {
            var (code, message) = AttendanceWriteGuard.Describe(guard);
            return Rejected(cmd, clock, code, message);
        }

        var existing = await db.TeacherSessionConfirmations.FirstOrDefaultAsync(c => c.ClassSessionId == sid, ct);
        if (existing != null)
        {
            var serverState = JsonSerializer.Serialize(new { sessionId = sid, confirmedByTeacherPersonId = existing.TeacherPersonId, confirmedAtUtc = existing.ConfirmedAtUtc });
            return Conflict(cmd, clock, serverState, "این جلسه قبلاً تأیید شده است");
        }

        var session = guard.Session!;
        // The confirming teacher is the authenticated teacher (or the scheduled teacher when staff confirms) — never a client id.
        var teacherPersonId = scope.IsTeacher && scope.PersonId is { } pid ? pid : session.TeacherPersonId;
        db.TeacherSessionConfirmations.Add(new TeacherSessionConfirmation(
            session.TenantId, sid, teacherPersonId,
            ReadString(payload, "topicsCovered") ?? "مباحث آموزشی تدریس‌شده جلسه",
            ReadString(payload, "homeworkAssigned") ?? ReadString(payload, "notes")));

        return new SyncCommandResult(cmd.CommandId, SyncCommandStatus.Applied,
            AppliedResultJson: JsonSerializer.Serialize(new { confirmed = true, sessionId = sid }),
            ProcessedAtUtc: clock.UtcNow);
    }

    private static List<MarkEntry>? ReadEntries(JsonElement payload)
    {
        if (payload.ValueKind != JsonValueKind.Object)
            return null;

        var items = new List<JsonElement>();
        if (TryGet(payload, "attendance", out var list) && list.ValueKind == JsonValueKind.Array)
            items.AddRange(list.EnumerateArray());
        else
            items.Add(payload); // single-record form: { studentPersonId, status, lateMinutes, notes }

        var result = new List<MarkEntry>();
        foreach (var item in items)
        {
            var studentId = ReadGuid(item, "studentPersonId") ?? ReadGuid(item, "studentId");
            var status = ParseStatus(ReadString(item, "status"));
            if (studentId is not { } id || id == Guid.Empty || status == null)
                return null;
            var late = TryGet(item, "lateMinutes", out var l) && l.ValueKind == JsonValueKind.Number ? Math.Max(l.GetInt32(), 0) : 0;
            result.Add(new MarkEntry(id, status.Value, late, ReadString(item, "notes")));
        }

        // The last value for the same student within one command wins (a device edit history, not two students).
        return result.GroupBy(e => e.StudentId).Select(g => g.Last()).ToList();
    }

    private static AttendanceStatus? ParseStatus(string? raw) => raw?.Trim().ToLowerInvariant() switch
    {
        "present" or "1" => AttendanceStatus.Present,
        "absent" or "2" => AttendanceStatus.Absent,
        "late" or "3" => AttendanceStatus.Late,
        "excused" or "4" => AttendanceStatus.Excused,
        // Flutter "makeupGuest": a make-up attendee who is physically present (validated by the guard's make-up rule).
        "makeupguest" => AttendanceStatus.Present,
        _ => null
    };

    private static bool TryGet(JsonElement e, string name, out JsonElement value)
    {
        value = default;
        if (e.ValueKind != JsonValueKind.Object) return false;
        foreach (var p in e.EnumerateObject())
        {
            if (string.Equals(p.Name, name, StringComparison.OrdinalIgnoreCase))
            {
                value = p.Value;
                return true;
            }
        }
        return false;
    }

    private static string? ReadString(JsonElement e, string name) =>
        TryGet(e, name, out var v) ? v.ValueKind switch
        {
            JsonValueKind.String => v.GetString(),
            JsonValueKind.Number => v.GetRawText(),
            _ => null
        } : null;

    private static Guid? ReadGuid(JsonElement e, string name) =>
        Guid.TryParse(ReadString(e, name), out var g) ? g : null;

    private static SyncCommandResult Rejected(SyncCommandEnvelope cmd, IClock clock, string code, string message) =>
        new(cmd.CommandId, SyncCommandStatus.Rejected,
            ServerStateJson: JsonSerializer.Serialize(new { error = code }),
            ErrorMessage: message, ProcessedAtUtc: clock.UtcNow);

    private static SyncCommandResult Conflict(SyncCommandEnvelope cmd, IClock clock, string serverStateJson, string message) =>
        new(cmd.CommandId, SyncCommandStatus.Conflict, ServerStateJson: serverStateJson, ErrorMessage: message, ProcessedAtUtc: clock.UtcNow);
}
