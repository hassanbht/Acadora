using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

public enum AttendanceGuardOutcome
{
    Allowed = 0,
    /// <summary>Session unknown or outside the caller's scope (teacher: not their class / substitution).</summary>
    SessionNotFound = 1,
    SessionCancelled = 2,
    /// <summary>Already finalized — "first finalize wins"; changes go through the correction flow.</summary>
    SessionFinalized = 3,
    /// <summary>At least one student has no enrollment valid for this session.</summary>
    StudentNotEnrolled = 4
}

public sealed record AttendanceGuardResult(AttendanceGuardOutcome Outcome, ClassSession? Session, IReadOnlyList<Guid> RejectedStudentIds)
{
    public bool IsAllowed => Outcome == AttendanceGuardOutcome.Allowed;
}

/// <summary>
/// Phase 2 (P1) — the one gate every attendance write passes (online REST mark / quick-mark and offline
/// /sync/commands), so both paths enforce identical rules:
/// <list type="number">
/// <item>Session → Class → Teacher assignment → authenticated caller: the session must be in the caller's
/// <see cref="IAccessScope.SessionIds"/> (teacher = own/assistant classes or substitution; branch staff = their
/// branches). The teacher id is never taken from the client.</item>
/// <item>Cancelled sessions are rejected; finalized sessions are refused (correction has its own endpoint that
/// requires <c>attendance.correct</c>).</item>
/// <item>Every student must hold an enrollment valid for that session: same class, created no later than the
/// session end, and either active (PendingPayment/Confirmed/Completed) or dropped/transferred only after the
/// session started — or an approved make-up request targeting exactly this session. Belonging to the academy
/// is not enough.</item>
/// </list>
/// </summary>
public static class AttendanceWriteGuard
{
    private static readonly EnrollmentStatus[] ValidStatuses =
        [EnrollmentStatus.PendingPayment, EnrollmentStatus.Confirmed, EnrollmentStatus.Completed];

    private static readonly EnrollmentStatus[] EndedStatuses =
        [EnrollmentStatus.Dropped, EnrollmentStatus.Transferred];

    public static async Task<AttendanceGuardResult> CheckAsync(
        AppDbContext db, IAccessScope scope, Guid sessionId, IReadOnlyCollection<Guid> studentIds, CancellationToken ct = default)
    {
        var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId, ct);
        if (session == null || !await scope.CanAccessSessionAsync(db, sessionId, ct))
            return new(AttendanceGuardOutcome.SessionNotFound, null, Array.Empty<Guid>());
        if (session.Status == SessionStatus.Cancelled)
            return new(AttendanceGuardOutcome.SessionCancelled, session, Array.Empty<Guid>());
        if (session.Status == SessionStatus.Finalized)
            return new(AttendanceGuardOutcome.SessionFinalized, session, Array.Empty<Guid>());

        var valid = await ValidStudentIdsAsync(db, session, studentIds, ct);
        var rejected = studentIds.Where(id => !valid.Contains(id)).Distinct().ToList();
        return rejected.Count > 0
            ? new(AttendanceGuardOutcome.StudentNotEnrolled, session, rejected)
            : new(AttendanceGuardOutcome.Allowed, session, Array.Empty<Guid>());
    }

    /// <summary>Students (of the given ids) whose enrollment / make-up makes them valid attendees of the session.</summary>
    public static async Task<HashSet<Guid>> ValidStudentIdsAsync(
        AppDbContext db, ClassSession session, IReadOnlyCollection<Guid> studentIds, CancellationToken ct = default)
    {
        var ids = studentIds.Distinct().ToList();
        var sessionStart = session.ScheduledStartUtc;
        var sessionEnd = session.ScheduledEndUtc;

        var enrolled = await db.Enrollments
            .Where(e => e.ClassGroupId == session.ClassGroupId && ids.Contains(e.StudentPersonId) && e.EnrolledAtUtc <= sessionEnd)
            .Where(e => ValidStatuses.Contains(e.Status) ||
                        (EndedStatuses.Contains(e.Status) && e.DroppedAtUtc != null && e.DroppedAtUtc > sessionStart))
            .Select(e => e.StudentPersonId)
            .ToListAsync(ct);

        var makeupGuests = await db.MakeupSessionRequests
            .Where(m => m.TargetClassSessionId == session.Id && ids.Contains(m.StudentPersonId) &&
                        (m.Status == MakeupSessionStatus.Approved || m.Status == MakeupSessionStatus.Completed))
            .Select(m => m.StudentPersonId)
            .ToListAsync(ct);

        return enrolled.Concat(makeupGuests).ToHashSet();
    }

    /// <summary>Error code/message pair for a non-allowed outcome (shared by REST and sync responses).</summary>
    public static (string Code, string Message) Describe(AttendanceGuardResult result) => result.Outcome switch
    {
        AttendanceGuardOutcome.SessionNotFound => ("session.not_found", "جلسه کلاسی یافت نشد"),
        AttendanceGuardOutcome.SessionCancelled => ("session.cancelled", "جلسه لغو شده است و امکان ثبت حضور و غیاب وجود ندارد"),
        AttendanceGuardOutcome.SessionFinalized => ("session.already_finalized", "جلسه قبلاً نهایی شده است؛ تغییر فقط از مسیر اصلاحیه (attendance.correct) ممکن است"),
        AttendanceGuardOutcome.StudentNotEnrolled => ("attendance.student_not_enrolled", "هنرجو ثبت‌نام معتبری برای این جلسه ندارد"),
        _ => ("ok", "ok")
    };

    public static IResult ToHttp(AttendanceGuardResult result)
    {
        var (code, message) = Describe(result);
        return result.Outcome switch
        {
            AttendanceGuardOutcome.SessionNotFound => Results.NotFound(new { error = code, message }),
            AttendanceGuardOutcome.StudentNotEnrolled => Results.UnprocessableEntity(new { error = code, message, studentIds = result.RejectedStudentIds }),
            _ => Results.Conflict(new { error = code, message })
        };
    }
}
