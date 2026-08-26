using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record PlacementQuestionAnswerItem(
    int QuestionId,
    int SelectedOption,
    int CorrectOption,
    int Points);

public sealed record StudentGrowthPlacementScoreResult(
    int TotalScore,
    int MaxScore,
    string RecommendedLevelCode,
    string RecommendedLevelTitleFa,
    string EvaluationSummary);

public sealed record StudentProgressCardModel(
    Guid StudentId,
    string StudentFullName,
    string CourseTitle,
    int AttendancePercentage,
    int CreativityScore,       // 0 - 100
    int TechniqueScore,        // 0 - 100
    int ProblemSolvingScore,   // 0 - 100
    int DisciplineScore,       // 0 - 100
    int OverallGrowthPercentage,
    string TeacherFeedbackNarrative,
    string CertificateVerificationCode);

public sealed class PlacementAssessmentAndGrowthEngine
{
    public StudentGrowthPlacementScoreResult EvaluatePlacementTest(List<PlacementQuestionAnswerItem> answers)
    {
        int totalScore = 0;
        int maxScore = answers.Sum(a => a.Points);

        foreach (var ans in answers)
        {
            if (ans.SelectedOption == ans.CorrectOption)
            {
                totalScore += ans.Points;
            }
        }

        double scoreRatio = maxScore > 0 ? (double)totalScore / maxScore : 0.0;

        string levelCode;
        string levelTitle;
        string summary;

        if (scoreRatio >= 0.85)
        {
            levelCode = "ADVANCED-3";
            levelTitle = "پیشرفته و انیمیشن‌سازی کارگاهی";
            summary = "تسلط عالی بر اصول پایه طراحی و تکنیک؛ توصیه به ورود مستقیم به ترم پیشرفته.";
        }
        else if (scoreRatio >= 0.50)
        {
            levelCode = "INTERMEDIATE-2";
            levelTitle = "متوسط و طراحی کاراکتر";
            summary = "آشنایی مناسب با مفاهیم رنگ و فرم؛ ورود به سطح متوسط پیشنهاد می‌شود.";
        }
        else
        {
            levelCode = "BEGINNER-1";
            levelTitle = "مقدماتی و مبانی هنرهای دیجیتال";
            summary = "شروع از مبانی پایه طراحی فیگور و پرسپکتیو برای ساخت پایه مهارتی مستحکم.";
        }

        return new StudentGrowthPlacementScoreResult(totalScore, maxScore, levelCode, levelTitle, summary);
    }

    public string GenerateCertificateVerificationHash(Guid tenantId, Guid studentId, Guid courseId, DateTime issueDateUtc)
    {
        string raw = $"{tenantId}:{studentId}:{courseId}:{issueDateUtc:yyyyMMdd}";
        byte[] hash = SHA256.HashData(Encoding.UTF8.GetBytes(raw));
        return "ACAD-" + Convert.ToHexString(hash).Substring(0, 10).ToUpperInvariant();
    }
}
