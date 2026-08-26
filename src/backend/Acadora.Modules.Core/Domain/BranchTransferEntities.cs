using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum BranchTransferStatus
{
    Requested = 1,
    ApprovedBySource = 2,
    ApprovedByDestination = 3,
    Completed = 4,
    Rejected = 5
}

public sealed class BranchTransferRequest : AggregateRoot<Guid>
{
    public Guid StudentId { get; private set; }
    public Guid SourceBranchId { get; private set; }
    public Guid DestinationBranchId { get; private set; }
    public string Reason { get; private set; } = string.Empty;
    public BranchTransferStatus Status { get; private set; } = BranchTransferStatus.Requested;
    public Money TransferredBalance { get; private set; } = Money.Zero;
    public DateTime RequestedAtUtc { get; private set; }
    public DateTime? CompletedAtUtc { get; private set; }

    private BranchTransferRequest() { }

    public static Result<BranchTransferRequest> Create(
        Guid tenantId,
        Guid studentId,
        Guid sourceBranchId,
        Guid destinationBranchId,
        string reason,
        Money? initialBalance = null)
    {
        if (sourceBranchId == destinationBranchId)
        {
            return Error.Validation("transfer.same_branch", "شعبه مبدا و مقصد نمی‌توانند یکسان باشند");
        }

        if (string.IsNullOrWhiteSpace(reason))
        {
            return Error.Validation("transfer.reason_required", "علت انتقال دانش‌آموز الزامی است");
        }

        return new BranchTransferRequest
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentId = studentId,
            SourceBranchId = sourceBranchId,
            DestinationBranchId = destinationBranchId,
            Reason = reason.Trim(),
            Status = BranchTransferStatus.Requested,
            TransferredBalance = initialBalance ?? Money.Zero,
            RequestedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void ApproveBySource()
    {
        Status = BranchTransferStatus.ApprovedBySource;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void ApproveAndComplete()
    {
        Status = BranchTransferStatus.Completed;
        CompletedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Reject()
    {
        Status = BranchTransferStatus.Rejected;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
