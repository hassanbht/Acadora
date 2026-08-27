using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum RenewalOfferStatus
{
    Pending = 1,
    Accepted = 2,
    Declined = 3,
    Expired = 4
}

/// <summary>
/// موجودیت پیشنهاد تمدید دوره طبق ACD-14001..14003
/// </summary>
public sealed class RenewalOffer : AggregateRoot<Guid>
{
    public Guid StudentId { get; private set; }
    public Guid CurrentClassGroupId { get; private set; }
    public Guid TargetCourseId { get; private set; }
    public Guid? TargetClassGroupId { get; private set; }
    public decimal DiscountPercentage { get; private set; } = 0;
    public Money SpecialPrice { get; private set; } = Money.Zero;
    public DateTime OfferedAtUtc { get; private set; }
    public DateTime ExpiresAtUtc { get; private set; }
    public DateTime? AcceptedAtUtc { get; private set; }
    public RenewalOfferStatus Status { get; private set; } = RenewalOfferStatus.Pending;
    public string? Notes { get; private set; }

    private RenewalOffer() { }

    public static Result<RenewalOffer> Create(
        Guid tenantId,
        Guid studentId,
        Guid currentClassGroupId,
        Guid targetCourseId,
        Guid? targetClassGroupId,
        decimal discountPercentage,
        Money specialPrice,
        int validityDays = 14,
        string? notes = null)
    {
        if (tenantId == Guid.Empty)
            return Result.Failure<RenewalOffer>(Error.Validation("renewal.tenant_required", "شناسه آموزشگاه الزامی است."));

        if (studentId == Guid.Empty)
            return Result.Failure<RenewalOffer>(Error.Validation("renewal.student_required", "شناسه هنرجو الزامی است."));

        if (discountPercentage < 0 || discountPercentage > 100)
            return Result.Failure<RenewalOffer>(Error.Validation("renewal.invalid_discount", "درصد تخفیف تمدید باید بین ۰ تا ۱۰۰ باشد."));

        var now = DateTime.UtcNow;
        var offer = new RenewalOffer
        {
            TenantId = tenantId,
            StudentId = studentId,
            CurrentClassGroupId = currentClassGroupId,
            TargetCourseId = targetCourseId,
            TargetClassGroupId = targetClassGroupId,
            DiscountPercentage = discountPercentage,
            SpecialPrice = specialPrice,
            OfferedAtUtc = now,
            ExpiresAtUtc = now.AddDays(validityDays > 0 ? validityDays : 14),
            Status = RenewalOfferStatus.Pending,
            Notes = notes?.Trim()
        };

        return Result.Success(offer);
    }

    public Result Accept(DateTime acceptedAtUtc)
    {
        if (Status != RenewalOfferStatus.Pending)
            return Result.Failure(Error.Conflict("renewal.not_pending", $"پیشنهاد در وضعیت {Status} قابل پذیرش نیست."));

        if (acceptedAtUtc > ExpiresAtUtc)
        {
            Status = RenewalOfferStatus.Expired;
            return Result.Failure(Error.Conflict("renewal.expired", "مهلت استفاده از این پیشنهاد تمدید به پایان رسیده است."));
        }

        Status = RenewalOfferStatus.Accepted;
        AcceptedAtUtc = acceptedAtUtc;
        return Result.Success();
    }

    public void Decline(string? reason = null)
    {
        if (Status == RenewalOfferStatus.Pending)
        {
            Status = RenewalOfferStatus.Declined;
            Notes = string.IsNullOrWhiteSpace(reason) ? Notes : $"{Notes} | دلیل رد: {reason}";
        }
    }
}

public static class CourseRenewalEngine
{
    public static bool IsEligibleForRenewal(int totalSessions, int completedSessions, DateTime classEndDateUtc, DateTime nowUtc)
    {
        var remainingSessions = totalSessions - completedSessions;
        var daysToClassEnd = (classEndDateUtc - nowUtc).TotalDays;

        // مشمول تمدید اگر ۳ جلسه یا کمتر باقی مانده باشد یا کمتر از ۳۰ روز تا پایان دوره باشد
        return remainingSessions <= 3 || (daysToClassEnd <= 30 && daysToClassEnd >= 0);
    }
}
