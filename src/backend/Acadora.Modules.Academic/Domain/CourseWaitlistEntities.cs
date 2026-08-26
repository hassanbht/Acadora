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

    public void OfferSeat(TimeSpan duration)
    {
        Status = WaitlistStatus.OfferedSeat;
        SeatOfferedAtUtc = DateTime.UtcNow;
        SeatOfferExpiryUtc = DateTime.UtcNow.Add(duration);
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkEnrolled()
    {
        Status = WaitlistStatus.Enrolled;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkExpired()
    {
        Status = WaitlistStatus.Expired;
        UpdatedAtUtc = DateTime.UtcNow;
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
