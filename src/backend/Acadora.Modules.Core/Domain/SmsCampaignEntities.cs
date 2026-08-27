using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum SmsCampaignAudience
{
    AllStudents = 1,
    DebtorsOnly = 2,
    AbsentStudentsToday = 3,
    ParentsOnly = 4,
    SpecificCourse = 5
}

public enum SmsCampaignStatus
{
    Draft = 1,
    Sent = 2,
    Failed = 3
}

public sealed class SmsCampaign : AggregateRoot<Guid>
{
    public string Title { get; private set; } = string.Empty;
    public string MessageTemplate { get; private set; } = string.Empty;
    public SmsCampaignAudience TargetAudience { get; private set; } = SmsCampaignAudience.AllStudents;
    public int RecipientsCount { get; private set; } = 0;
    public int DeliveredCount { get; private set; } = 0;
    public Money TotalCost { get; private set; } = Money.Zero;
    public SmsCampaignStatus Status { get; private set; } = SmsCampaignStatus.Draft;
    public Guid SentByStaffId { get; private set; }
    public DateTime? SentAtUtc { get; private set; }

    private SmsCampaign() { }

    public static Result<SmsCampaign> Create(
        Guid tenantId,
        string title,
        string messageTemplate,
        SmsCampaignAudience targetAudience,
        int recipientsCount,
        Guid sentByStaffId,
        Money? unitCost = null)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("campaign.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("campaign.title_empty", "عنوان کمپین پیامکی الزامی است");
        if (string.IsNullOrWhiteSpace(messageTemplate))
            return Error.Validation("campaign.message_empty", "متن الگوی پیامک الزامی است");

        var costPerSms = unitCost ?? Money.FromTomans(150);
        var totalCost = Money.FromRials(costPerSms.Rials * recipientsCount);

        return new SmsCampaign
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            MessageTemplate = messageTemplate.Trim(),
            TargetAudience = targetAudience,
            RecipientsCount = recipientsCount,
            DeliveredCount = recipientsCount,
            TotalCost = totalCost,
            Status = SmsCampaignStatus.Sent,
            SentByStaffId = sentByStaffId,
            SentAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
