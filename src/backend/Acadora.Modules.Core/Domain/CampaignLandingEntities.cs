using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class CampaignLandingPage : AggregateRoot<Guid>
{
    public string Slug { get; private set; } = string.Empty;
    public string Title { get; private set; } = string.Empty;
    public Guid CourseId { get; private set; }
    public string HeroHeadline { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public bool IsPublished { get; private set; } = true;
    public int TotalVisits { get; private set; } = 0;
    public int TotalLeads { get; private set; } = 0;

    private CampaignLandingPage() { }

    public static CampaignLandingPage Create(
        Guid tenantId,
        string slug,
        string title,
        Guid courseId,
        string heroHeadline,
        string? description = null)
    {
        return new CampaignLandingPage
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Slug = slug.Trim().ToLowerInvariant(),
            Title = title.Trim(),
            CourseId = courseId,
            HeroHeadline = heroHeadline.Trim(),
            Description = description?.Trim(),
            IsPublished = true,
            TotalVisits = 0,
            TotalLeads = 0,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void RecordVisit()
    {
        TotalVisits++;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void RecordLead()
    {
        TotalLeads++;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class LandingLeadConversion : AggregateRoot<Guid>
{
    public Guid LandingPageId { get; private set; }
    public string StudentName { get; private set; } = string.Empty;
    public string PhoneNumber { get; private set; } = string.Empty;
    public string? UtmSource { get; private set; }
    public string? UtmMedium { get; private set; }
    public string? UtmCampaign { get; private set; }
    public bool IsEnrolled { get; private set; } = false;

    private LandingLeadConversion() { }

    public static LandingLeadConversion Create(
        Guid tenantId,
        Guid landingPageId,
        string studentName,
        string phoneNumber,
        string? utmSource = null,
        string? utmMedium = null,
        string? utmCampaign = null)
    {
        return new LandingLeadConversion
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            LandingPageId = landingPageId,
            StudentName = studentName.Trim(),
            PhoneNumber = phoneNumber.Trim(),
            UtmSource = utmSource?.Trim().ToLowerInvariant(),
            UtmMedium = utmMedium?.Trim().ToLowerInvariant(),
            UtmCampaign = utmCampaign?.Trim().ToLowerInvariant(),
            IsEnrolled = false,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void MarkEnrolled()
    {
        IsEnrolled = true;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed record CampaignPerformanceReport(
    int TotalLeads,
    int TotalEnrolled,
    double ConversionRatePercentage,
    Dictionary<string, int> LeadsBySource);

public sealed class CampaignRoiCalculator
{
    public CampaignPerformanceReport CalculatePerformance(IEnumerable<LandingLeadConversion> leads)
    {
        var leadList = leads.ToList();
        var totalLeads = leadList.Count;
        var totalEnrolled = leadList.Count(l => l.IsEnrolled);

        var conversionRate = totalLeads > 0
            ? Math.Round((totalEnrolled / (double)totalLeads) * 100, 2)
            : 0.0;

        var bySource = leadList
            .GroupBy(l => string.IsNullOrWhiteSpace(l.UtmSource) ? "direct" : l.UtmSource)
            .ToDictionary(g => g.Key, g => g.Count());

        return new CampaignPerformanceReport(totalLeads, totalEnrolled, conversionRate, bySource);
    }
}
