using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase4ClassScheduleTests
{
    [Fact]
    public void ClassGroup_CreateAndLifecycle_EnforcesCapacityAndTransitions()
    {
        var tenantId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var levelId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();

        // 1. Valid Creation
        var classResult = ClassGroup.Create(
            tenantId,
            branchId,
            levelId,
            teacherId,
            title: "کارگاه طراحی دیجیتال - گروه الف",
            code: "CLS-DIG-01",
            minCapacity: 4,
            maxCapacity: 12,
            startDateUtc: new DateTime(2026, 9, 1, 0, 0, 0, DateTimeKind.Utc),
            classType: ClassType.Group,
            genderPolicy: GenderPolicy.CoEd,
            deliveryMode: DeliveryMode.InPerson,
            totalPlannedSessions: 12);

        Assert.True(classResult.IsSuccess);
        var cls = classResult.Value;

        Assert.Equal(ClassGroupStatus.Planned, cls.Status);
        Assert.Equal(4, cls.MinCapacity);
        Assert.Equal(12, cls.MaxCapacity);

        // 2. Lifecycle transitions: Planned -> Enrolling -> Ongoing -> Completed
        Assert.True(cls.TransitionStatus(ClassGroupStatus.Enrolling).IsSuccess);
        Assert.Equal(ClassGroupStatus.Enrolling, cls.Status);

        Assert.True(cls.TransitionStatus(ClassGroupStatus.Ongoing).IsSuccess);
        Assert.Equal(ClassGroupStatus.Ongoing, cls.Status);

        Assert.True(cls.TransitionStatus(ClassGroupStatus.Completed).IsSuccess);
        Assert.Equal(ClassGroupStatus.Completed, cls.Status);

        // 3. Invalid Transition: Completed -> Planned (Must Fail)
        var invalid = cls.TransitionStatus(ClassGroupStatus.Planned);
        Assert.True(invalid.IsFailure);
        Assert.Equal("class.invalid_status_transition", invalid.Error.Code);

        // 4. Invalid Capacity: Max < Min (Must Fail)
        var invalidCap = ClassGroup.Create(
            tenantId, branchId, levelId, teacherId,
            "کلاس نامعتبر", "INV-01", minCapacity: 10, maxCapacity: 5,
            startDateUtc: DateTime.UtcNow);
        Assert.True(invalidCap.IsFailure);
        Assert.Equal("class.invalid_max_capacity", invalidCap.Error.Code);
    }

    [Fact]
    public void ClassSchedulePattern_ValidatesTimesAndSessionGenerationWithHolidays()
    {
        var tenantId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var levelId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var roomId = Guid.NewGuid();

        var cls = ClassGroup.Create(
            tenantId, branchId, levelId, teacherId,
            "کارگاه انیمیشن", "CLS-ANI-01", 4, 10,
            startDateUtc: new DateTime(2026, 9, 5, 0, 0, 0, DateTimeKind.Utc), // Saturday (DayOfWeek = 6 in Persian week)
            roomId: roomId,
            totalPlannedSessions: 4).Value;

        // 1. Add Schedule Pattern (Saturdays 16:00 to 17:30)
        var pattern1 = cls.AddSchedulePattern(DayOfWeek.Saturday, new TimeSpan(16, 0, 0), new TimeSpan(17, 30, 0));
        Assert.True(pattern1.IsSuccess);

        // 2. Add Schedule Pattern (Tuesdays 16:00 to 17:30)
        var pattern2 = cls.AddSchedulePattern(DayOfWeek.Tuesday, new TimeSpan(16, 0, 0), new TimeSpan(17, 30, 0));
        Assert.True(pattern2.IsSuccess);

        // 3. Invalid pattern (EndTime <= StartTime -> Must Fail)
        var invalidPattern = cls.AddSchedulePattern(DayOfWeek.Monday, new TimeSpan(18, 0, 0), new TimeSpan(17, 0, 0));
        Assert.True(invalidPattern.IsFailure);
        Assert.Equal("pattern.invalid_time", invalidPattern.Error.Code);

        // 4. Generate 4 sessions with 1 Holiday on Tuesday 2026-09-08
        var holidayTuesday = new DateTime(2026, 9, 8, 0, 0, 0, DateTimeKind.Utc);
        var generateResult = cls.GenerateSessions(
            startDateUtc: new DateTime(2026, 9, 5, 0, 0, 0, DateTimeKind.Utc),
            totalSessions: 4,
            holidaysUtc: [holidayTuesday]);

        Assert.True(generateResult.IsSuccess);
        var sessions = generateResult.Value;

        Assert.Equal(4, sessions.Count);
        Assert.Equal(1, sessions[0].SessionNumber);
        Assert.Equal(new DateTime(2026, 9, 5, 16, 0, 0, DateTimeKind.Utc), sessions[0].ScheduledStartUtc); // Saturday Sep 5

        // Session 2 should skip Tuesday Sep 8 (holiday) and land on Saturday Sep 12!
        Assert.Equal(2, sessions[1].SessionNumber);
        Assert.Equal(new DateTime(2026, 9, 12, 16, 0, 0, DateTimeKind.Utc), sessions[1].ScheduledStartUtc); // Saturday Sep 12

        // Session 3 on Tuesday Sep 15
        Assert.Equal(3, sessions[2].SessionNumber);
        Assert.Equal(new DateTime(2026, 9, 15, 16, 0, 0, DateTimeKind.Utc), sessions[2].ScheduledStartUtc);

        // Session 4 on Saturday Sep 19
        Assert.Equal(4, sessions[3].SessionNumber);
        Assert.Equal(new DateTime(2026, 9, 19, 16, 0, 0, DateTimeKind.Utc), sessions[3].ScheduledStartUtc);

        Assert.NotNull(cls.EndDateUtc);
    }

    [Fact]
    public void ClassSession_Operations_StartCompleteCancelRescheduleAndSubstitute()
    {
        var tenantId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var substituteTeacherId = Guid.NewGuid();
        var roomId = Guid.NewGuid();

        var startUtc = new DateTime(2026, 9, 5, 16, 0, 0, DateTimeKind.Utc);
        var endUtc = new DateTime(2026, 9, 5, 17, 30, 0, DateTimeKind.Utc);

        var sessionResult = ClassSession.Create(tenantId, classGroupId, 1, startUtc, endUtc, teacherId, roomId);
        Assert.True(sessionResult.IsSuccess);
        var session = sessionResult.Value;

        // 1. Assign Substitute Teacher
        var subResult = session.AssignSubstituteTeacher(substituteTeacherId, "استاد اصلی به دلیل کسالت در مرخصی هستند");
        Assert.True(subResult.IsSuccess);
        Assert.Equal(substituteTeacherId, session.SubstituteTeacherPersonId);
        Assert.Equal("استاد اصلی به دلیل کسالت در مرخصی هستند", session.SubstituteTeacherNotes);

        // 2. Start Session
        var startResult = session.StartSession(startUtc.AddMinutes(5));
        Assert.True(startResult.IsSuccess);
        Assert.Equal(SessionStatus.InProgress, session.Status);

        // 3. Complete Session
        var completeResult = session.CompleteSession(endUtc.AddMinutes(5), "مقدمات سایه‌روشن و حجم‌سازی", "تمرین رسم ۵ مکعب با نور جانبی");
        Assert.True(completeResult.IsSuccess);
        Assert.Equal(SessionStatus.Held, session.Status);
        Assert.Equal("مقدمات سایه‌روشن و حجم‌سازی", session.Topic);
        Assert.Equal("تمرین رسم ۵ مکعب با نور جانبی", session.Homework);

        // 4. Cancel a Scheduled Session
        var session2 = ClassSession.Create(tenantId, classGroupId, 2, startUtc.AddDays(7), endUtc.AddDays(7), teacherId).Value;
        var cancelResult = session2.CancelSession("تعطیلی اضطراری به دلیل برودت هوا");
        Assert.True(cancelResult.IsSuccess);
        Assert.Equal(SessionStatus.Cancelled, session2.Status);
        Assert.Equal("تعطیلی اضطراری به دلیل برودت هوا", session2.CancellationReason);

        // 5. Reschedule a Scheduled Session
        var session3 = ClassSession.Create(tenantId, classGroupId, 3, startUtc.AddDays(14), endUtc.AddDays(14), teacherId).Value;
        var newStart = startUtc.AddDays(15);
        var newEnd = endUtc.AddDays(15);

        var rescheduleResult = session3.RescheduleSession(newStart, newEnd, "درخواست هنرجویان جهت جلسه جبرانی در روز یکشنبه");
        Assert.True(rescheduleResult.IsSuccess);
        Assert.Equal(SessionStatus.Rescheduled, session3.Status);
        Assert.NotNull(session3.RescheduledToSessionId);
        Assert.Equal(session3.RescheduledToSessionId, rescheduleResult.Value.Id);
        Assert.Equal(newStart, rescheduleResult.Value.ScheduledStartUtc);
    }

    [Fact]
    public void ScheduleConflictDetector_IdentifiesTeacherAndRoomOverlaps()
    {
        var detector = new ScheduleConflictDetector();
        var tenantId = Guid.NewGuid();
        var classId1 = Guid.NewGuid();
        var classId2 = Guid.NewGuid();
        var teacherA = Guid.NewGuid();
        var teacherB = Guid.NewGuid();
        var room101 = Guid.NewGuid();
        var room102 = Guid.NewGuid();

        // Existing session: Sep 5, 16:00 to 18:00 in Room 101 with Teacher A
        var existingSession = ClassSession.Create(
            tenantId,
            classId1,
            sessionNumber: 1,
            startUtc: new DateTime(2026, 9, 5, 16, 0, 0, DateTimeKind.Utc),
            endUtc: new DateTime(2026, 9, 5, 18, 0, 0, DateTimeKind.Utc),
            teacherPersonId: teacherA,
            roomId: room101).Value;

        var existingSessions = new List<ClassSession> { existingSession };

        // Scenario 1: Overlapping time slot (17:00 to 19:00) with Teacher A -> Teacher Conflict
        var teacherConflict = detector.CheckTeacherConflict(
            teacherA,
            startUtc: new DateTime(2026, 9, 5, 17, 0, 0, DateTimeKind.Utc),
            endUtc: new DateTime(2026, 9, 5, 19, 0, 0, DateTimeKind.Utc),
            existingSessions);

        Assert.True(teacherConflict.HasConflict);
        Assert.Equal("TeacherConflict", teacherConflict.ConflictType);

        // Scenario 2: Overlapping time slot (17:00 to 19:00) with Teacher B (Different Teacher) -> No Teacher Conflict
        var noTeacherConflict = detector.CheckTeacherConflict(
            teacherB,
            startUtc: new DateTime(2026, 9, 5, 17, 0, 0, DateTimeKind.Utc),
            endUtc: new DateTime(2026, 9, 5, 19, 0, 0, DateTimeKind.Utc),
            existingSessions);

        Assert.False(noTeacherConflict.HasConflict);

        // Scenario 3: Overlapping time slot (17:00 to 19:00) in Room 101 -> Room Conflict
        var roomConflict = detector.CheckRoomConflict(
            room101,
            startUtc: new DateTime(2026, 9, 5, 17, 0, 0, DateTimeKind.Utc),
            endUtc: new DateTime(2026, 9, 5, 19, 0, 0, DateTimeKind.Utc),
            existingSessions);

        Assert.True(roomConflict.HasConflict);
        Assert.Equal("RoomConflict", roomConflict.ConflictType);

        // Scenario 4: Overlapping time slot in Room 102 (Different Room) -> No Room Conflict
        var noRoomConflict = detector.CheckRoomConflict(
            room102,
            startUtc: new DateTime(2026, 9, 5, 17, 0, 0, DateTimeKind.Utc),
            endUtc: new DateTime(2026, 9, 5, 19, 0, 0, DateTimeKind.Utc),
            existingSessions);

        Assert.False(noRoomConflict.HasConflict);
    }
}
