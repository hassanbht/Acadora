using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum MakeupSessionStatus
{
    Requested = 1,
    Approved = 2,
    Rejected = 3,
    Completed = 4
}

public sealed class MakeupSessionRequest : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid OriginalClassSessionId { get; private set; }
    public Guid? TargetClassSessionId { get; private set; }
    public MakeupSessionStatus Status { get; private set; } = MakeupSessionStatus.Requested;
    public DateTime RequestedAtUtc { get; private set; }
    public DateTime ExpiresAtUtc { get; private set; }
    public Guid? ApprovedByUserId { get; private set; }
    public string? Notes { get; private set; }
    public string? RejectionReason { get; private set; }

    private MakeupSessionRequest() { }

    public static Result<MakeupSessionRequest> Create(
        Guid tenantId,
        Guid studentPersonId,
        Guid originalClassSessionId,
        int validityDays = 45,
        string? notes = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("makeup.student_empty", "شناسه هنرجو الزامی است");
        if (originalClassSessionId == Guid.Empty)
            return Error.Validation("makeup.session_empty", "شناسه جلسه اصلی الزامی است");

        var now = DateTime.UtcNow;

        return new MakeupSessionRequest
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            OriginalClassSessionId = originalClassSessionId,
            Status = MakeupSessionStatus.Requested,
            RequestedAtUtc = now,
            ExpiresAtUtc = now.AddDays(validityDays > 0 ? validityDays : 45),
            Notes = notes?.Trim(),
            CreatedAtUtc = now
        };
    }

    public Result Approve(Guid approvedByUserId, Guid targetSessionId)
    {
        if (Status != MakeupSessionStatus.Requested)
            return Error.Conflict("makeup.invalid_state", $"درخواست در وضعیت {Status} قابل تأیید نیست");

        if (targetSessionId == Guid.Empty)
            return Error.Validation("makeup.target_session_empty", "شناسه جلسه جبرانی هدف الزامی است");

        if (DateTime.UtcNow > ExpiresAtUtc)
            return Error.Conflict("makeup.expired", "مهلت اعتبار درخواست جلسه جبرانی منقضی شده است");

        Status = MakeupSessionStatus.Approved;
        ApprovedByUserId = approvedByUserId;
        TargetClassSessionId = targetSessionId;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Reject(string reason)
    {
        if (Status != MakeupSessionStatus.Requested)
            return Error.Conflict("makeup.invalid_state", $"درخواست در وضعیت {Status} قابل رد کردن نیست");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("makeup.reject_reason_empty", "ثبت دلیل رد درخواست جبرانی الزامی است");

        Status = MakeupSessionStatus.Rejected;
        RejectionReason = reason.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Complete()
    {
        if (Status != MakeupSessionStatus.Approved)
            return Error.Conflict("makeup.not_approved", "تنها جلسات جبرانی تأییدشده قابل تکمیل هستند");

        Status = MakeupSessionStatus.Completed;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public bool IsExpired(DateTime atUtc) => atUtc > ExpiresAtUtc && Status == MakeupSessionStatus.Requested;
}
