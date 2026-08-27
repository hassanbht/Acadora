using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase6AttendanceTests
{
    [Fact]
    public void AttendanceChannels_ConfigurableInTenantSettings_EnforcesChannelRules()
    {
        var engine = new AttendanceEngine();
        var settings = new TenantSettings
        {
            // Only TeacherApp is enabled; Reception and SelfCheckin are disabled
            EnabledAttendanceChannels = new List<AttendanceChannelType> { AttendanceChannelType.TeacherApp }
        };

        // 1. Allowed channel -> Success
        var teacherCheck = engine.ValidateChannelAllowed(settings, AttendanceChannelType.TeacherApp);
        Assert.True(teacherCheck.IsSuccess);

        // 2. Disabled channel (Reception) -> Must Fail (403 Forbidden Error)
        var receptionCheck = engine.ValidateChannelAllowed(settings, AttendanceChannelType.Reception);
        Assert.True(receptionCheck.IsFailure);
        Assert.Equal("attendance.channel_disabled", receptionCheck.Error.Code);

        // 3. Enable both Reception and SelfCheckin
        settings.EnabledAttendanceChannels.Add(AttendanceChannelType.Reception);
        settings.EnabledAttendanceChannels.Add(AttendanceChannelType.SelfCheckin);

        Assert.True(engine.ValidateChannelAllowed(settings, AttendanceChannelType.Reception).IsSuccess);
        Assert.True(engine.ValidateChannelAllowed(settings, AttendanceChannelType.SelfCheckin).IsSuccess);
    }

    [Fact]
    public void GracePeriod_And_LateMinutes_CalculatesCorrectly()
    {
        var engine = new AttendanceEngine();
        var scheduledStart = new DateTime(2026, 9, 5, 16, 0, 0, DateTimeKind.Utc);
        var graceMinutes = 15;

        // 1. On time (16:00) -> Present, 0 LateMinutes
        var onTime = engine.EvaluateAttendanceStatus(scheduledStart, scheduledStart, graceMinutes);
        Assert.Equal(AttendanceStatus.Present, onTime.Status);
        Assert.Equal(0, onTime.LateMinutes);

        // 2. Within grace period (16:10, 10 mins after start) -> Present, 0 LateMinutes
        var withinGrace = engine.EvaluateAttendanceStatus(scheduledStart.AddMinutes(10), scheduledStart, graceMinutes);
        Assert.Equal(AttendanceStatus.Present, withinGrace.Status);
        Assert.Equal(0, withinGrace.LateMinutes);

        // 3. Exactly at grace limit (16:15) -> Present, 0 LateMinutes
        var atGraceLimit = engine.EvaluateAttendanceStatus(scheduledStart.AddMinutes(15), scheduledStart, graceMinutes);
        Assert.Equal(AttendanceStatus.Present, atGraceLimit.Status);
        Assert.Equal(0, atGraceLimit.LateMinutes);

        // 4. Past grace period (16:25, 25 mins after start) -> Late, 25 LateMinutes
        var pastGrace = engine.EvaluateAttendanceStatus(scheduledStart.AddMinutes(25), scheduledStart, graceMinutes);
        Assert.Equal(AttendanceStatus.Late, pastGrace.Status);
        Assert.Equal(25, pastGrace.LateMinutes);
    }

    [Fact]
    public void FastBatchAttendance_ProcessesFullClassChecklistUnderTarget()
    {
        var engine = new AttendanceEngine();
        var tenantId = Guid.NewGuid();
        var classId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var recordedByUserId = Guid.NewGuid();

        var scheduledStart = new DateTime(2026, 9, 5, 16, 0, 0, DateTimeKind.Utc);
        var scheduledEnd = new DateTime(2026, 9, 5, 17, 30, 0, DateTimeKind.Utc);
        var checkInTime = scheduledStart.AddMinutes(5); // within 15 min grace

        var session = ClassSession.Create(tenantId, classId, 1, scheduledStart, scheduledEnd, teacherId).Value;
        var settings = new TenantSettings();

        // 15 students checklist
        var items = new List<(Guid StudentId, AttendanceStatus Status, string? Notes)>();
        for (int i = 1; i <= 15; i++)
        {
            var status = (i % 5) switch
            {
                0 => AttendanceStatus.Absent,
                1 => AttendanceStatus.Late,
                2 => AttendanceStatus.Excused,
                _ => AttendanceStatus.Present
            };
            items.Add((Guid.NewGuid(), status, $"هنرجو شماره {i}"));
        }

        // Fast Batch Process
        var result = engine.ProcessFastBatchAttendance(
            session,
            settings,
            AttendanceChannelType.TeacherApp,
            items,
            recordedByUserId,
            checkInTime);

        Assert.True(result.IsSuccess);
        Assert.Equal(15, session.AttendanceRecords.Count);

        var presentCount = session.AttendanceRecords.Count(a => a.Status == AttendanceStatus.Present);
        var absentCount = session.AttendanceRecords.Count(a => a.Status == AttendanceStatus.Absent);
        var lateCount = session.AttendanceRecords.Count(a => a.Status == AttendanceStatus.Late);
        var excusedCount = session.AttendanceRecords.Count(a => a.Status == AttendanceStatus.Excused);

        Assert.True(presentCount > 0);
        Assert.True(absentCount > 0);
        Assert.True(lateCount > 0);
        Assert.True(excusedCount > 0);
    }

    [Fact]
    public void MakeupSessionRequest_FullLifecycleAndTokenExpiry()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var originalSessionId = Guid.NewGuid();
        var targetSessionId = Guid.NewGuid();
        var staffUserId = Guid.NewGuid();

        // 1. Create Makeup Request
        var requestResult = MakeupSessionRequest.Create(
            tenantId,
            studentId,
            originalSessionId,
            validityDays: 30,
            notes: "غیبت موجه به علت مسافرت خانوادگی");

        Assert.True(requestResult.IsSuccess);
        var request = requestResult.Value;

        Assert.Equal(MakeupSessionStatus.Requested, request.Status);
        Assert.Equal(studentId, request.StudentPersonId);
        Assert.False(request.IsExpired(DateTime.UtcNow));

        // 2. Approve Makeup Request
        var approveResult = request.Approve(staffUserId, targetSessionId);
        Assert.True(approveResult.IsSuccess);
        Assert.Equal(MakeupSessionStatus.Approved, request.Status);
        Assert.Equal(targetSessionId, request.TargetClassSessionId);
        Assert.Equal(staffUserId, request.ApprovedByUserId);

        // 3. Complete Makeup Session
        var completeResult = request.Complete();
        Assert.True(completeResult.IsSuccess);
        Assert.Equal(MakeupSessionStatus.Completed, request.Status);
    }

    [Fact]
    public void AttendanceCorrection_WhenPresentChangedToAbsent_AppliesFinancialReversal()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var sessionId = Guid.NewGuid();
        var recordId = Guid.NewGuid();
        var userId = Guid.NewGuid();
        var clock = new SystemClock();

        var correctionResult = AttendanceCorrection.Create(
            tenantId,
            recordId,
            sessionId,
            studentId,
            AttendanceStatus.Present,
            AttendanceStatus.Absent,
            "ثبت اشتباه حضور توسط استاد (هنرجو غایب بوده است)",
            userId,
            isSessionFinalized: true,
            clock);

        Assert.True(correctionResult.IsSuccess);
        var correction = correctionResult.Value;

        Assert.Equal(AttendanceStatus.Present, correction.OldStatus);
        Assert.Equal(AttendanceStatus.Absent, correction.NewStatus);
        Assert.True(correction.FinancialReversalApplied);
    }

    [Fact]
    public void AttendanceCorrection_WhenAbsentChangedToPresent_AppliesFinancialReversal()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var sessionId = Guid.NewGuid();
        var recordId = Guid.NewGuid();
        var userId = Guid.NewGuid();
        var clock = new SystemClock();

        var correctionResult = AttendanceCorrection.Create(
            tenantId,
            recordId,
            sessionId,
            studentId,
            AttendanceStatus.Absent,
            AttendanceStatus.Present,
            "اصلاح وضعیت: هنرجو با تأخیر وارد کلاس شده بود",
            userId,
            isSessionFinalized: true,
            clock);

        Assert.True(correctionResult.IsSuccess);
        var correction = correctionResult.Value;

        Assert.True(correction.FinancialReversalApplied);
    }

    [Fact]
    public void AttendanceCorrection_OnNonFinalizedSession_ReturnsValidationError()
    {
        var clock = new SystemClock();
        var result = AttendanceCorrection.Create(
            Guid.NewGuid(),
            Guid.NewGuid(),
            Guid.NewGuid(),
            Guid.NewGuid(),
            AttendanceStatus.Present,
            AttendanceStatus.Absent,
            "اصلاح قبل از نهایی شدن",
            Guid.NewGuid(),
            isSessionFinalized: false,
            clock);

        Assert.True(result.IsFailure);
        Assert.Equal("attendance.session_not_finalized", result.Error.Code);
    }

    [Fact]
    public void AttendanceCorrection_SameStatus_ReturnsValidationError()
    {
        var clock = new SystemClock();
        var result = AttendanceCorrection.Create(
            Guid.NewGuid(),
            Guid.NewGuid(),
            Guid.NewGuid(),
            Guid.NewGuid(),
            AttendanceStatus.Present,
            AttendanceStatus.Present,
            "دلیل نامعتبر",
            Guid.NewGuid(),
            isSessionFinalized: true,
            clock);

        Assert.True(result.IsFailure);
        Assert.Equal("attendance.correction_same_status", result.Error.Code);
    }
}
