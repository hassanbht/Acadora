using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record GenerateSessionsPlanRequest(
    Guid TenantId,
    Guid ClassGroupId,
    Guid TeacherPersonId,
    Guid RoomId,
    DateTime StartDateUtc,
    List<DayOfWeek> DaysOfWeek,
    TimeSpan StartTime,
    TimeSpan Duration,
    int TotalSessionsCount,
    List<DateTime>? ExcludedHolidaysUtc = null);

public sealed record GeneratedSessionItem(
    int SessionNumber,
    DateTime ScheduledStartUtc,
    DateTime ScheduledEndUtc,
    Guid RoomId,
    Guid TeacherPersonId,
    bool IsHolidayConflict = false);

public sealed record SchedulingConflictDetail(
    int SessionNumber,
    DateTime ProposedTimeUtc,
    string ConflictType, // "TeacherConflict", "RoomConflict", "HolidayConflict"
    string Message);

public sealed record SessionGenerationResult(
    bool HasConflicts,
    List<GeneratedSessionItem> ProposedSessions,
    List<SchedulingConflictDetail> Conflicts);

public sealed class SessionGeneratorService
{
    public SessionGenerationResult GenerateSchedule(
        GenerateSessionsPlanRequest request,
        List<ClassSession>? existingOccupiedSessions = null)
    {
        var sessions = new List<GeneratedSessionItem>();
        var conflicts = new List<SchedulingConflictDetail>();
        var holidays = (request.ExcludedHolidaysUtc ?? new List<DateTime>())
            .Select(h => h.Date)
            .ToHashSet();

        var occupied = existingOccupiedSessions ?? new List<ClassSession>();

        var currentDate = request.StartDateUtc.Date;
        int sessionNumber = 1;

        // Search up to 365 days ahead to place N sessions
        int safetyLoopLimit = 365;
        while (sessionNumber <= request.TotalSessionsCount && safetyLoopLimit-- > 0)
        {
            if (request.DaysOfWeek.Contains(currentDate.DayOfWeek))
            {
                var startUtc = currentDate.Add(request.StartTime);
                var endUtc = startUtc.Add(request.Duration);

                // 1. Check Holiday Conflict
                if (holidays.Contains(currentDate))
                {
                    conflicts.Add(new SchedulingConflictDetail(
                        sessionNumber,
                        startUtc,
                        "HolidayConflict",
                        $"جلسه شماره {sessionNumber} در تاریخ {JalaliDate.FromDateTimeUtc(startUtc)} مصادف با تعطیل رسمی است و به روز بعد موکول می‌شود."
                    ));
                    currentDate = currentDate.AddDays(1);
                    continue;
                }

                // 2. Check Teacher Conflict
                var teacherConflict = occupied.FirstOrDefault(s =>
                    s.TeacherPersonId == request.TeacherPersonId &&
                    s.ScheduledStartUtc < endUtc &&
                    s.ScheduledEndUtc > startUtc);

                if (teacherConflict != null)
                {
                    conflicts.Add(new SchedulingConflictDetail(
                        sessionNumber,
                        startUtc,
                        "TeacherConflict",
                        $"تداخل زمانی مدرس در تاریخ {JalaliDate.FromDateTimeUtc(startUtc)} با کلاس دیگر ({teacherConflict.Id})."
                    ));
                }

                // 3. Check Room Conflict
                var roomConflict = occupied.FirstOrDefault(s =>
                    s.RoomId == request.RoomId &&
                    s.ScheduledStartUtc < endUtc &&
                    s.ScheduledEndUtc > startUtc);

                if (roomConflict != null)
                {
                    conflicts.Add(new SchedulingConflictDetail(
                        sessionNumber,
                        startUtc,
                        "RoomConflict",
                        $"تداخل زمانی آتلیه/اتاق انتخابی در تاریخ {JalaliDate.FromDateTimeUtc(startUtc)} با جلسه فعال دیگر."
                    ));
                }

                sessions.Add(new GeneratedSessionItem(
                    SessionNumber: sessionNumber,
                    ScheduledStartUtc: startUtc,
                    ScheduledEndUtc: endUtc,
                    RoomId: request.RoomId,
                    TeacherPersonId: request.TeacherPersonId
                ));

                sessionNumber++;
            }

            currentDate = currentDate.AddDays(1);
        }

        return new SessionGenerationResult(
            HasConflicts: conflicts.Any(c => c.ConflictType != "HolidayConflict"),
            ProposedSessions: sessions,
            Conflicts: conflicts
        );
    }
}
