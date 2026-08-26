namespace Acadora.Modules.Academic.Domain;

public sealed record SkillGrowthReport(
    Guid StudentId,
    int CreativityScore,
    int TechniqueScore,
    int ProblemSolvingScore,
    int DisciplineScore,
    int CompletedProjectsCount,
    double OverallGrowthPercentage,
    string SummaryNarrative);

public sealed class StudentSkillGrowthInfographicEngine
{
    public SkillGrowthReport GenerateGrowthReport(
        Guid studentId,
        int completedProjects,
        int onTimeSubmissions,
        int attendanceRatePercent,
        int teacherEvaluationScore)
    {
        var creativity = Math.Clamp(teacherEvaluationScore + 5, 0, 100);
        var technique = Math.Clamp((completedProjects * 10) + 20, 0, 100);
        var problemSolving = Math.Clamp(teacherEvaluationScore, 0, 100);
        var discipline = Math.Clamp(attendanceRatePercent, 0, 100);

        var overallAverage = Math.Round((creativity + technique + problemSolving + discipline) / 4.0, 1);

        var narrative = overallAverage >= 85
            ? "رشد مهارتی و خلاقیت فوق‌العاده در طول دوره؛ پروژه‌های نهایی با کیفیت عالی ارائه شده‌اند."
            : overallAverage >= 70
                ? "پیشرفت بسیار خوب در درک مفاهیم فنی و تعهد به انجام تکالیف و حضور منظم."
                : "نیازمند تمرین بیشتر بر روی اصول پایه و افزایش دقت در تحویل سر وقت تمارین.";

        return new SkillGrowthReport(
            studentId,
            creativity,
            technique,
            problemSolving,
            discipline,
            completedProjects,
            overallAverage,
            narrative);
    }
}
