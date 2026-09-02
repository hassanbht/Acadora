using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record ConflictCheckResult(
    bool HasConflict,
    string? ConflictType = null,
    string? Description = null,
    Guid? ConflictingSessionId = null)
{
    public static ConflictCheckResult NoConflict() => new(false);
    public static ConflictCheckResult TeacherConflict(Guid sessionId, string description) => new(true, "TeacherConflict", description, sessionId);
    public static ConflictCheckResult RoomConflict(Guid sessionId, string description) => new(true, "RoomConflict", description, sessionId);
    public static ConflictCheckResult StudentConflict(Guid sessionId, string description) => new(true, "StudentConflict", description, sessionId);
}

public sealed class ScheduleConflictDetector
{
    public ConflictCheckResult CheckTeacherConflict(
        Guid teacherId,
        DateTime startUtc,
        DateTime endUtc,
        IEnumerable<ClassSession> existingSessions,
        Guid? excludeSessionId = null)
    {
        foreach (var session in existingSessions)
        {
            if (excludeSessionId.HasValue && session.Id == excludeSessionId.Value)
                continue;

            if (session.Status is SessionStatus.Cancelled or SessionStatus.Rescheduled)
                continue;

            var effectiveTeacher = session.SubstituteTeacherPersonId ?? session.TeacherPersonId;
            if (effectiveTeacher == teacherId)
            {
                // Check time overlap: (StartA < EndB) and (EndA > StartB)
                if (startUtc < session.ScheduledEndUtc && endUtc > session.ScheduledStartUtc)
                {
                    return ConflictCheckResult.TeacherConflict(
                        session.Id,
                        $"تداخل زمانی استاد: جلسه شماره {session.SessionNumber} در بازه {session.ScheduledStartUtc:HH:mm} تا {session.ScheduledEndUtc:HH:mm} همپوشانی دارد.");
                }
            }
        }

        return ConflictCheckResult.NoConflict();
    }

    public ConflictCheckResult CheckRoomConflict(
        Guid roomId,
        DateTime startUtc,
        DateTime endUtc,
        IEnumerable<ClassSession> existingSessions,
        Guid? excludeSessionId = null)
    {
        if (roomId == Guid.Empty)
            return ConflictCheckResult.NoConflict();

        foreach (var session in existingSessions)
        {
            if (excludeSessionId.HasValue && session.Id == excludeSessionId.Value)
                continue;

            if (session.Status is SessionStatus.Cancelled or SessionStatus.Rescheduled)
                continue;

            if (session.RoomId.HasValue && session.RoomId.Value == roomId)
            {
                // Check time overlap: (StartA < EndB) and (EndA > StartB)
                if (startUtc < session.ScheduledEndUtc && endUtc > session.ScheduledStartUtc)
                {
                    return ConflictCheckResult.RoomConflict(
                        session.Id,
                        $"تداخل مکانی اتاق: جلسه شماره {session.SessionNumber} در بازه {session.ScheduledStartUtc:HH:mm} تا {session.ScheduledEndUtc:HH:mm} در این اتاق برگزار می‌شود.");
                }
            }
        }

        return ConflictCheckResult.NoConflict();
    }

    public ConflictCheckResult CheckStudentScheduleConflict(
        DateTime startUtc,
        DateTime endUtc,
        IEnumerable<ClassSession> existingStudentSessions)
    {
        foreach (var session in existingStudentSessions)
        {
            if (session.Status is SessionStatus.Cancelled or SessionStatus.Rescheduled)
                continue;

            if (startUtc < session.ScheduledEndUtc && endUtc > session.ScheduledStartUtc)
            {
                return ConflictCheckResult.StudentConflict(
                    session.Id,
                    $"تداخل زمانی هنرجو: همپوشانی با جلسه شماره {session.SessionNumber} کلاس دیگر در بازه {session.ScheduledStartUtc:HH:mm} تا {session.ScheduledEndUtc:HH:mm}.");
            }
        }

        return ConflictCheckResult.NoConflict();
    }
}
