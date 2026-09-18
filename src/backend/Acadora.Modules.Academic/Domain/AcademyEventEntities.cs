using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum EventType
{
    Workshop = 1,
    Seminar = 2,
    Exhibition = 3,
    Competition = 4,
    Other = 5
}

public enum EventStatus
{
    Draft = 1,
    Published = 2,
    RegistrationClosed = 3,
    Completed = 4,
    Cancelled = 5
}

public sealed class AcademyEvent : AggregateRoot<Guid>
{
    public string Title { get; private set; } = string.Empty;
    public string Description { get; private set; } = string.Empty;
    public EventType Type { get; private set; } = EventType.Workshop;
    public Guid? BranchId { get; private set; }
    public DateTime StartDateTimeUtc { get; private set; }
    public DateTime EndDateTimeUtc { get; private set; }
    public double DurationHours => (EndDateTimeUtc > StartDateTimeUtc) ? Math.Round((EndDateTimeUtc - StartDateTimeUtc).TotalHours, 1) : 0;
    public int Capacity { get; private set; }
    public int RegisteredCount { get; private set; } = 0;
    public int RemainingCapacity => Capacity > RegisteredCount ? (Capacity - RegisteredCount) : 0;
    public Money TicketPrice { get; private set; } = Money.Zero;
    public string? InstructorNames { get; private set; }
    public string? LocationDetails { get; private set; }
    public EventStatus Status { get; private set; } = EventStatus.Draft;

    private readonly List<EventRegistration> _registrations = new();
    public IReadOnlyCollection<EventRegistration> Registrations => _registrations.AsReadOnly();

    private AcademyEvent() { }

