namespace Acadora.Modules.Core.Domain;

public enum LeadPriorityTier
{
    Cold = 1,
    Warm = 2,
    Hot = 3
}

public sealed record LeadScoreAssessment(
    Guid LeadId,
    string LeadFullName,
    LeadPriorityTier Tier,
    int Score,
    int RecencyPoints,
    int ActivityPoints,
    int InterestPoints,
    int SourcePoints,
    string RecommendedAction);

/// <summary>
/// امتیازدهی سرنخ (Lead Scoring) مبتنی بر قوانین وزن‌دهی‌شده، دقیقاً به همان سبک ChurnPredictionEngine.
/// این یک مدل یادگیری ماشین یا LLM نیست؛ چون داده تاریخی نرخ تبدیل واقعی در دسترس نیست، از قوانین
/// صریح (تازگی فعالیت، تعداد فعالیت، وجود علاقه‌مندی مشخص به دوره) استفاده می‌شود.
/// </summary>
public sealed class LeadScoringEngine
{
    public LeadScoreAssessment AssessLead(
        Guid leadId,
        string leadFullName,
        LeadSource source,
        DateTime createdAtUtc,
        DateTime? lastActivityAtUtc,
        int activitiesCount,
        bool hasExplicitCourseInterest,
        DateTime nowUtc)
    {
        // 1. Recency Points (Max 40) - بر اساس آخرین فعالیت یا تاریخ ایجاد سرنخ
        var referenceDate = lastActivityAtUtc ?? createdAtUtc;
        var daysSinceReference = (nowUtc - referenceDate).TotalDays;

        int recencyPoints;
        if (daysSinceReference <= 2)
            recencyPoints = 40;
        else if (daysSinceReference <= 7)
            recencyPoints = 25;
        else if (daysSinceReference <= 14)
            recencyPoints = 10;
        else
            recencyPoints = 0;

        // 2. Activity Count Points (Max 30)
        int activityPoints = activitiesCount switch
        {
            >= 3 => 30,
            2 => 20,
            1 => 10,
            _ => 0
        };

        // 3. Explicit Course Interest Points (Max 20)
        int interestPoints = hasExplicitCourseInterest ? 20 : 0;

        // 4. Source Points (Max 10) - کانال‌های حضوری/معرفی معمولاً نیت خرید بالاتری دارند
        int sourcePoints = source is LeadSource.Referral or LeadSource.WalkIn ? 10 : 0;

        var totalScore = recencyPoints + activityPoints + interestPoints + sourcePoints;

        var tier = totalScore switch
        {
            >= 70 => LeadPriorityTier.Hot,
            >= 40 => LeadPriorityTier.Warm,
            _ => LeadPriorityTier.Cold
        };

        var action = tier switch
        {
            LeadPriorityTier.Hot => "تماس فوری امروز؛ این سرنخ فعال و آماده ثبت‌نام است",
            LeadPriorityTier.Warm => "پیگیری تلفنی طی ۲۴ تا ۴۸ ساعت آینده",
            _ => "پیامک یادآوری و افزودن به کمپین پیگیری خودکار"
        };

        return new LeadScoreAssessment(leadId, leadFullName.Trim(), tier, totalScore,
            recencyPoints, activityPoints, interestPoints, sourcePoints, action);
    }
}
