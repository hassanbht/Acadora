using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase12AnalyticsAndBI_Tests
{
    [Fact]
    public void ExecutiveAnalytics_CalculatesExecutiveKpisAccurately()
    {
        // Arrange
        var service = new ExecutiveAnalyticsService();

        var totalRevenue = Money.FromTomans(100_000_000);
        var collected = Money.FromTomans(85_000_000);
        var debt = Money.FromTomans(15_000_000);
        var teacherPayouts = Money.FromTomans(30_000_000);
        var directExpenses = Money.FromTomans(10_000_000);

        // Act
        var kpis = service.CalculateExecutiveKpis(
            totalRevenue,
            collected,
            debt,
            teacherPayouts,
            directExpenses,
            activeStudentsCount: 100,
            newStudentsCount: 20,
            returningStudentsCount: 80,
            totalExpectedSessionAttendances: 1000,
            totalActualPresentAttendances: 920);

        // Assert
        // Net profit = 100M - (30M + 10M) = 60M Tomans
        Assert.Equal(60_000_000, kpis.NetProfit.ToTomans());
        Assert.Equal(60.0, kpis.GrossProfitMarginPercent);
        Assert.Equal(80.0, kpis.RetentionRatePercent);
        Assert.Equal(1_000_000, kpis.Arpu.ToTomans()); // 100M / 100 students = 1M
        Assert.Equal(92.0, kpis.AverageAttendanceRatePercent);
    }

    [Fact]
    public void ChurnPredictionEngine_CalculatesCriticalRiskForAbsentAndOverdueStudent()
    {
        // Arrange
        var engine = new ChurnPredictionEngine();
        var studentId = Guid.NewGuid();

        // Act
        var assessment = engine.AssessStudentRisk(
            studentPersonId: studentId,
            studentFullName: "رضا کریمی",
            attendanceRatePercent: 40.0,
            consecutiveAbsencesCount: 3, // 40 pts
            overdueInstallmentDays: 35,  // 30 pts
            npsScore: 3,                 // 20 pts
            missingHomeworksCount: 3);   // 15 pts -> engagement capped at 30 pts

        // Assert
        // Total points = 40 + 30 + 30 = 100 pts
        Assert.Equal(ChurnRiskLevel.Critical, assessment.RiskLevel);
        Assert.Equal(100, assessment.RiskScore);
        Assert.Equal(40, assessment.AttendanceRiskPoints);
        Assert.Equal(30, assessment.FinancialRiskPoints);
        Assert.Equal(30, assessment.EngagementRiskPoints);
        Assert.Contains("تماس اضطراری", assessment.RecommendedAction);
    }

    [Fact]
    public void ChurnPredictionEngine_CalculatesLowRiskForRegularStudent()
    {
        // Arrange
        var engine = new ChurnPredictionEngine();
        var studentId = Guid.NewGuid();

        // Act
        var assessment = engine.AssessStudentRisk(
            studentPersonId: studentId,
            studentFullName: "نازنین جعفری",
            attendanceRatePercent: 95.0,
            consecutiveAbsencesCount: 0,
            overdueInstallmentDays: 0,
            npsScore: 10,
            missingHomeworksCount: 0);

        // Assert
        Assert.Equal(ChurnRiskLevel.Low, assessment.RiskLevel);
        Assert.Equal(0, assessment.RiskScore);
        Assert.Contains("وضعیت آموزشی و مالی مطلوب", assessment.RecommendedAction);
    }

    [Fact]
    public void ExecutiveAnalytics_CalculatesRoomOccupancyAndSeatFillRate()
    {
        // Arrange
        var service = new ExecutiveAnalyticsService();
        var roomId = Guid.NewGuid();

        // Act
        var utilization = service.CalculateRoomUtilization(
            roomId: roomId,
            roomName: "کارگاه سفالگری و حجم",
            capacity: 20,
            weeklyBookedHours: 40.0,
            weeklyAvailableHours: 50.0,
            averageClassEnrollment: 16.0,
            peakHoursBookedCount: 25,
            offPeakHoursBookedCount: 15);

        // Assert
        // Occupancy = 40 / 50 = 80%
        Assert.Equal(80.0, utilization.OccupancyRatePercent);
        // Seat fill rate = 16 / 20 = 80%
        Assert.Equal(80.0, utilization.AverageSeatFillRatePercent);
        Assert.Equal(25, utilization.PeakHoursBookedCount);
    }

    [Fact]
    public void ExecutiveAnalytics_CalculatesCourseNetProfitAndBostonMatrix()
    {
        // Arrange
        var service = new ExecutiveAnalyticsService();

        // Case 1: Star Course (High students >= 20, High margin >= 40%)
        var starCourse = service.CalculateCourseProfitability(
            courseId: Guid.NewGuid(),
            courseTitle: "نقاشی دیجیتال پیشرفته",
            totalStudentsCount: 25,
            grossRevenue: Money.FromTomans(50_000_000),
            teacherPayoutCost: Money.FromTomans(15_000_000),
            directExpensesCost: Money.FromTomans(5_000_000));

        Assert.Equal(30_000_000, starCourse.NetProfit.ToTomans());
        Assert.Equal(60.0, starCourse.ProfitMarginPercent);
        Assert.Equal(BostonMatrixCategory.Star, starCourse.Category);

        // Case 2: Cash Cow Course (Low students < 20, High margin >= 40%)
        var cashCowCourse = service.CalculateCourseProfitability(
            courseId: Guid.NewGuid(),
            courseTitle: "انیمیشن عروسکی استاپ‌موشن",
            totalStudentsCount: 10,
            grossRevenue: Money.FromTomans(20_000_000),
            teacherPayoutCost: Money.FromTomans(6_000_000),
            directExpensesCost: Money.FromTomans(2_000_000));

        Assert.Equal(12_000_000, cashCowCourse.NetProfit.ToTomans());
        Assert.Equal(60.0, cashCowCourse.ProfitMarginPercent);
        Assert.Equal(BostonMatrixCategory.CashCow, cashCowCourse.Category);

        // Case 3: Question Mark Course (High students >= 20, Low margin < 40%)
        var questionMarkCourse = service.CalculateCourseProfitability(
            courseId: Guid.NewGuid(),
            courseTitle: "کارگاه عکاسی پرتره",
            totalStudentsCount: 25,
            grossRevenue: Money.FromTomans(25_000_000),
            teacherPayoutCost: Money.FromTomans(18_000_000),
            directExpensesCost: Money.FromTomans(5_000_000));

        Assert.Equal(2_000_000, questionMarkCourse.NetProfit.ToTomans());
        Assert.Equal(8.0, questionMarkCourse.ProfitMarginPercent);
        Assert.Equal(BostonMatrixCategory.QuestionMark, questionMarkCourse.Category);
    }
}
