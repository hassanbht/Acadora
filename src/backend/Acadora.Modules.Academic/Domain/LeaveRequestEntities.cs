using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum LeaveRequestStatus
{
    Pending = 1,
    Approved = 2,
    Rejected = 3,
    Cancelled = 4
}

public enum LeaveRequestReasonCategory
{
    Sickness = 1,
    FamilyTravel = 2,
    SchoolExamConflict = 3,
    PersonalFamilyMatters = 4,
    Other = 5
}

public sealed class TeacherLeaveRequest : AggregateRoot<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public DateTime LeaveDateUtc { get; private set; }
    public int SessionNumber { get; private set; }
    public LeaveRequestReasonCategory ReasonCategory { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public string? AttachmentName { get; private set; }
    public LeaveRequestStatus Status { get; private set; }
    public string? RejectionReason { get; private set; }
    public Guid? ReviewedByPersonId { get; private set; }
    public string? ReviewerNotes { get; private set; }
    public DateTime? ReviewedAtUtc { get; private set; }

    private TeacherLeaveRequest() { }

    public static TeacherLeaveRequest Create(
        Guid tenantId,
        Guid teacherPersonId,
        Guid classGroupId,
        DateTime leaveDateUtc,
        int sessionNumber,
        LeaveRequestReasonCategory reasonCategory,
        string description,
        string? attachmentName = null)
    {
        return new TeacherLeaveRequest
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            ClassGroupId = classGroupId,
            LeaveDateUtc = leaveDateUtc,
            SessionNumber = sessionNumber,
            ReasonCategory = reasonCategory,
            Description = description.Trim(),
            AttachmentName = attachmentName?.Trim(),
            Status = LeaveRequestStatus.Pending,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Approve(Guid reviewedByPersonId, string? reviewerNotes = null)
    {
        if (Status != LeaveRequestStatus.Pending)
            return Error.Conflict("leave_request.not_pending", "فقط درخواست‌های در انتظار را می‌توان تایید کرد");

        Status = LeaveRequestStatus.Approved;
        ReviewedByPersonId = reviewedByPersonId;
        ReviewerNotes = reviewerNotes?.Trim();
        ReviewedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Reject(string rejectionReason, Guid reviewedByPersonId, string? reviewerNotes = null)
    {
        if (Status != LeaveRequestStatus.Pending)
            return Error.Conflict("leave_request.not_pending", "فقط درخواست‌های در انتظار را می‌توان رد کرد");

        if (string.IsNullOrWhiteSpace(rejectionReason))
            return Error.Validation("leave_request.rejection_reason_required", "علت رد درخواست الزامی است");

        Status = LeaveRequestStatus.Rejected;
        RejectionReason = rejectionReason.Trim();
        ReviewedByPersonId = reviewedByPersonId;
        ReviewerNotes = reviewerNotes?.Trim();
        ReviewedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Cancel()
    {
        if (Status != LeaveRequestStatus.Pending)
            return Error.Conflict("leave_request.not_pending", "فقط درخواست‌های در انتظار را می‌توان لغو کرد");

        Status = LeaveRequestStatus.Cancelled;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Update(
        DateTime? leaveDateUtc = null,
        int? sessionNumber = null,
        LeaveRequestReasonCategory? reasonCategory = null,
        string? description = null,
        string? attachmentName = null)
    {
        if (Status != LeaveRequestStatus.Pending)
            return Error.Conflict("leave_request.not_pending", "فقط درخواست‌های در انتظار را می‌توان ویرایش کرد");

        if (leaveDateUtc.HasValue) LeaveDateUtc = leaveDateUtc.Value;
        if (sessionNumber.HasValue) SessionNumber = sessionNumber.Value;
        if (reasonCategory.HasValue) ReasonCategory = reasonCategory.Value;
        if (description != null) Description = description.Trim();
        if (attachmentName != null) AttachmentName = attachmentName.Trim();

        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}
