namespace Acadora.Modules.Core.Domain;

public sealed record StudentRiskEvaluation(
    Guid StudentId,
    int RiskScorePercentage,
    ChurnRiskLevel RiskLevel,
    int ConsecutiveAbsences,
    bool HasOverdueDebt,
    string RecommendedAction);

public sealed class StudentChurnRiskPredictor
{
    public StudentRiskEvaluation EvaluateRisk(
        Guid studentId,
        int consecutiveAbsences,
        bool hasOverdueDebt,
        int unsubmittedHomeworks)
    {
        var score = 0;

        // Factor 1: Consecutive Absences (up to 50 pts)
        score += Math.Min(consecutiveAbsences * 25, 50);

        // Factor 2: Overdue Debt (30 pts)
        if (hasOverdueDebt)
        {
            score += 30;
        }

        // Factor 3: Homework completion (up to 20 pts)
        score += Math.Min(unsubmittedHomeworks * 10, 20);

        score = Math.Clamp(score, 0, 100);

        ChurnRiskLevel level;
        string action;

        if (score >= 70)
        {
            level = ChurnRiskLevel.Critical;
            action = "تماس تلفنی فوری توسط مدیر آموزشگاه و هماهنگی جلسه مشاوره تحصیلی با ولی هنرجو";
        }
        else if (score >= 45)
        {
            level = ChurnRiskLevel.High;
            action = "ارسال پیامک پیگیری احوال‌پرسی و بررسی علت غیبت‌ها توسط منشی آموزشگاه";
        }
        else if (score >= 25)
        {
            level = ChurnRiskLevel.Medium;
            action = "ارسال نوتیفیکیشن یادآوری تمارین و اطلاع‌رسانی تاریخ جلسه بعدی";
        }
        else
        {
            level = ChurnRiskLevel.Low;
            action = "وضعیت آموزشی و مالی هنرجو مطلوب است؛ نیاز به اقدام خاصی نیست";
        }

        return new StudentRiskEvaluation(studentId, score, level, consecutiveAbsences, hasOverdueDebt, action);
    }
}
