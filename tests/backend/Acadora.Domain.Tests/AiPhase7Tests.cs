using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class AiPhase7Tests
{
    [Fact]
    public void RenewalRecommendationEngine_RanksSameClassContinuationAboveOtherReasons()
    {
        var engine = new RenewalRecommendationEngine();
        var sameClassOfferingId = Guid.NewGuid();
        var nextLevelOfferingId = Guid.NewGuid();
        var sameTeacherOfferingId = Guid.NewGuid();

        var candidates = new List<RenewalCandidate>
        {
            new(nextLevelOfferingId, "دوره سطح بعدی", RenewalRecommendationReason.NextLevel, false),
            new(sameTeacherOfferingId, "دوره دیگر همان مدرس", RenewalRecommendationReason.SameTeacher, true),
            new(sameClassOfferingId, "ادامه همان دوره", RenewalRecommendationReason.SameClassContinuation, false)
        };

        var recommendations = engine.Recommend(
            totalSessionsAllocated: 10,
            completedSessionsCount: 8,
            courseEndDateUtc: DateTime.UtcNow.AddDays(5),
            nowUtc: DateTime.UtcNow,
            candidates: candidates);

        Assert.Equal(3, recommendations.Count);
        Assert.Equal(sameClassOfferingId, recommendations[0].CourseOfferingId);
        Assert.Equal(RenewalRecommendationReason.SameClassContinuation, recommendations[0].Reason);
    }

    [Theory]
    [InlineData(25, 15)]
    [InlineData(10, 10)]
    [InlineData(3, 5)]
    public void RenewalRecommendationEngine_TiersDiscountByDaysToCourseEnd(int daysToEnd, decimal expectedDiscount)
    {
        var engine = new RenewalRecommendationEngine();
        var now = DateTime.UtcNow;

        var recommendations = engine.Recommend(
            totalSessionsAllocated: 10,
            completedSessionsCount: 7,
            courseEndDateUtc: now.AddDays(daysToEnd),
            nowUtc: now,
            candidates: new List<RenewalCandidate> { new(Guid.NewGuid(), "دوره", RenewalRecommendationReason.SameClassContinuation, false) });

        Assert.Equal(expectedDiscount, recommendations[0].SuggestedDiscountPercent);
    }

    [Fact]
    public void SmartScheduleSuggestionEngine_ExcludesSlotsConflictingWithExistingTeacherSession()
    {
        var engine = new SmartScheduleSuggestionEngine();
        var tenantId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();

        // یک شنبه ساعت ۱۰ تا ۱۲ برای استاد اشغال است (Sunday = DayOfWeek.Sunday)
        var now = new DateTime(2026, 9, 2, 6, 0, 0, DateTimeKind.Utc); // Wednesday
        var occupiedSunday = now.Date.AddDays(((int)DayOfWeek.Sunday - (int)now.DayOfWeek + 7) % 7 == 0 ? 7 : ((int)DayOfWeek.Sunday - (int)now.DayOfWeek + 7) % 7);
        var occupiedSession = ClassSession.Create(tenantId, classGroupId, 1,
            occupiedSunday.AddHours(10), occupiedSunday.AddHours(12), teacherId).Value;

        var slots = engine.SuggestSlots(
            teacherId, roomId: null, desiredDurationMinutes: 90, nowUtc: now,
            teacherSessions: new[] { occupiedSession }, roomSessions: Array.Empty<ClassSession>(), maxResults: 50);

        Assert.NotEmpty(slots);
        Assert.DoesNotContain(slots, s =>
            s.DayOfWeek == DayOfWeek.Sunday &&
            s.StartTime < TimeSpan.FromHours(12) && s.EndTime > TimeSpan.FromHours(10));
    }

    [Fact]
    public void SmartScheduleSuggestionEngine_PenalizesPeakHours()
    {
        var engine = new SmartScheduleSuggestionEngine();
        var teacherId = Guid.NewGuid();
        var now = DateTime.UtcNow;

        var slots = engine.SuggestSlots(
            teacherId, roomId: null, desiredDurationMinutes: 60, nowUtc: now,
            teacherSessions: Array.Empty<ClassSession>(), roomSessions: Array.Empty<ClassSession>(), maxResults: 200);

        var peakSlot = slots.First(s => s.StartTime.Hours is >= 16 and < 20);
        var offPeakSlot = slots.First(s => s.StartTime.Hours is >= 9 and < 16);

        Assert.True(offPeakSlot.Score > peakSlot.Score);
    }

    [Fact]
    public void LeadScoringEngine_ScoresRecentActiveInterestedReferralLeadAsHot()
    {
        var engine = new LeadScoringEngine();
        var now = DateTime.UtcNow;

        var assessment = engine.AssessLead(
            leadId: Guid.NewGuid(),
            leadFullName: "مریم احمدی",
            source: LeadSource.Referral,
            createdAtUtc: now.AddDays(-10),
            lastActivityAtUtc: now.AddHours(-6),
            activitiesCount: 3,
            hasExplicitCourseInterest: true,
            nowUtc: now);

        // 40 (recency) + 30 (activity) + 20 (interest) + 10 (referral) = 100
        Assert.Equal(100, assessment.Score);
        Assert.Equal(LeadPriorityTier.Hot, assessment.Tier);
    }

    [Fact]
    public void LeadScoringEngine_ScoresStaleInactiveLeadAsCold()
    {
        var engine = new LeadScoringEngine();
        var now = DateTime.UtcNow;

        var assessment = engine.AssessLead(
            leadId: Guid.NewGuid(),
            leadFullName: "علی رضایی",
            source: LeadSource.Instagram,
            createdAtUtc: now.AddDays(-40),
            lastActivityAtUtc: null,
            activitiesCount: 0,
            hasExplicitCourseInterest: false,
            nowUtc: now);

        Assert.Equal(0, assessment.Score);
        Assert.Equal(LeadPriorityTier.Cold, assessment.Tier);
    }

    [Fact]
    public void AcademyFaqKnowledgeBase_FindsRelevantAnswerForRenewalQuestion()
    {
        var results = AcademyFaqKnowledgeBase.Search("چطور تمدید دوره پیشنهاد بدهم");

        Assert.NotEmpty(results);
        Assert.Contains(results, r => r.Answer.Contains("renewals/recommendations"));
    }

    [Fact]
    public void AcademyFaqKnowledgeBase_ReturnsEmptyForUnrelatedQuery()
    {
        var results = AcademyFaqKnowledgeBase.Search("قیمت دلار امروز چند است");

        Assert.Empty(results);
    }
}