    public static Result<AcademyEvent> Create(
        Guid tenantId,
        string title,
        string description,
        EventType type,
        DateTime startDateTimeUtc,
        DateTime endDateTimeUtc,
        int capacity,
        Money ticketPrice,
        Guid? branchId = null,
        string? instructorNames = null,
        string? locationDetails = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("event.title_empty", "عنوان رویداد یا کارگاه الزامی است");
        if (capacity <= 0)
            return Error.Validation("event.invalid_capacity", "ظرفیت رویداد باید بیشتر از صفر باشد");
        var startUtc = startDateTimeUtc.Kind == DateTimeKind.Unspecified
            ? DateTime.SpecifyKind(startDateTimeUtc, DateTimeKind.Utc)
            : startDateTimeUtc.ToUniversalTime();

        var endUtc = endDateTimeUtc.Kind == DateTimeKind.Unspecified
            ? DateTime.SpecifyKind(endDateTimeUtc, DateTimeKind.Utc)
            : endDateTimeUtc.ToUniversalTime();

        if (endUtc <= startUtc)
            return Error.Validation("event.invalid_dates", "زمان پایان رویداد باید بعد از زمان شروع باشد");

        return new AcademyEvent
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            Description = description?.Trim() ?? string.Empty,
            Type = type,
            BranchId = branchId,
            StartDateTimeUtc = startUtc,
            EndDateTimeUtc = endUtc,
            Capacity = capacity,
            RegisteredCount = 0,
            TicketPrice = ticketPrice,
            InstructorNames = instructorNames?.Trim(),
            LocationDetails = locationDetails?.Trim(),
            Status = EventStatus.Published,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result<bool> Update(
        string title,
        string description,
        EventType type,
        DateTime startDateTimeUtc,
        DateTime endDateTimeUtc,
        int capacity,
        Money ticketPrice,
        Guid? branchId = null,
        string? instructorNames = null,
        string? locationDetails = null,
        EventStatus? status = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("event.title_empty", "عنوان رویداد یا کارگاه الزامی است");
        if (capacity <= 0 || capacity < RegisteredCount)
            return Error.Validation("event.invalid_capacity", $"ظرفیت جدید ({capacity}) نمی‌تواند کمتر از تعداد افراد ثبت‌نام شده ({RegisteredCount}) باشد");
        var startUtc = startDateTimeUtc.Kind == DateTimeKind.Unspecified
            ? DateTime.SpecifyKind(startDateTimeUtc, DateTimeKind.Utc)
            : startDateTimeUtc.ToUniversalTime();

        var endUtc = endDateTimeUtc.Kind == DateTimeKind.Unspecified
            ? DateTime.SpecifyKind(endDateTimeUtc, DateTimeKind.Utc)
            : endDateTimeUtc.ToUniversalTime();

        if (endUtc <= startUtc)
            return Error.Validation("event.invalid_dates", "زمان پایان رویداد باید بعد از زمان شروع باشد");

        Title = title.Trim();
        Description = description?.Trim() ?? string.Empty;
        Type = type;
        BranchId = branchId;
        StartDateTimeUtc = startUtc;
        EndDateTimeUtc = endUtc;
        Capacity = capacity;
        TicketPrice = ticketPrice;
        InstructorNames = instructorNames?.Trim();
        LocationDetails = locationDetails?.Trim();
        if (status.HasValue) Status = status.Value;
        UpdatedAtUtc = DateTime.UtcNow;
        return true;
    }

    public Result<EventRegistration> RegisterAttendee(
        Guid? attendeePersonId,
        string attendeeName,
        string attendeePhone,
        Money amountPaid,
        string? trackingNumber = null)
    {
        if (Status != EventStatus.Published)
            return Error.Conflict("event.registration_closed", "ثبت‌نام برای این رویداد در دسترس نیست");
        if (RemainingCapacity <= 0)
            return Error.Conflict("event.capacity_full", "ظرفیت این کارگاه/رویداد تکمیل شده است");
        if (string.IsNullOrWhiteSpace(attendeeName))
            return Error.Validation("event.attendee_name_empty", "نام شرکت‌کننده الزامی است");

        RegisteredCount++;
        if (RegisteredCount >= Capacity)
        {
            Status = EventStatus.RegistrationClosed;
        }

        var tracking = string.IsNullOrWhiteSpace(trackingNumber)
            ? $"EVT-TRK-{Guid.NewGuid():N}"[..12].ToUpperInvariant()
            : trackingNumber.Trim();

        var registration = new EventRegistration(
            TenantId,
            Id,
            attendeePersonId,
            attendeeName.Trim(),
            attendeePhone.Trim(),
            amountPaid,
            tracking);

        _registrations.Add(registration);
        UpdatedAtUtc = DateTime.UtcNow;
        return registration;
    }

    public void CloseRegistration()
    {
        Status = EventStatus.RegistrationClosed;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Cancel()
    {
        Status = EventStatus.Cancelled;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SoftDelete()
    {
        DeletedAtUtc = DateTime.UtcNow;
        Status = EventStatus.Cancelled;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class EventRegistration : Entity<Guid>
{
    public Guid EventId { get; private set; }
    public Guid? AttendeePersonId { get; private set; }
    public string AttendeeName { get; private set; } = string.Empty;
    public string AttendeePhone { get; private set; } = string.Empty;
    public Money TicketPricePaid { get; private set; } = Money.Zero;
    public string TrackingNumber { get; private set; } = string.Empty;
    public DateTime RegisteredAtUtc { get; private set; }
    public bool IsAttended { get; private set; } = false;

    internal EventRegistration() { }

    internal EventRegistration(
        Guid tenantId,
        Guid eventId,
        Guid? attendeePersonId,
        string attendeeName,
        string attendeePhone,
        Money ticketPricePaid,
        string trackingNumber)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        EventId = eventId;
        AttendeePersonId = attendeePersonId;
        AttendeeName = attendeeName;
        AttendeePhone = attendeePhone;
        TicketPricePaid = ticketPricePaid;
        TrackingNumber = trackingNumber;
        RegisteredAtUtc = DateTime.UtcNow;
        IsAttended = false;
        CreatedAtUtc = DateTime.UtcNow;
    }

    public void MarkAttended()
    {
        IsAttended = true;
    }
}
