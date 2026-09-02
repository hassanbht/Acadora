namespace Acadora.Modules.Academic.Domain;

/// <summary>
/// دلیل پیشنهاد تمدید: چرا این ارائه دوره به‌عنوان گزینه تمدید به هنرجو پیشنهاد شده است.
/// </summary>
public enum RenewalRecommendationReason
{
    SameClassContinuation = 1,
    NextLevel = 2,
    SameTeacher = 3
}

/// <summary>
/// یک ارائه دوره کاندید برای تمدید که از دیتابیس واقعی خوانده شده (هیچ داده جعلی نیست).
/// </summary>
public sealed record RenewalCandidate(
    Guid CourseOfferingId,
    string CourseTitle,
    RenewalRecommendationReason Reason,
    bool IsSameTeacherAsCurrent);

public sealed record RenewalRecommendation(
    Guid CourseOfferingId,
    string CourseTitle,
    RenewalRecommendationReason Reason,
    int Score,
    decimal SuggestedDiscountPercent,
    string ReasonDescriptionFa);

/// <summary>
/// موتور پیشنهاد تمدید مبتنی بر قوانین وزن‌دهی‌شده (rule-based)، به همان سبک ChurnPredictionEngine.
/// این یک مدل هوش مصنوعی/LLM واقعی نیست؛ صرفاً منطق دامنه است.
/// </summary>
public sealed class RenewalRecommendationEngine
{
    public IReadOnlyList<RenewalRecommendation> Recommend(
        int totalSessionsAllocated,
        int completedSessionsCount,
        DateTime? courseEndDateUtc,
        DateTime nowUtc,
        IReadOnlyCollection<RenewalCandidate> candidates)
    {
        var discountPercent = DetermineDiscountTier(courseEndDateUtc, nowUtc);

        var recommendations = candidates.Select(candidate =>
        {
            var baseScore = candidate.Reason switch
            {
                RenewalRecommendationReason.SameClassContinuation => 100,
                RenewalRecommendationReason.NextLevel => 80,
                RenewalRecommendationReason.SameTeacher => 60,
                _ => 0
            };

            if (candidate.IsSameTeacherAsCurrent && candidate.Reason != RenewalRecommendationReason.SameTeacher)
                baseScore += 10;

            var reasonText = candidate.Reason switch
            {
                RenewalRecommendationReason.SameClassContinuation => "ادامه همان دوره در ترم بعدی",
                RenewalRecommendationReason.NextLevel => "ارتقا به سطح بعدی همان دسته‌بندی",
                RenewalRecommendationReason.SameTeacher => "دوره دیگری با همان مدرس",
                _ => ""
            };

            return new RenewalRecommendation(
                candidate.CourseOfferingId,
                candidate.CourseTitle,
                candidate.Reason,
                baseScore,
                discountPercent,
                reasonText);
        });

        return recommendations.OrderByDescending(r => r.Score).ToList();
    }

    /// <summary>
    /// تخفیف تمدید بر اساس زودتر بودن اقدام هنرجو نسبت به پایان دوره فعلی تعیین می‌شود
    /// (هرچه زودتر تمدید کند، تخفیف بیشتر) - منطق ساده و قانون‌محور، نه یک مدل قیمت‌گذاری پیچیده.
    /// </summary>
    private static decimal DetermineDiscountTier(DateTime? courseEndDateUtc, DateTime nowUtc)
    {
        if (!courseEndDateUtc.HasValue)
            return 5m;

        var daysToEnd = (courseEndDateUtc.Value - nowUtc).TotalDays;

        if (daysToEnd >= 21)
            return 15m;
        if (daysToEnd >= 7)
            return 10m;
        return 5m;
    }
}
