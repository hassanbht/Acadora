using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum PlacementTestStatus
{
    Scheduled = 1,
    Completed = 2,
    Cancelled = 3
}

public enum EnrollmentType
{
    FullCourse = 1,
    Package = 2,
    SessionBySession = 3
}

public enum EnrollmentStatus
{
    PendingPayment = 1,
    Confirmed = 2,
    Waitlisted = 3,
    Cancelled = 4,
    Transferred = 5,
    Dropped = 6,
    Completed = 7
}

public sealed class PlacementTest : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid CourseId { get; private set; }
    public Guid AssessorTeacherPersonId { get; private set; }
    public DateTime TestDateUtc { get; private set; }
    public Guid? RecommendedCourseLevelId { get; private set; }
    public decimal? Score { get; private set; }
    public string? AssessorNotes { get; private set; }
    public PlacementTestStatus Status { get; private set; } = PlacementTestStatus.Scheduled;
    public Money Fee { get; private set; } = Money.Zero;
    public string? CancellationReason { get; private set; }

    private PlacementTest() { }

    public static Result<PlacementTest> Create(
        Guid tenantId,
        Guid studentPersonId,
        Guid courseId,
        Guid assessorTeacherPersonId,
        DateTime testDateUtc,
        Money? fee = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("placement.student_empty", "شناسه هنرجو الزامی است");
        if (courseId == Guid.Empty)
            return Error.Validation("placement.course_empty", "شناسه دوره الزامی است");
        if (assessorTeacherPersonId == Guid.Empty)
            return Error.Validation("placement.assessor_empty", "شناسه استاد ارزیاب الزامی است");

        return new PlacementTest
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            CourseId = courseId,
            AssessorTeacherPersonId = assessorTeacherPersonId,
            TestDateUtc = testDateUtc,
            Fee = fee ?? Money.Zero,
            Status = PlacementTestStatus.Scheduled,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Complete(Guid recommendedLevelId, decimal score, string? notes = null)
    {
        if (Status == PlacementTestStatus.Cancelled)
            return Error.Conflict("placement.already_cancelled", "جلسه تعیین سطح لغو شده است");

        if (recommendedLevelId == Guid.Empty)
            return Error.Validation("placement.level_empty", "سطح پیشنهادی الزامی است");

        if (score is < 0 or > 100)
            return Error.Validation("placement.invalid_score", "نمره آزمون باید بین ۰ تا ۱۰۰ باشد");

        RecommendedCourseLevelId = recommendedLevelId;
        Score = score;
        AssessorNotes = notes?.Trim();
        Status = PlacementTestStatus.Completed;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Cancel(string reason)
    {
        if (Status == PlacementTestStatus.Completed)
            return Error.Conflict("placement.already_completed", "جلسه تعیین سطح قبلاً تکمیل شده است");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("placement.reason_empty", "ثبت دلیل لغو الزامی است");

        Status = PlacementTestStatus.Cancelled;
        CancellationReason = reason.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}

public sealed class Enrollment : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public EnrollmentType EnrollmentType { get; private set; } = EnrollmentType.FullCourse;
    public Guid? CoursePackageId { get; private set; }
    public DateTime EnrolledAtUtc { get; private set; }
    public EnrollmentStatus Status { get; private set; } = EnrollmentStatus.PendingPayment;
    public int TotalSessionsAllocated { get; private set; }
    public Money DiscountApplied { get; private set; } = Money.Zero;
    public Money FinalTuitionAmount { get; private set; }
    public int? WaitlistPosition { get; private set; }
    public string? DropReason { get; private set; }
    public DateTime? DroppedAtUtc { get; private set; }
    /// <summary>
    /// Phase 3: the Registration this enrollment was created from (null for legacy rows). Enrollment → Registration →
    /// Invoice is the commercial trace; at most one enrollment per registration (unique index).
    /// </summary>
    public Guid? RegistrationId { get; private set; }

    private Enrollment() { }

    /// <summary>
    /// Phase 3: the only way the registration flow creates an enrollment — when its Registration becomes Approved.
    /// The enrollment is confirmed participation; the price is the registration's server-calculated snapshot.
    /// </summary>
    public static Result<Enrollment> CreateFromApprovedRegistration(
        Guid tenantId,
        Guid registrationId,
        Guid studentPersonId,
        Guid classGroupId,
        Money finalAmount,
        Money discount,
        int totalSessions,
        DateTime utcNow)
    {
        if (registrationId == Guid.Empty)
            return Error.Validation("enrollment.registration_empty", "شناسه درخواست ثبت‌نام الزامی است");
        var created = Create(tenantId, studentPersonId, classGroupId, EnrollmentType.FullCourse, finalAmount, totalSessions, discount);
        if (created.IsFailure) return created.Error;
        var enrollment = created.Value;
        enrollment.RegistrationId = registrationId;
        enrollment.Status = EnrollmentStatus.Confirmed;
        enrollment.EnrolledAtUtc = utcNow;
        enrollment.CreatedAtUtc = utcNow;
        return enrollment;
    }

    public static Result<Enrollment> Create(
        Guid tenantId,
        Guid studentPersonId,
        Guid classGroupId,
        EnrollmentType type,
        Money finalTuition,
        int totalSessions,
        Money? discount = null,
        Guid? packageId = null,
        bool isWaitlisted = false,
        int? waitlistPosition = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("enrollment.student_empty", "شناسه هنرجو الزامی است");
        if (classGroupId == Guid.Empty)
            return Error.Validation("enrollment.class_empty", "شناسه کلاس الزامی است");
        if (totalSessions <= 0)
            return Error.Validation("enrollment.invalid_sessions", "تعداد جلسات اختصاص‌یافته باید بیشتر از صفر باشد");

        var status = isWaitlisted ? EnrollmentStatus.Waitlisted : EnrollmentStatus.PendingPayment;

        return new Enrollment
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            ClassGroupId = classGroupId,
            EnrollmentType = type,
            CoursePackageId = packageId,
            EnrolledAtUtc = DateTime.UtcNow,
            Status = status,
            TotalSessionsAllocated = totalSessions,
            FinalTuitionAmount = finalTuition,
            DiscountApplied = discount ?? Money.Zero,
            WaitlistPosition = isWaitlisted ? waitlistPosition : null,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Confirm()
    {
        if (Status is EnrollmentStatus.Cancelled or EnrollmentStatus.Dropped or EnrollmentStatus.Transferred)
            return Error.Conflict("enrollment.invalid_state", $"ثبت‌نام در وضعیت {Status} قابل تأیید نیست");

        Status = EnrollmentStatus.Confirmed;
        WaitlistPosition = null;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result PromoteFromWaitlist()
    {
        if (Status != EnrollmentStatus.Waitlisted)
            return Error.Conflict("enrollment.not_waitlisted", "تنها هنرجویان حاضر در لیست انتظار قابل ارتقا هستند");

        Status = EnrollmentStatus.PendingPayment;
        WaitlistPosition = null;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Drop(string reason, DateTime droppedAtUtc)
    {
        if (Status is EnrollmentStatus.Cancelled or EnrollmentStatus.Dropped or EnrollmentStatus.Transferred)
            return Error.Conflict("enrollment.already_closed", $"ثبت‌نام قبلاً بسته یا انصراف داده شده است ({Status})");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("enrollment.drop_reason_empty", "ثبت دلیل انصراف الزامی است");

        Status = EnrollmentStatus.Dropped;
        DropReason = reason.Trim();
        DroppedAtUtc = droppedAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result MarkTransferred()
    {
        if (Status is EnrollmentStatus.Cancelled or EnrollmentStatus.Dropped or EnrollmentStatus.Transferred)
            return Error.Conflict("enrollment.invalid_state", "امکان انتقال برای ثبت‌نام بسته شده وجود ندارد");

        Status = EnrollmentStatus.Transferred;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}

public sealed class ClassTransfer : AggregateRoot<Guid>
{
    public Guid EnrollmentId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public Guid FromClassGroupId { get; private set; }
    public Guid ToClassGroupId { get; private set; }
    public DateTime TransferDateUtc { get; private set; }
    public int SessionsAttendedCount { get; private set; }
    public Money TuitionDifference { get; private set; }
    public string? Reason { get; private set; }

    private ClassTransfer() { }

    public static Result<ClassTransfer> Create(
        Guid tenantId,
        Guid enrollmentId,
        Guid studentPersonId,
        Guid fromClassGroupId,
        Guid toClassGroupId,
        int sessionsAttended,
        Money tuitionDifference,
        string? reason = null)
    {
        if (fromClassGroupId == toClassGroupId)
            return Error.Validation("transfer.same_class", "کلاس مبدا و مقصد نمی‌توانند یکسان باشند");

        return new ClassTransfer
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            EnrollmentId = enrollmentId,
            StudentPersonId = studentPersonId,
            FromClassGroupId = fromClassGroupId,
            ToClassGroupId = toClassGroupId,
            TransferDateUtc = DateTime.UtcNow,
            SessionsAttendedCount = sessionsAttended,
            TuitionDifference = tuitionDifference,
            Reason = reason?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
