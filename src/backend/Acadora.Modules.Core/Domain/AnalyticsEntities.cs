using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum ChurnRiskLevel
{
    Low = 1,      // 0 - 29 pts
    Medium = 2,   // 30 - 59 pts
    High = 3,     // 60 - 79 pts
    Critical = 4  // 80 - 100 pts
}

public enum BostonMatrixCategory
{
    Star = 1,         // High demand + High profit
    CashCow = 2,      // Steady demand + High profit
    QuestionMark = 3, // High demand + Low profit
    Dog = 4           // Low demand + Low profit
}

public sealed record ExecutiveKpiReport(
    Money TotalRevenue,
    Money CollectedRevenue,
    Money OutstandingDebt,
    Money TeacherPayouts,
    Money DirectExpenses,
    Money NetProfit,
    double GrossProfitMarginPercent,
    int ActiveStudentsCount,
    int NewStudentsCount,
    double RetentionRatePercent,
    Money Arpu, // Average Revenue Per User
    double AverageAttendanceRatePercent);

public sealed record StudentChurnRiskAssessment(
    Guid StudentPersonId,
    string StudentFullName,
    ChurnRiskLevel RiskLevel,
    int RiskScore,
    int AttendanceRiskPoints,
    int FinancialRiskPoints,
    int EngagementRiskPoints,
    string RecommendedAction,
    DateTime AssessedAtUtc);

public sealed record RoomUtilizationSummary(
    Guid RoomId,
    string RoomName,
    int Capacity,
    double OccupancyRatePercent,
    double AverageSeatFillRatePercent,
    double WeeklyBookedHours,
    double WeeklyAvailableHours,
    int PeakHoursBookedCount,
    int OffPeakHoursBookedCount);

public sealed record CourseProfitabilitySummary(
    Guid CourseId,
    string CourseTitle,
    int TotalStudentsCount,
    Money GrossRevenue,
    Money TeacherPayoutCost,
    Money DirectExpensesCost,
    Money NetProfit,
    double ProfitMarginPercent,
    BostonMatrixCategory Category);

public sealed record BranchProfitabilitySummary(
    Guid BranchId,
    string BranchName,
    int ActiveStudentsCount,
    Money TotalRevenue,
    Money TotalExpenses,
    Money NetProfit,
    double ProfitMarginPercent);

public sealed record TeacherPerformanceSummary(
    Guid TeacherPersonId,
    string TeacherFullName,
    int HeldSessionsCount,
    int StudentsCount,
    Money RevenueGenerated,
    Money PayrollAmount,
    double? AverageFeedbackRating,
    int FeedbackResponsesCount);
