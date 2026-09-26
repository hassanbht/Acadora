using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum WaitlistStatus
{
    Waiting = 1,
    OfferedSeat = 2,
    Enrolled = 3,
    Expired = 4,
    Cancelled = 5
}

public sealed class CourseWaitlistEntry : AggregateRoot<Guid>
{
    public Guid CourseId { get; private set; }
    public Guid? ClassGroupId { get; private set; }
    public Guid StudentId { get; private set; }
    public int PriorityIndex { get; private set; }
    public WaitlistStatus Status { get; private set; } = WaitlistStatus.Waiting;
    public DateTime? SeatOfferedAtUtc { get; private set; }
    public DateTime? SeatOfferExpiryUtc { get; private set; }

    private CourseWaitlistEntry() { }

    public static CourseWaitlistEntry Create(
        Guid tenantId,
        Guid courseId,
        Guid studentId,
        int priorityIndex,
        Guid? classGroupId = null)
    {
        return new CourseWaitlistEntry
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            CourseId = courseId,
            ClassGroupId = classGroupId,
            StudentId = studentId,
            PriorityIndex = priorityIndex,
            Status = WaitlistStatus.Waiting,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    // Phase 3: the class waitlist is the single waitlist of the registration flow (Waiting → Offered → Accepted
    // (= Enrolled) | Expired | Cancelled). Transitions are guarded; an invalid one returns a Conflict and changes nothing.
    public Result OfferSeat(TimeSpan duration) => OfferSeat(duration, DateTime.UtcNow);

    public Result OfferSeat(TimeSpan duration, DateTime utcNow)
    {
        if (Status != WaitlistStatus.Waiting)
            return Error.Conflict("waitlist.invalid_transition", $"پیشنهاد صندلی فقط برای وضعیت انتظار ممکن است ({Status})");
        if (duration <= TimeSpan.Zero)
            return Error.Validation("waitlist.invalid_offer_duration", "مهلت پیشنهاد صندلی نامعتبر است");
        Status = WaitlistStatus.OfferedSeat;
        SeatOfferedAtUtc = utcNow;
        SeatOfferExpiryUtc = utcNow.Add(duration);
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }

    /// <summary>True while an offered seat is still held for this entry.</summary>
    public bool HoldsSeat(DateTime utcNow) =>
        Status == WaitlistStatus.OfferedSeat && SeatOfferExpiryUtc.HasValue && SeatOfferExpiryUtc.Value > utcNow;

    public Result MarkEnrolled() => MarkEnrolled(DateTime.UtcNow);

    public Result MarkEnrolled(DateTime utcNow)
    {
        if (Status is not (WaitlistStatus.Waiting or WaitlistStatus.OfferedSeat))
            return Error.Conflict("waitlist.invalid_transition", $"این ردیف لیست انتظار قابل پذیرش نیست ({Status})");
        Status = WaitlistStatus.Enrolled;
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }

    public Result MarkExpired() => MarkExpired(DateTime.UtcNow);

    public Result MarkExpired(DateTime utcNow)
    {
        if (Status is not (WaitlistStatus.Waiting or WaitlistStatus.OfferedSeat))
            return Error.Conflict("waitlist.invalid_transition", $"این ردیف لیست انتظار قابل انقضا نیست ({Status})");
        Status = WaitlistStatus.Expired;
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }

    public Result Cancel(DateTime utcNow)
    {
        if (Status is not (WaitlistStatus.Waiting or WaitlistStatus.OfferedSeat))
            return Error.Conflict("waitlist.invalid_transition", $"این ردیف لیست انتظار قابل لغو نیست ({Status})");
        Status = WaitlistStatus.Cancelled;
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }
}

public sealed class CourseWaitlistManager
{
    public CourseWaitlistEntry? PromoteNextCandidate(
        IEnumerable<CourseWaitlistEntry> waitlist,
        TimeSpan offerDuration)
    {
        var nextCandidate = waitlist
            .Where(w => w.Status == WaitlistStatus.Waiting)
            .OrderBy(w => w.PriorityIndex)
            .FirstOrDefault();

        if (nextCandidate != null)
        {
            nextCandidate.OfferSeat(offerDuration);
        }

        return nextCandidate;
    }
}
