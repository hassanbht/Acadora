using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AbandonedStage
{
    ClassSelection = 1,
    FormCompletion = 2,
    Payment = 3
}

public enum AbandonedLeadStatus
{
    Pending = 1,
    Enrolled = 2,
    Unsubscribed = 3,
    MaxAttemptsReached = 4
}

public sealed class AbandonedRegistrationLead : AggregateRoot<Guid>
{
    public const int MaxAllowedFollowUpMessages = 3;

    public string StudentName { get; private set; } = string.Empty;
    public string PhoneNumber { get; private set; } = string.Empty;
    public Guid CourseId { get; private set; }
    public AbandonedStage Stage { get; private set; }
    public int MessagesSentCount { get; private set; } = 0;
    public DateTime? LastMessageSentAtUtc { get; private set; }
    public AbandonedLeadStatus Status { get; private set; } = AbandonedLeadStatus.Pending;

    private AbandonedRegistrationLead() { }

    public static AbandonedRegistrationLead Create(
        Guid tenantId,
        string studentName,
        string phoneNumber,
        Guid courseId,
        AbandonedStage stage)
    {
        return new AbandonedRegistrationLead
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentName = studentName.Trim(),
            PhoneNumber = phoneNumber.Trim(),
            CourseId = courseId,
            Stage = stage,
            MessagesSentCount = 0,
            Status = AbandonedLeadStatus.Pending,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public bool CanSendFollowUp()
    {
        return Status == AbandonedLeadStatus.Pending && MessagesSentCount < MaxAllowedFollowUpMessages;
    }

    public void RecordFollowUpSent(DateTime sentAtUtc)
    {
        if (!CanSendFollowUp())
            return;

        MessagesSentCount++;
        LastMessageSentAtUtc = sentAtUtc;

        if (MessagesSentCount >= MaxAllowedFollowUpMessages)
        {
            Status = AbandonedLeadStatus.MaxAttemptsReached;
        }

        UpdatedAtUtc = sentAtUtc;
    }

    public void MarkEnrolled()
    {
        Status = AbandonedLeadStatus.Enrolled;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Unsubscribe()
    {
        Status = AbandonedLeadStatus.Unsubscribed;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class AbandonedRegistrationFollowUpEngine
{
    public IReadOnlyList<AbandonedRegistrationLead> GetEligibleLeadsForFollowUp(
        IEnumerable<AbandonedRegistrationLead> leads,
        DateTime referenceNowUtc)
    {
        var eligible = new List<AbandonedRegistrationLead>();

        foreach (var lead in leads)
        {
            if (!lead.CanSendFollowUp())
                continue;

            // Follow-up 1: after 2 hours
            if (lead.MessagesSentCount == 0 && (referenceNowUtc - lead.CreatedAtUtc).TotalHours >= 2)
            {
                eligible.Add(lead);
            }
            // Follow-up 2: after 24 hours from last message
            else if (lead.MessagesSentCount == 1 && lead.LastMessageSentAtUtc.HasValue && (referenceNowUtc - lead.LastMessageSentAtUtc.Value).TotalHours >= 24)
            {
                eligible.Add(lead);
            }
            // Follow-up 3: after 48 hours from last message
            else if (lead.MessagesSentCount == 2 && lead.LastMessageSentAtUtc.HasValue && (referenceNowUtc - lead.LastMessageSentAtUtc.Value).TotalHours >= 48)
            {
                eligible.Add(lead);
            }
        }

        return eligible;
    }
}
