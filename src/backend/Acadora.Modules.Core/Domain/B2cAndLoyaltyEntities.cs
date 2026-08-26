using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum StudentSelfServiceRequestType
{
    ExcusedAbsence = 1,
    MakeupBooking = 2,
    ClassTransfer = 3,
    CertificateRequest = 4
}

public enum StudentSelfServiceRequestStatus
{
    Pending = 1,
    Approved = 2,
    Rejected = 3,
    Completed = 4
}

public sealed class StudentSelfServiceRequest : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid? GuardianPersonId { get; private set; }
    public StudentSelfServiceRequestType RequestType { get; private set; }
    public Guid? ClassGroupId { get; private set; }
    public Guid? SessionId { get; private set; }
    public string Reason { get; private set; } = string.Empty;
    public string? AttachmentPath { get; private set; }
    public StudentSelfServiceRequestStatus Status { get; private set; } = StudentSelfServiceRequestStatus.Pending;
    public Guid? ReviewedByStaffPersonId { get; private set; }
    public string? DecisionNotes { get; private set; }
    public DateTime? ReviewedAtUtc { get; private set; }

    private StudentSelfServiceRequest() { }

    public static Result<StudentSelfServiceRequest> Submit(
        Guid tenantId,
        Guid studentPersonId,
        StudentSelfServiceRequestType requestType,
        string reason,
        Guid? guardianPersonId = null,
        Guid? classGroupId = null,
        Guid? sessionId = null,
        string? attachmentPath = null)
    {
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("b2c_request.reason_empty", "علت ثبت درخواست الزامی است");

        return new StudentSelfServiceRequest
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            GuardianPersonId = guardianPersonId,
            RequestType = requestType,
            Reason = reason.Trim(),
            ClassGroupId = classGroupId,
            SessionId = sessionId,
            AttachmentPath = attachmentPath?.Trim(),
            Status = StudentSelfServiceRequestStatus.Pending,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Approve(Guid staffPersonId, string? notes = null)
    {
        if (Status != StudentSelfServiceRequestStatus.Pending)
            return Error.Conflict("b2c_request.not_pending", "این درخواست در وضعیت معلق قرار ندارد");

        Status = StudentSelfServiceRequestStatus.Approved;
        ReviewedByStaffPersonId = staffPersonId;
        DecisionNotes = notes?.Trim();
        ReviewedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result Reject(Guid staffPersonId, string rejectionReason)
    {
        if (Status != StudentSelfServiceRequestStatus.Pending)
            return Error.Conflict("b2c_request.not_pending", "این درخواست در وضعیت معلق قرار ندارد");
        if (string.IsNullOrWhiteSpace(rejectionReason))
            return Error.Validation("b2c_request.rejection_reason_empty", "علت عدم موافقت با درخواست الزامی است");

        Status = StudentSelfServiceRequestStatus.Rejected;
        ReviewedByStaffPersonId = staffPersonId;
        DecisionNotes = rejectionReason.Trim();
        ReviewedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed class ReferralCode : AggregateRoot<Guid>
{
    public string Code { get; private set; } = string.Empty;
    public Guid OwnerPersonId { get; private set; }
    public decimal NewStudentDiscountPercentage { get; private set; } = 10m; // 10% discount for new student
    public Money ReferrerRewardAmount { get; private set; } = Money.FromTomans(200_000); // 200,000 Tomans reward for referrer
    public int MaxUsages { get; private set; } = 50;
    public int UsagesCount { get; private set; } = 0;
    public bool IsActive { get; private set; } = true;

    private ReferralCode() { }

    public static Result<ReferralCode> Generate(
        Guid tenantId,
        Guid ownerPersonId,
        string? customCode = null,
        decimal discountPercentage = 10m,
        Money? referrerReward = null,
        int maxUsages = 50)
    {
        var code = string.IsNullOrWhiteSpace(customCode)
            ? $"REF-{Guid.NewGuid():N}"[..12].ToUpperInvariant()
            : customCode.Trim().ToUpperInvariant();

        return new ReferralCode
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Code = code,
            OwnerPersonId = ownerPersonId,
            NewStudentDiscountPercentage = discountPercentage,
            ReferrerRewardAmount = referrerReward ?? Money.FromTomans(200_000),
            MaxUsages = maxUsages,
            UsagesCount = 0,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result RecordUsage()
    {
        if (!IsActive)
            return Error.Validation("referral.inactive", "کد معرف غیرفعال است");
        if (UsagesCount >= MaxUsages)
            return Error.Validation("referral.max_usages_reached", "سقف استفاده از این کد معرف تکمیل شده است");

        UsagesCount++;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public enum LoyaltyPointTransactionType
{
    EarnedForAttendance = 1,
    EarnedForEarlyRenewal = 2,
    EarnedForEvent = 3,
    RedeemedForDiscount = 4,
    Adjustment = 5
}

public sealed class LoyaltyPointLedgerEntry : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public LoyaltyPointTransactionType Type { get; private set; }
    public int PointsChange { get; private set; }
    public int BalanceAfter { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public string? ReferenceId { get; private set; }

    private LoyaltyPointLedgerEntry() { }

    public static LoyaltyPointLedgerEntry Record(
        Guid tenantId,
        Guid studentPersonId,
        LoyaltyPointTransactionType type,
        int pointsChange,
        int currentBalance,
        string description,
        string? referenceId = null)
    {
        var newBalance = currentBalance + pointsChange;
        return new LoyaltyPointLedgerEntry
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            Type = type,
            PointsChange = pointsChange,
            BalanceAfter = newBalance > 0 ? newBalance : 0,
            Description = description.Trim(),
            ReferenceId = referenceId,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class RenewalAndLoyaltyService
{
    // Double-sided referral reward calculation
    public Result<(Money studentDiscount, Money referrerRewardAmount, string rewardDescription)> CalculateReferralReward(
        ReferralCode referralCode,
        Guid newStudentPersonId,
        Money tuitionAmount)
    {
        var usageResult = referralCode.RecordUsage();
        if (usageResult.IsFailure)
            return usageResult.Error;

        var discountRials = (long)Math.Round(tuitionAmount.Rials * (referralCode.NewStudentDiscountPercentage / 100m));
        var studentDiscount = Money.FromRials(discountRials);
        var rewardDescription = $"پاداش معرفی هنرجوی جدید ({newStudentPersonId}) با کد {referralCode.Code}";

        return (studentDiscount, referralCode.ReferrerRewardAmount, rewardDescription);
    }

    // Check remaining sessions and determine early renewal discount eligibility
    public bool IsEligibleForEarlyRenewal(int totalSessions, int completedSessions, int remainingSessionsThreshold = 3)
    {
        var remaining = totalSessions - completedSessions;
        return remaining <= remainingSessionsThreshold && remaining >= 0;
    }
}
