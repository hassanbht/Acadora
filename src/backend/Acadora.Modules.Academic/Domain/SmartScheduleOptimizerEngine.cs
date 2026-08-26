using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record RoomTimeSlot(
    Guid RoomId,
    string RoomName,
    int RoomCapacity,
    DayOfWeek DayOfWeek,
    TimeSpan StartTime,
    TimeSpan EndTime);

public sealed record ScheduledClassSlot(
    Guid ClassGroupId,
    string ClassTitle,
    Guid RoomId,
    Guid TeacherPersonId,
    DayOfWeek DayOfWeek,
    TimeSpan StartTime,
    TimeSpan EndTime,
    int EnrolledStudentsCount);

public sealed record ScheduleRecommendation(
    RoomTimeSlot RecommendedSlot,
    double EfficiencyScore, // ۰ تا ۱۰۰
    string EfficiencyRationale);

public static class SmartScheduleOptimizerEngine
{
    public static List<ScheduleRecommendation> FindOptimalSlots(
        int targetStudentCapacity,
        TimeSpan sessionDuration,
        IEnumerable<RoomTimeSlot> availableRooms,
        IEnumerable<ScheduledClassSlot> existingClasses,
        Guid preferredTeacherId)
    {
        var existingList = existingClasses.ToList();
        var recommendations = new List<ScheduleRecommendation>();

        foreach (var room in availableRooms)
        {
            // Capacity fit check: Room must fit students, but not be unnecessarily massive
            if (room.RoomCapacity < targetStudentCapacity)
            {
                continue; // Cannot fit
            }

            // Check overlap with existing classes in this room
            bool roomConflict = existingList.Any(c =>
                c.RoomId == room.RoomId &&
                c.DayOfWeek == room.DayOfWeek &&
                c.StartTime < room.EndTime &&
                room.StartTime < c.EndTime
            );

            if (roomConflict)
            {
                continue;
            }

            // Check teacher conflict across any room
            bool teacherConflict = existingList.Any(c =>
                c.TeacherPersonId == preferredTeacherId &&
                c.DayOfWeek == room.DayOfWeek &&
                c.StartTime < room.EndTime &&
                room.StartTime < c.EndTime
            );

            if (teacherConflict)
            {
                continue;
            }

            // Calculate Efficiency Score
            // 1. Capacity ratio: ideal is 80-90% utilization
            double capacityRatio = (double)targetStudentCapacity / room.RoomCapacity;
            double capacityScore = Math.Min(50.0, capacityRatio * 50.0);

            // 2. Schedule prime hours bonus (e.g. 14:00 to 19:00 for art/computer classes)
            double primeHoursScore = (room.StartTime >= TimeSpan.FromHours(14) && room.EndTime <= TimeSpan.FromHours(20))
                ? 30.0
                : 15.0;

            // 3. Consecutive class bonus (back-to-back reduces room setup cost)
            bool isConsecutive = existingList.Any(c =>
                c.RoomId == room.RoomId &&
                c.DayOfWeek == room.DayOfWeek &&
                (c.EndTime == room.StartTime || c.StartTime == room.EndTime)
            );
            double consecutiveBonus = isConsecutive ? 20.0 : 5.0;

            double totalScore = Math.Clamp(capacityScore + primeHoursScore + consecutiveBonus, 0.0, 100.0);

            var rationale = $"تطابق ظرفیت {Math.Round(capacityRatio * 100)}٪ در فضای {room.RoomName}" +
                (isConsecutive ? " همراه با پیوستگی با کلاس قبلی" : "");

            recommendations.Add(new ScheduleRecommendation(
                RecommendedSlot: room,
                EfficiencyScore: Math.Round(totalScore, 1),
                EfficiencyRationale: rationale
            ));
        }

        return recommendations.OrderByDescending(r => r.EfficiencyScore).ToList();
    }
}
