using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record StudentHealthScoreReport(
    Guid StudentPersonId,
    int OverallHealthScore, // ۰ تا ۱۰۰
    ChurnRiskLevel RiskLevel,
    double AttendancePercentage,
    bool HasOverduePayments,
    int CompletedAssignmentsCount,
    IReadOnlyList<string> RetentionRecommendations);

public static class StudentHealthAndRiskEngine
{
    public static StudentHealthScoreReport EvaluateStudentHealth(
        Guid studentPersonId,
        int totalPlannedSessions,
        int attendedSessions,
        int unexcusedAbsences,
        bool hasOverdueInvoices,
        int overdueInstallmentsCount,
        int submittedAssignmentsCount)
    {
        // 1. Attendance Component (Max 40 points)
        double attendanceRate = totalPlannedSessions > 0
            ? Math.Clamp((double)attendedSessions / totalPlannedSessions, 0.0, 1.0)
            : 1.0;

        int attendanceScore = (int)(attendanceRate * 40);
        // Penalty for repeated unexcused absences
        if (unexcusedAbsences >= 3)
        {
            attendanceScore = Math.Max(0, attendanceScore - 15);
        }

        // 2. Financial Component (Max 35 points)
        int financialScore = 35;
        if (hasOverdueInvoices)
        {
            financialScore -= 15;
        }
        if (overdueInstallmentsCount > 0)
        {
            financialScore = Math.Max(0, financialScore - (overdueInstallmentsCount * 10));
        }

        // 3. Engagement / Assignment Component (Max 25 points)
        int engagementScore = Math.Min(25, submittedAssignmentsCount * 8);

        int totalScore = Math.Clamp(attendanceScore + financialScore + engagementScore, 0, 100);

        // Risk Level calculation
        var riskLevel = totalScore switch
        {
            >= 75 => ChurnRiskLevel.Low,
            >= 50 => ChurnRiskLevel.Medium,
            >= 30 => ChurnRiskLevel.High,
            _ => ChurnRiskLevel.Critical
        };

        var recommendations = new List<string>();

        if (unexcusedAbsences >= 2)
        {
            recommendations.Add("ارسال پیامک پیگیری غیبت به ولی هنرجو و هماهنگی جلسه جبرانی");
        }

        if (hasOverdueInvoices || overdueInstallmentsCount > 0)
        {
            recommendations.Add("ارسال یادآوری سررسید اقساط شهریه با لینک پرداخت مستقیم");
        }

        if (submittedAssignmentsCount == 0)
        {
            recommendations.Add("ارائه بازخورد تشویقی توسط استاد برای بارگذاری اولین اثر در پورتفولیو");
        }

        if (riskLevel is ChurnRiskLevel.High or ChurnRiskLevel.Critical)
        {
            recommendations.Add("تعیین وقت مشاوره تلفنی توسط واحد پذیرش آکادمی");
        }

        return new StudentHealthScoreReport(
            StudentPersonId: studentPersonId,
            OverallHealthScore: totalScore,
            RiskLevel: riskLevel,
            AttendancePercentage: Math.Round(attendanceRate * 100, 1),
            HasOverduePayments: hasOverdueInvoices || overdueInstallmentsCount > 0,
            CompletedAssignmentsCount: submittedAssignmentsCount,
            RetentionRecommendations: recommendations.AsReadOnly()
        );
    }
}
