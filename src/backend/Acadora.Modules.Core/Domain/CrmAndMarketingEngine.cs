using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed record UtmTrackingData(
    string? UtmSource,
    string? UtmMedium,
    string? UtmCampaign,
    string? UtmTerm,
    string? UtmContent);

public sealed record LeadEntryModel(
    Guid Id,
    Guid TenantId,
    string FullName,
    PhoneNumber MobilePhone,
    Guid CourseInterestId,
    LeadPipelineStage Stage,
    UtmTrackingData Utm,
    int LeadScore,
    DateTime CreatedAtUtc,
    string? LostReason = null);

public sealed class CrmAndMarketingEngine
{
    public int CalculateLeadScore(LeadEntryModel lead, int interactionCount, bool attendedTrial)
    {
        int score = 10; // Base score for new lead

        if (lead.Utm.UtmSource?.ToLowerInvariant() == "instagram")
            score += 15;
        else if (lead.Utm.UtmSource?.ToLowerInvariant() == "referral")
            score += 30; // Referral leads are hot

        score += Math.Min(30, interactionCount * 10);

        if (attendedTrial)
            score += 40;

        return Math.Min(100, score);
    }

    public LeadEntryModel TransitionStage(LeadEntryModel lead, LeadPipelineStage newStage, string? lostReason = null)
    {
        return lead with
        {
            Stage = newStage,
            LostReason = newStage == LeadPipelineStage.Lost ? lostReason : null
        };
    }
}
