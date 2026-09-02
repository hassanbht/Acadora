using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class TeacherContractsAttendanceAndHolidaysTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void TeacherPayoutCalculator_Enforces_Rule12_Skips_Unconfirmed_Sessions()
    {
        // Rule 12: Teacher payroll is gated by teacher_session_confirmation.
        // PayoutCalculator must skip any session that has no confirmation row.
        var teacherId = Guid.NewGuid();
        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.PerSession,
            perSessionRate: Money.FromTomans(350_000)).Value;

        var period = TeacherPayrollPeriod.Create(
            _tenantId,
            1405,
            6,
            "دوره شهریور ۱۴۰۵",
            DateTime.UtcNow.AddDays(-30),
            DateTime.UtcNow).Value;

        var session1 = new DomainSessionInfo(
            Guid.NewGuid(),
            Guid.NewGuid(),
            "مبانی نقاشی دیجیتال",
            DateTime.UtcNow.AddDays(-10),
            90,
            8,
            Money.FromTomans(3_000_000));

        var session2 = new DomainSessionInfo(
            Guid.NewGuid(),
            Guid.NewGuid(),
            "مبانی نقاشی دیجیتال",
            DateTime.UtcNow.AddDays(-5),
            90,
            10,
            Money.FromTomans(3_000_000));

        // Only session 1 is confirmed by the teacher!
        var confirmedSessions = new HashSet<Guid> { session1.SessionId };

        var calculator = new TeacherPayoutCalculator();
        var result = calculator.Calculate(contract, period, new[] { session1, session2 }, confirmedSessions);

        Assert.True(result.IsSuccess);
        Assert.Equal(2, result.Value.TotalSessionsCount);
        Assert.Equal(1, result.Value.ConfirmedSessionsCount);
        Assert.Equal(1, result.Value.UnconfirmedSessionsCount); // Skipped per Rule 12
        Assert.Equal(Money.FromTomans(350_000), result.Value.GrossAmount);
        Assert.Single(result.Value.LineItems);
        Assert.Equal(session1.SessionId, result.Value.LineItems[0].SessionId);
    }

    [Fact]
    public void TeacherPayoutCalculator_Calculates_PerStudent_And_Hybrid_Correctly()
    {
        var teacherId = Guid.NewGuid();
        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.Hybrid,
            perSessionRate: Money.FromTomans(200_000),
            perStudentRate: Money.FromTomans(30_000)).Value;

        var period = TeacherPayrollPeriod.Create(
            _tenantId,
            1405,
            6,
            "دوره شهریور ۱۴۰۵",
            DateTime.UtcNow.AddDays(-30),
            DateTime.UtcNow).Value;

        var session = new DomainSessionInfo(
            Guid.NewGuid(),
            Guid.NewGuid(),
            "انیمیشن دو بعدی",
            DateTime.UtcNow.AddDays(-2),
            90,
            12, // 12 students present
            Money.FromTomans(3_600_000));

        var confirmed = new HashSet<Guid> { session.SessionId };

        var calculator = new TeacherPayoutCalculator();
        var result = calculator.Calculate(contract, period, new[] { session }, confirmed);

        Assert.True(result.IsSuccess);
        // Hybrid = 200,000 + (12 * 30,000) = 200,000 + 360,000 = 560,000 Tomans
        Assert.Equal(Money.FromTomans(560_000), result.Value.GrossAmount);
    }

    [Fact]
    public void SafetyAlert_Lifecycle_Enforces_NonEmpty_ResolutionNotes()
    {
        var studentId = Guid.NewGuid();
        var staffId = Guid.NewGuid();

        var alert = SafetyAlert.Create(
            _tenantId,
            studentId,
            SafetyAlertType.AbsentWithoutNotice,
            SafetyAlertSeverity.High,
            "غیبت بدون اطلاع",
            "کلاس آغاز شده اما حضور ثبت نشده است").Value;

        Assert.Equal(SafetyAlertStatus.Active, alert.Status);

        // Acknowledge
        var ackRes = alert.Acknowledge(staffId, DateTime.UtcNow);
        Assert.True(ackRes.IsSuccess);
        Assert.Equal(SafetyAlertStatus.Acknowledged, alert.Status);

        // Invariant: Empty notes not allowed when resolving
        var invalidResolve = alert.Resolve(staffId, "", DateTime.UtcNow);
        Assert.True(invalidResolve.IsFailure);
        Assert.Equal("safety_alert.notes_required", invalidResolve.Error.Code);

        // Valid resolve
        var validResolve = alert.Resolve(staffId, "با مادر هنرجو تماس گرفته شد؛ به علت بیماری در منزل است.", DateTime.UtcNow);
        Assert.True(validResolve.IsSuccess);
        Assert.Equal(SafetyAlertStatus.Resolved, alert.Status);
        Assert.Equal("با مادر هنرجو تماس گرفته شد؛ به علت بیماری در منزل است.", alert.ResolutionNotes);
    }

    [Fact]
    public void Holiday_Validation_Rejects_Empty_Title()
    {
        var result = Holiday.Create(_tenantId, new DateOnly(1405, 1, 1), "");
        Assert.True(result.IsFailure);
        Assert.Equal("holiday.title_empty", result.Error.Code);

        var validHoliday = Holiday.Create(_tenantId, new DateOnly(1405, 1, 1), "جشن نوروز باستانی");
        Assert.True(validHoliday.IsSuccess);
        Assert.Equal("جشن نوروز باستانی", validHoliday.Value.Title);
        Assert.True(validHoliday.Value.IsOfficial);
    }
}
