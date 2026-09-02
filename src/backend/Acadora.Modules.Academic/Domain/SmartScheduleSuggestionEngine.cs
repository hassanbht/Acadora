namespace Acadora.Modules.Academic.Domain;

public sealed record SuggestedScheduleSlot(
    DayOfWeek DayOfWeek,
    TimeSpan StartTime,
    TimeSpan EndTime,
    DateTime NextOccurrenceStartUtc,
    DateTime NextOccurrenceEndUtc,
    int Score);

/// <summary>
/// موتور پیشنهاد اسلات زمانی آزاد (heuristic ساده، نه ML) که روی داده واقعی جلسات کلاس اجرا می‌شود.
/// تشخیص تداخل واقعی را به ScheduleConflictDetector می‌سپارد و آن را دوباره پیاده‌سازی نمی‌کند.
/// </summary>
public sealed class SmartScheduleSuggestionEngine
{
    // ponytail: به همان فرض «۶۰ ساعت هفتگی = ۶ روز کاری × ۱۰ ساعت» که در گزارش اشغال اتاق
    // (Program.cs, room-utilization) استفاده شده وفادار می‌مانیم چون مدل فعلی ساعت کاری واقعی
    // شعبه/اتاق را ذخیره نمی‌کند. وقتی آن مدل اضافه شد، این ثابت‌ها باید از آنجا خوانده شوند.
    private static readonly TimeSpan OperatingHoursStart = TimeSpan.FromHours(9);
    private static readonly TimeSpan OperatingHoursEnd = TimeSpan.FromHours(19);
    private static readonly TimeSpan SlotGranularity = TimeSpan.FromMinutes(60);
    private const int PeakHourStart = 16;
    private const int PeakHourEnd = 20;

    private static readonly DayOfWeek[] AcademyWorkingDays =
    [
        DayOfWeek.Saturday, DayOfWeek.Sunday, DayOfWeek.Monday,
        DayOfWeek.Tuesday, DayOfWeek.Wednesday, DayOfWeek.Thursday
    ];

    public IReadOnlyList<SuggestedScheduleSlot> SuggestSlots(
        Guid teacherPersonId,
        Guid? roomId,
        int desiredDurationMinutes,
        DateTime nowUtc,
        IReadOnlyCollection<ClassSession> teacherSessions,
        IReadOnlyCollection<ClassSession> roomSessions,
        int maxResults = 5)
    {
        var duration = TimeSpan.FromMinutes(desiredDurationMinutes);
        var detector = new ScheduleConflictDetector();
        var candidates = new List<SuggestedScheduleSlot>();

        foreach (var day in AcademyWorkingDays)
        {
            var nextDate = NextOccurrenceOf(nowUtc, day);

            for (var start = OperatingHoursStart; start + duration <= OperatingHoursEnd; start += SlotGranularity)
            {
                var candidateStartUtc = nextDate.Date + start;
                var candidateEndUtc = candidateStartUtc + duration;

                var teacherConflict = detector.CheckTeacherConflict(teacherPersonId, candidateStartUtc, candidateEndUtc, teacherSessions);
                if (teacherConflict.HasConflict)
                    continue;

                if (roomId.HasValue)
                {
                    var roomConflict = detector.CheckRoomConflict(roomId.Value, candidateStartUtc, candidateEndUtc, roomSessions);
                    if (roomConflict.HasConflict)
                        continue;
                }

                var score = ScoreSlot(start, day, teacherSessions);
                candidates.Add(new SuggestedScheduleSlot(day, start, start + duration, candidateStartUtc, candidateEndUtc, score));
            }
        }

        return candidates
            .OrderByDescending(c => c.Score)
            .ThenBy(c => c.DayOfWeek)
            .ThenBy(c => c.StartTime)
            .Take(maxResults)
            .ToList();
    }

    /// <summary>
    /// امتیازدهی ساده و قابل توضیح: ترجیح ساعات غیر اوج، و جریمه برای بارگذاری پشت‌سرهم (back-to-back)
    /// روی برنامه استاد در همان روز.
    /// </summary>
    private static int ScoreSlot(TimeSpan start, DayOfWeek day, IReadOnlyCollection<ClassSession> teacherSessions)
    {
        var score = 100;

        if (start.Hours >= PeakHourStart && start.Hours < PeakHourEnd)
            score -= 30;

        var backToBackCount = teacherSessions.Count(s =>
            s.Status is not (SessionStatus.Cancelled or SessionStatus.Rescheduled) &&
            s.ScheduledStartUtc.DayOfWeek == day &&
            Math.Abs((s.ScheduledStartUtc.TimeOfDay - start).TotalMinutes) <= 30);

        score -= backToBackCount * 10;

        return score;
    }

    private static DateTime NextOccurrenceOf(DateTime fromUtc, DayOfWeek dayOfWeek)
    {
        var daysUntil = ((int)dayOfWeek - (int)fromUtc.DayOfWeek + 7) % 7;
        return fromUtc.Date.AddDays(daysUntil == 0 ? 7 : daysUntil);
    }
}
