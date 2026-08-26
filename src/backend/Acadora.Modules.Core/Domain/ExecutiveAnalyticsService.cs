using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class ExecutiveAnalyticsService
{
    public ExecutiveKpiReport CalculateExecutiveKpis(
        Money totalRevenue,
        Money collectedRevenue,
        Money outstandingDebt,
        Money teacherPayouts,
        Money directExpenses,
        int activeStudentsCount,
        int newStudentsCount,
        int returningStudentsCount,
        int totalExpectedSessionAttendances,
        int totalActualPresentAttendances)
    {
        var totalCosts = teacherPayouts + directExpenses;
        var netProfitRials = totalRevenue.Rials - totalCosts.Rials;
        var netProfit = Money.FromRials(netProfitRials > 0 ? netProfitRials : 0);

        var marginPercent = totalRevenue.Rials > 0
            ? Math.Round(((double)netProfit.Rials / totalRevenue.Rials) * 100.0, 2)
            : 0.0;

        var retentionRate = activeStudentsCount > 0
            ? Math.Round(((double)returningStudentsCount / activeStudentsCount) * 100.0, 2)
            : 0.0;

        var arpuRials = activeStudentsCount > 0
            ? (long)Math.Round((double)totalRevenue.Rials / activeStudentsCount)
            : 0L;
        var arpu = Money.FromRials(arpuRials);

        var avgAttendanceRate = totalExpectedSessionAttendances > 0
            ? Math.Round(((double)totalActualPresentAttendances / totalExpectedSessionAttendances) * 100.0, 2)
            : 0.0;

        return new ExecutiveKpiReport(
            totalRevenue,
            collectedRevenue,
            outstandingDebt,
            teacherPayouts,
            directExpenses,
            netProfit,
            marginPercent,
            activeStudentsCount,
            newStudentsCount,
            retentionRate,
            arpu,
            avgAttendanceRate);
    }

    public RoomUtilizationSummary CalculateRoomUtilization(
        Guid roomId,
        string roomName,
        int capacity,
        double weeklyBookedHours,
        double weeklyAvailableHours,
        double averageClassEnrollment,
        int peakHoursBookedCount,
        int offPeakHoursBookedCount)
    {
        var occupancyRate = weeklyAvailableHours > 0
            ? Math.Round((weeklyBookedHours / weeklyAvailableHours) * 100.0, 2)
            : 0.0;

        var seatFillRate = capacity > 0
            ? Math.Round((averageClassEnrollment / capacity) * 100.0, 2)
            : 0.0;

        return new RoomUtilizationSummary(
            roomId,
            roomName.Trim(),
            capacity,
            occupancyRate,
            seatFillRate,
            weeklyBookedHours,
            weeklyAvailableHours,
            peakHoursBookedCount,
            offPeakHoursBookedCount);
    }

    public CourseProfitabilitySummary CalculateCourseProfitability(
        Guid courseId,
        string courseTitle,
        int totalStudentsCount,
        Money grossRevenue,
        Money teacherPayoutCost,
        Money directExpensesCost)
    {
        var totalCost = teacherPayoutCost + directExpensesCost;
        var netProfitRials = grossRevenue.Rials - totalCost.Rials;
        var netProfit = Money.FromRials(netProfitRials > 0 ? netProfitRials : 0);

        var marginPercent = grossRevenue.Rials > 0
            ? Math.Round(((double)netProfit.Rials / grossRevenue.Rials) * 100.0, 2)
            : 0.0;

        // Boston Matrix Categorization
        BostonMatrixCategory category;
        bool isHighDemand = totalStudentsCount >= 20;
        bool isHighMargin = marginPercent >= 40.0;

        if (isHighDemand && isHighMargin)
            category = BostonMatrixCategory.Star;
        else if (!isHighDemand && isHighMargin)
            category = BostonMatrixCategory.CashCow;
        else if (isHighDemand && !isHighMargin)
            category = BostonMatrixCategory.QuestionMark;
        else
            category = BostonMatrixCategory.Dog;

        return new CourseProfitabilitySummary(
            courseId,
            courseTitle.Trim(),
            totalStudentsCount,
            grossRevenue,
            teacherPayoutCost,
            directExpensesCost,
            netProfit,
            marginPercent,
            category);
    }
}
