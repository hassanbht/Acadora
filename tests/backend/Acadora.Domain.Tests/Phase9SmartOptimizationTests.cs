using Acadora.Modules.Academic.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase9SmartOptimizationTests
{
    [Fact]
    public void SmartScheduleOptimizer_FindsNonConflictingSlotsWithHighEfficiency()
    {
        var teacherId = Guid.NewGuid();
        var room1 = Guid.NewGuid();
        var room2 = Guid.NewGuid();

        var availableSlots = new List<RoomTimeSlot>
        {
            new(room1, "کارگاه دیجیتال ۱", 12, DayOfWeek.Saturday, TimeSpan.FromHours(14), TimeSpan.FromHours(16)),
            new(room1, "کارگاه دیجیتال ۱", 12, DayOfWeek.Saturday, TimeSpan.FromHours(16), TimeSpan.FromHours(18)),
            new(room2, "آتلیه بزرگ ۲", 30, DayOfWeek.Saturday, TimeSpan.FromHours(14), TimeSpan.FromHours(16)),
            new(room1, "کارگاه دیجیتال ۱", 12, DayOfWeek.Saturday, TimeSpan.FromHours(9), TimeSpan.FromHours(11))
        };

        // Existing class in room1 at 14:00 - 16:00
        var existingClasses = new List<ScheduledClassSlot>
        {
            new(Guid.NewGuid(), "انیمیشن مقدماتی", room1, Guid.NewGuid(), DayOfWeek.Saturday, TimeSpan.FromHours(14), TimeSpan.FromHours(16), 10)
        };

        var recommendations = SmartScheduleOptimizerEngine.FindOptimalSlots(
            targetStudentCapacity: 10,
            sessionDuration: TimeSpan.FromHours(2),
            availableRooms: availableSlots,
            existingClasses: existingClasses,
            preferredTeacherId: teacherId
        );

        Assert.NotEmpty(recommendations);

        // Room 1 at 14:00-16:00 is conflicted and MUST be omitted
        Assert.DoesNotContain(recommendations, r => r.RecommendedSlot.RoomId == room1 && r.RecommendedSlot.StartTime == TimeSpan.FromHours(14));

        // Room 1 at 16:00-18:00 has high capacity match (10/12) + prime hours + consecutive bonus -> should be #1
        var topRecommendation = recommendations.First();
        Assert.Equal(room1, topRecommendation.RecommendedSlot.RoomId);
        Assert.Equal(TimeSpan.FromHours(16), topRecommendation.RecommendedSlot.StartTime);
        Assert.True(topRecommendation.EfficiencyScore > 70.0);
    }

    [Fact]
    public void TeacherWorkloadHeatmap_CalculatesFatigueAndOverloadAccurately()
    {
        var teacherId = Guid.NewGuid();

        // Safe workload (12 hours/week)
        var safeClasses = new List<ScheduledClassSlot>
        {
            new(Guid.NewGuid(), "کلاس ۱", Guid.NewGuid(), teacherId, DayOfWeek.Saturday, TimeSpan.FromHours(10), TimeSpan.FromHours(12), 10),
            new(Guid.NewGuid(), "کلاس ۲", Guid.NewGuid(), teacherId, DayOfWeek.Monday, TimeSpan.FromHours(14), TimeSpan.FromHours(16), 8),
            new(Guid.NewGuid(), "کلاس ۳", Guid.NewGuid(), teacherId, DayOfWeek.Wednesday, TimeSpan.FromHours(16), TimeSpan.FromHours(18), 12)
        };

        var safeProfile = TeacherWorkloadHeatmapEngine.CalculateWorkloadProfile(teacherId, "استاد سپهری", safeClasses);

        Assert.Equal(6.0, safeProfile.TotalWeeklyHours);
        Assert.Equal(3, safeProfile.TotalWeeklySessions);
        Assert.False(safeProfile.IsOverloaded);
        Assert.True(safeProfile.FatigueRiskIndex < 40.0);

        // Overloaded & Consecutive Fatigue (6 continuous hours on Saturday + heavy week)
        var heavyClasses = new List<ScheduledClassSlot>
        {
            new(Guid.NewGuid(), "کلاس الف", Guid.NewGuid(), teacherId, DayOfWeek.Saturday, TimeSpan.FromHours(9), TimeSpan.FromHours(12), 10),
            new(Guid.NewGuid(), "کلاس ب", Guid.NewGuid(), teacherId, DayOfWeek.Saturday, TimeSpan.FromHours(12), TimeSpan.FromHours(15), 10), // 6 hrs back-to-back
            new(Guid.NewGuid(), "کلاس ج", Guid.NewGuid(), teacherId, DayOfWeek.Sunday, TimeSpan.FromHours(9), TimeSpan.FromHours(16), 10),   // 7 hrs
            new(Guid.NewGuid(), "کلاس د", Guid.NewGuid(), teacherId, DayOfWeek.Monday, TimeSpan.FromHours(9), TimeSpan.FromHours(16), 10),   // 7 hrs
            new(Guid.NewGuid(), "کلاس ه", Guid.NewGuid(), teacherId, DayOfWeek.Tuesday, TimeSpan.FromHours(9), TimeSpan.FromHours(16), 10),  // 7 hrs
            new(Guid.NewGuid(), "کلاس و", Guid.NewGuid(), teacherId, DayOfWeek.Wednesday, TimeSpan.FromHours(9), TimeSpan.FromHours(16), 10) // 7 hrs -> Total 34 hrs
        };

        var heavyProfile = TeacherWorkloadHeatmapEngine.CalculateWorkloadProfile(teacherId, "استاد پرتلاش", heavyClasses);

        Assert.True(heavyProfile.TotalWeeklyHours > 30.0);
        Assert.True(heavyProfile.IsOverloaded);
        Assert.True(heavyProfile.FatigueRiskIndex >= 80.0);
        Assert.Contains(heavyProfile.DailyWorkloads, d => d.DayOfWeek == DayOfWeek.Saturday && d.HasExcessiveConsecutiveHours);
    }
}
