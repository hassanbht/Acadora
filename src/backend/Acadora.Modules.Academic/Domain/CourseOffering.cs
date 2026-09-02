using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

/// <summary>
/// Represents a commercial and academic offering of a Course in a specific Branch and Academic Term.
/// Defined in Module 07 of Data & Form Specification.
/// </summary>
public sealed class CourseOffering : AggregateRoot<Guid>
{
    public Guid CourseId { get; private set; }
    public Guid BranchId { get; private set; }
    public Guid? AcademicTermId { get; private set; }
    public DateTime? StartDateUtc { get; private set; }
    public DateTime? EndDateUtc { get; private set; }
    public int SessionCount { get; private set; } = 12;
    public int SessionDurationMinutes { get; private set; } = 90;
    public int Capacity { get; private set; } = 15;
    public Money BasePrice { get; private set; } = Money.Zero;
    public Money RegistrationFee { get; private set; } = Money.Zero;
    public Money MaterialFee { get; private set; } = Money.Zero;
    public Money TotalBasePrice => BasePrice + RegistrationFee + MaterialFee;
    public bool IsActive { get; private set; } = true;
    public string? Notes { get; private set; }

    private CourseOffering() { }

    public static Result<CourseOffering> Create(
        Guid tenantId,
        Guid courseId,
        Guid branchId,
        Guid? academicTermId = null,
        DateTime? startDateUtc = null,
        DateTime? endDateUtc = null,
        int sessionCount = 12,
        int sessionDurationMinutes = 90,
        int capacity = 15,
        Money? basePrice = null,
        Money? registrationFee = null,
        Money? materialFee = null,
        string? notes = null,
        bool isActive = true)
    {
        if (courseId == Guid.Empty)
            return Error.Validation("offering.course_empty", "شناسه دوره الزامی است");
        if (branchId == Guid.Empty)
            return Error.Validation("offering.branch_empty", "شناسه شعبه الزامی است");
        if (sessionCount <= 0)
            return Error.Validation("offering.invalid_sessions", "تعداد جلسات ارائه باید بزرگتر از صفر باشد");
        if (sessionDurationMinutes <= 0)
            return Error.Validation("offering.invalid_duration", "مدت هر جلسه باید بزرگتر از صفر دقیقه باشد");
        if (capacity <= 0)
            return Error.Validation("offering.invalid_capacity", "ظرفیت ارائه باید بزرگتر از صفر باشد");
        if (startDateUtc.HasValue && endDateUtc.HasValue && endDateUtc.Value <= startDateUtc.Value)
            return Error.Validation("offering.invalid_date_range", "تاریخ پایان دوره باید پس از تاریخ شروع باشد");

        return new CourseOffering
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            CourseId = courseId,
            BranchId = branchId,
            AcademicTermId = academicTermId == Guid.Empty ? null : academicTermId,
            StartDateUtc = startDateUtc,
            EndDateUtc = endDateUtc,
            SessionCount = sessionCount,
            SessionDurationMinutes = sessionDurationMinutes,
            Capacity = capacity,
            BasePrice = basePrice ?? Money.Zero,
            RegistrationFee = registrationFee ?? Money.Zero,
            MaterialFee = materialFee ?? Money.Zero,
            Notes = notes?.Trim(),
            IsActive = isActive,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        Guid? academicTermId,
        DateTime? startDateUtc,
        DateTime? endDateUtc,
        int sessionCount,
        int sessionDurationMinutes,
        int capacity,
        Money basePrice,
        Money registrationFee,
        Money materialFee,
        string? notes,
        bool? isActive = null)
    {
        if (sessionCount <= 0)
            return Error.Validation("offering.invalid_sessions", "تعداد جلسات ارائه باید بزرگتر از صفر باشد");
        if (sessionDurationMinutes <= 0)
            return Error.Validation("offering.invalid_duration", "مدت هر جلسه باید بزرگتر از صفر دقیقه باشد");
        if (capacity <= 0)
            return Error.Validation("offering.invalid_capacity", "ظرفیت ارائه باید بزرگتر از صفر باشد");
        if (startDateUtc.HasValue && endDateUtc.HasValue && endDateUtc.Value <= startDateUtc.Value)
            return Error.Validation("offering.invalid_date_range", "تاریخ پایان دوره باید پس از تاریخ شروع باشد");

        AcademicTermId = academicTermId == Guid.Empty ? null : academicTermId;
        StartDateUtc = startDateUtc;
        EndDateUtc = endDateUtc;
        SessionCount = sessionCount;
        SessionDurationMinutes = sessionDurationMinutes;
        Capacity = capacity;
        BasePrice = basePrice;
        RegistrationFee = registrationFee;
        MaterialFee = materialFee;
        Notes = notes?.Trim();
        if (isActive.HasValue)
        {
            IsActive = isActive.Value;
        }
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
