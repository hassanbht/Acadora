using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class ChurnPredictionEngine
{
    public StudentChurnRiskAssessment AssessStudentRisk(
        Guid studentPersonId,
        string studentFullName,
        double attendanceRatePercent,
        int consecutiveAbsencesCount,
        int overdueInstallmentDays,
        int? npsScore = null,
        int missingHomeworksCount = 0)
    {
        // 1. Attendance Risk Points (Max 40)
        int attendancePoints = 0;
        if (consecutiveAbsencesCount >= 3)
            attendancePoints = 40;
        else if (consecutiveAbsencesCount == 2)
            attendancePoints = 30;
        else if (attendanceRatePercent < 50.0)
            attendancePoints = 35;
        else if (attendanceRatePercent < 70.0)
            attendancePoints = 20;
        else if (attendanceRatePercent < 85.0)
            attendancePoints = 10;

        // 2. Financial Risk Points (Max 30)
        int financialPoints = 0;
        if (overdueInstallmentDays >= 30)
            financialPoints = 30;
        else if (overdueInstallmentDays >= 15)
            financialPoints = 20;
        else if (overdueInstallmentDays >= 5)
            financialPoints = 10;

        // 3. Engagement & Feedback Risk Points (Max 30)
        int engagementPoints = 0;
        if (npsScore.HasValue)
        {
            if (npsScore.Value <= 4)
                engagementPoints += 20;
            else if (npsScore.Value <= 6)
                engagementPoints += 12;
        }

        if (missingHomeworksCount >= 3)
            engagementPoints += 15;
        else if (missingHomeworksCount >= 1)
            engagementPoints += 8;

        if (engagementPoints > 30)
            engagementPoints = 30;

        // Total Risk Score (0 - 100)
        int totalScore = attendancePoints + financialPoints + engagementPoints;
        if (totalScore > 100)
            totalScore = 100;

        // Determine Level & Action
        ChurnRiskLevel level;
        string action;

        if (totalScore >= 80)
        {
            level = ChurnRiskLevel.Critical;
            action = "تماس اضطراری مدیریت آموزشگاه و برگزاری جلسه مشاوره حضوری فوری جهت پیشگیری از انصراف";
        }
        else if (totalScore >= 60)
        {
            level = ChurnRiskLevel.High;
            action = "تماس تلفنی کارشناس آموزش جهت بررسی علل غیبت، حل مشکلات یادگیری و بازتنظیم اقساط";
        }
        else if (totalScore >= 30)
        {
            level = ChurnRiskLevel.Medium;
            action = "ارسال پیامک پیگیری آموزشی و یادآوری تکالیف و موعد اقساط";
        }
        else
        {
            level = ChurnRiskLevel.Low;
            action = "وضعیت آموزشی و مالی مطلوب، ادامه فرآیند عادی";
        }

        return new StudentChurnRiskAssessment(
            studentPersonId,
            studentFullName.Trim(),
            level,
            totalScore,
            attendancePoints,
            financialPoints,
            engagementPoints,
            action,
            DateTime.UtcNow);
    }
}
