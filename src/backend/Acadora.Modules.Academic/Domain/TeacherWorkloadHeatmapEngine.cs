using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record DailyWorkload(
    DayOfWeek DayOfWeek,
    double TotalTeachingHours,
    int TotalSessionsCount,
    bool HasExcessiveConsecutiveHours);

public sealed record TeacherWorkloadProfile(
    Guid TeacherPersonId,
    string TeacherFullName,
    double TotalWeeklyHours,
    int TotalWeeklySessions,
    double FatigueRiskIndex, // ۰ تا ۱۰۰
    bool IsOverloaded,
    IReadOnlyList<DailyWorkload> DailyWorkloads);

public static class TeacherWorkloadHeatmapEngine
{
    public const double MaxSafeWeeklyHours = 30.0;
    public const double MaxConsecutiveSafeHours = 4.0;

    public static TeacherWorkloadProfile CalculateWorkloadProfile(
        Guid teacherPersonId,
        string teacherFullName,
        IEnumerable<ScheduledClassSlot> teacherClasses)
    {
        var classList = teacherClasses.Where(c => c.TeacherPersonId == teacherPersonId).ToList();

        var dailyWorkloads = new List<DailyWorkload>();

        var groupedByDay = classList.GroupBy(c => c.DayOfWeek);

        double totalWeeklyHours = 0.0;
        int totalWeeklySessions = 0;
        int consecutiveBreachDays = 0;

        foreach (DayOfWeek day in Enum.GetValues<DayOfWeek>())
        {
            var dayClasses = classList
                .Where(c => c.DayOfWeek == day)
                .OrderBy(c => c.StartTime)
                .ToList();

            if (dayClasses.Count == 0)
            {
                dailyWorkloads.Add(new DailyWorkload(day, 0.0, 0, false));
                continue;
            }

            double dayHours = 0.0;
            double maxConsecutiveBlock = 0.0;
            double currentConsecutiveBlock = 0.0;
            TimeSpan? previousEndTime = null;

            foreach (var cls in dayClasses)
            {
                var durationHours = (cls.EndTime - cls.StartTime).TotalHours;
                dayHours += durationHours;

                if (previousEndTime.HasValue && (cls.StartTime - previousEndTime.Value).TotalMinutes <= 15)
                {
                    // Consecutive without meaningful break
                    currentConsecutiveBlock += durationHours;
                }
                else
                {
                    currentConsecutiveBlock = durationHours;
                }

                maxConsecutiveBlock = Math.Max(maxConsecutiveBlock, currentConsecutiveBlock);
                previousEndTime = cls.EndTime;
            }

            bool hasExcessive = maxConsecutiveBlock > MaxConsecutiveSafeHours;
            if (hasExcessive)
            {
                consecutiveBreachDays++;
            }

            totalWeeklyHours += dayHours;
            totalWeeklySessions += dayClasses.Count;

            dailyWorkloads.Add(new DailyWorkload(
                DayOfWeek: day,
                TotalTeachingHours: Math.Round(dayHours, 1),
                TotalSessionsCount: dayClasses.Count,
                HasExcessiveConsecutiveHours: hasExcessive
            ));
        }

        // Calculate Fatigue Risk Index (0 - 100)
        double weeklyLoadRatio = Math.Min(1.5, totalWeeklyHours / MaxSafeWeeklyHours);
        double baseFatigue = weeklyLoadRatio * 60.0;
        double consecutivePenalty = consecutiveBreachDays * 15.0;

        double fatigueIndex = Math.Clamp(baseFatigue + consecutivePenalty, 0.0, 100.0);
        bool isOverloaded = totalWeeklyHours > MaxSafeWeeklyHours || fatigueIndex >= 80.0;

        return new TeacherWorkloadProfile(
            TeacherPersonId: teacherPersonId,
            TeacherFullName: teacherFullName,
            TotalWeeklyHours: Math.Round(totalWeeklyHours, 1),
            TotalWeeklySessions: totalWeeklySessions,
            FatigueRiskIndex: Math.Round(fatigueIndex, 1),
            IsOverloaded: isOverloaded,
            DailyWorkloads: dailyWorkloads.AsReadOnly()
        );
    }
}
