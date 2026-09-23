using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum CourseStatus
{
    Active = 1,
    Inactive = 2,
    Archived = 3
}

public enum DifficultyLevel
{
    Beginner = 1,
    Intermediate = 2,
    Advanced = 3,
    Professional = 4
}

public enum TermStatus
{
    Upcoming = 1,
    RegistrationOpen = 2,
    Active = 3,
    Completed = 4,
    Closed = 5
}

public enum ClassGroupStatus
{
    Planned = 1,
    Enrolling = 2,
    Ongoing = 3,
    Completed = 4,
    Cancelled = 5
}

public enum ClassType
{
    Group = 1,
    SemiPrivate = 2,
    Private = 3
}

public enum GenderPolicy
{
    CoEd = 1,      // مختلط
    BoysOnly = 2,  // فقط پسران
    GirlsOnly = 3  // فقط دختران
}

public enum DeliveryMode
{
    InPerson = 1,  // حضوری
    Hybrid = 2     // ترکیبی
}

public sealed class CourseCategory : AggregateRoot<Guid>
{
    public Guid? DepartmentId { get; private set; }
    public Guid? ParentCategoryId { get; private set; }
    public string Name { get; private set; } = string.Empty;
    public string Slug { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public string? IconName { get; private set; }
    public int DisplayOrder { get; private set; } = 0;
    public bool IsActive { get; private set; } = true;

    private CourseCategory() { }

    public static Result<CourseCategory> Create(
        Guid tenantId,
        string name,
        string slug,
        string? description = null,
        string? iconName = null,
        int displayOrder = 0,
        Guid? departmentId = null,
        Guid? parentCategoryId = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("category.name_empty", "نام دسته‌بندی الزامی است");
        if (string.IsNullOrWhiteSpace(slug))
            return Error.Validation("category.slug_empty", "شناسه یکتای دسته‌بندی (slug) الزامی است");

        return new CourseCategory
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            DepartmentId = departmentId == Guid.Empty ? null : departmentId,
            ParentCategoryId = parentCategoryId == Guid.Empty ? null : parentCategoryId,
            Name = name.Trim(),
            Slug = slug.Trim().ToLowerInvariant(),
            Description = description?.Trim(),
            IconName = iconName?.Trim(),
            DisplayOrder = displayOrder,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string name,
        string slug,
        string? description,
        string? iconName,
        int displayOrder,
        Guid? departmentId = null,
        Guid? parentCategoryId = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("category.name_empty", "نام دسته‌بندی الزامی است");
        if (string.IsNullOrWhiteSpace(slug))
            return Error.Validation("category.slug_empty", "شناسه یکتای دسته‌بندی (slug) الزامی است");

        DepartmentId = departmentId == Guid.Empty ? null : departmentId;
        ParentCategoryId = parentCategoryId == Guid.Empty ? null : parentCategoryId;
        Name = name.Trim();
        Slug = slug.Trim().ToLowerInvariant();
        Description = description?.Trim();
        IconName = iconName?.Trim();
        DisplayOrder = displayOrder;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Term : AggregateRoot<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string? Code { get; private set; }
    public DateOnly StartsOn { get; private set; }
    public DateOnly EndsOn { get; private set; }
    public DateOnly? RegistrationStartsOn { get; private set; }
    public DateOnly? RegistrationEndsOn { get; private set; }
    public TermStatus Status { get; private set; } = TermStatus.Upcoming;
    public bool IsActive { get; private set; } = true;

    private Term() { }

    public static Result<Term> Create(
        Guid tenantId,
        string name,
        DateOnly startsOn,
        DateOnly endsOn,
        string? code = null,
        DateOnly? registrationStartsOn = null,
        DateOnly? registrationEndsOn = null,
        TermStatus status = TermStatus.Upcoming)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("term.name_empty", "نام ترم الزامی است");
        if (endsOn <= startsOn)
            return Error.Validation("term.invalid_range", "تاریخ پایان ترم باید بعد از تاریخ شروع باشد");
        if (registrationStartsOn.HasValue && registrationEndsOn.HasValue && registrationEndsOn.Value < registrationStartsOn.Value)
            return Error.Validation("term.invalid_registration_range", "تاریخ پایان ثبت‌نام باید مساوی یا بعد از تاریخ شروع ثبت‌نام باشد");

        return new Term
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Name = name.Trim(),
            Code = string.IsNullOrWhiteSpace(code) ? null : code.Trim().ToUpperInvariant(),
            StartsOn = startsOn,
            EndsOn = endsOn,
            RegistrationStartsOn = registrationStartsOn,
            RegistrationEndsOn = registrationEndsOn,
            Status = status,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string name,
        DateOnly startsOn,
        DateOnly endsOn,
        string? code = null,
        DateOnly? registrationStartsOn = null,
        DateOnly? registrationEndsOn = null,
        TermStatus? status = null,
        bool? isActive = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("term.name_empty", "نام ترم الزامی است");
        if (endsOn <= startsOn)
            return Error.Validation("term.invalid_range", "تاریخ پایان ترم باید بعد از تاریخ شروع باشد");
        if (registrationStartsOn.HasValue && registrationEndsOn.HasValue && registrationEndsOn.Value < registrationStartsOn.Value)
            return Error.Validation("term.invalid_registration_range", "تاریخ پایان ثبت‌نام باید مساوی یا بعد از تاریخ شروع ثبت‌نام باشد");

        Name = name.Trim();
        Code = string.IsNullOrWhiteSpace(code) ? null : code.Trim().ToUpperInvariant();
        StartsOn = startsOn;
        EndsOn = endsOn;
        RegistrationStartsOn = registrationStartsOn;
        RegistrationEndsOn = registrationEndsOn;
        if (status.HasValue) Status = status.Value;
        if (isActive.HasValue) IsActive = isActive.Value;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Holiday : AggregateRoot<Guid>
{
    public DateOnly Date { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public bool IsOfficial { get; private set; } = true;
    public Guid? BranchId { get; private set; }

    private Holiday() { }

    public static Result<Holiday> Create(Guid tenantId, DateOnly date, string title, bool isOfficial = true, Guid? branchId = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("holiday.title_empty", "عنوان تعطیلی الزامی است");

        return new Holiday
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Date = date,
            Title = title.Trim(),
            IsOfficial = isOfficial,
            BranchId = branchId,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class Course : AggregateRoot<Guid>
{
    public Guid? DepartmentId { get; private set; }
    public Guid? CategoryId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public string? Syllabus { get; private set; }
    public DifficultyLevel DifficultyLevel { get; private set; } = DifficultyLevel.Beginner;
    public int? MinAge { get; private set; }
    public int? MaxAge { get; private set; }
    public int DefaultDurationMinutes { get; private set; } = 90;
    public int DefaultSessionsCount { get; private set; } = 12;
    public int Capacity { get; private set; } = 12;
    public bool AllowOnlineRegistration { get; private set; } = true;
    public bool AllowInstallment { get; private set; } = true;
    public bool AllowDiscount { get; private set; } = true;
    public bool RequirePlacement { get; private set; } = false;
    public bool RequireApproval { get; private set; } = false;
    public bool CertificateEnabled { get; private set; } = true;
    public CourseStatus Status { get; private set; } = CourseStatus.Active;

    private readonly List<CourseLevel> _levels = new();
    public IReadOnlyCollection<CourseLevel> Levels => _levels.AsReadOnly();

    private readonly List<CoursePrerequisite> _prerequisites = new();
    public IReadOnlyCollection<CoursePrerequisite> Prerequisites => _prerequisites.AsReadOnly();

    private Course() { }

    public static Result<Course> Create(
        Guid tenantId,
        string title,
        string code,
        Guid? categoryId = null,
        string? description = null,
        string? syllabus = null,
        int defaultDurationMinutes = 90,
        int defaultSessionsCount = 12,
        bool certificateEnabled = true,
        Guid? departmentId = null,
        DifficultyLevel difficultyLevel = DifficultyLevel.Beginner,
        int? minAge = null,
        int? maxAge = null,
        bool allowOnlineRegistration = true,
        bool allowInstallment = true,
        bool allowDiscount = true,
        bool requirePlacement = false,
        bool requireApproval = false,
        int capacity = 12)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("course.title_empty", "عنوان دوره الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("course.code_empty", "کد دوره الزامی است");

        if (defaultDurationMinutes <= 0)
            return Error.Validation("course.invalid_duration", "مدت زمان جلسه باید بزرگتر از صفر باشد");
        if (defaultSessionsCount <= 0)
            return Error.Validation("course.invalid_sessions_count", "تعداد جلسات دوره باید بزرگتر از صفر باشد");
        if (capacity <= 0)
            return Error.Validation("course.invalid_capacity", "ظرفیت استاندارد دوره باید بزرگتر از صفر باشد");
        if (minAge.HasValue && maxAge.HasValue && maxAge.Value < minAge.Value)
            return Error.Validation("course.invalid_age_range", "حداقل سن نمی‌تواند از حداکثر سن بیشتر باشد");

        return new Course
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            DepartmentId = departmentId == Guid.Empty ? null : departmentId,
            CategoryId = categoryId == Guid.Empty ? null : categoryId,
            Title = title.Trim(),
            Code = code.Trim().ToUpperInvariant(),
            Description = description?.Trim(),
            Syllabus = syllabus?.Trim(),
            DifficultyLevel = difficultyLevel,
            MinAge = minAge,
            MaxAge = maxAge,
            DefaultDurationMinutes = defaultDurationMinutes,
            DefaultSessionsCount = defaultSessionsCount,
            Capacity = capacity,
            AllowOnlineRegistration = allowOnlineRegistration,
            AllowInstallment = allowInstallment,
            AllowDiscount = allowDiscount,
            RequirePlacement = requirePlacement,
            RequireApproval = requireApproval,
            CertificateEnabled = certificateEnabled,
            Status = CourseStatus.Active,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string title,
        string code,
        Guid? categoryId,
        string? description,
        string? syllabus,
        int defaultDurationMinutes,
        int defaultSessionsCount,
        bool certificateEnabled,
        Guid? departmentId = null,
        DifficultyLevel difficultyLevel = DifficultyLevel.Beginner,
        int? minAge = null,
        int? maxAge = null,
        bool allowOnlineRegistration = true,
        bool allowInstallment = true,
        bool allowDiscount = true,
        bool requirePlacement = false,
        bool requireApproval = false,
        int? capacity = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("course.title_empty", "عنوان دوره الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("course.code_empty", "کد دوره الزامی است");
        if (capacity.HasValue && capacity.Value <= 0)
            return Error.Validation("course.invalid_capacity", "ظرفیت استاندارد دوره باید بزرگتر از صفر باشد");
        if (minAge.HasValue && maxAge.HasValue && maxAge.Value < minAge.Value)
            return Error.Validation("course.invalid_age_range", "حداقل سن نمی‌تواند از حداکثر سن بیشتر باشد");

        Title = title.Trim();
        Code = code.Trim().ToUpperInvariant();
        CategoryId = categoryId == Guid.Empty ? null : categoryId;
        DepartmentId = departmentId == Guid.Empty ? null : departmentId;
        Description = description?.Trim();
        Syllabus = syllabus?.Trim();
        DifficultyLevel = difficultyLevel;
        MinAge = minAge;
        MaxAge = maxAge;
        DefaultDurationMinutes = defaultDurationMinutes;
        DefaultSessionsCount = defaultSessionsCount;
        if (capacity.HasValue)
            Capacity = capacity.Value;
        AllowOnlineRegistration = allowOnlineRegistration;
        AllowInstallment = allowInstallment;
        AllowDiscount = allowDiscount;
        RequirePlacement = requirePlacement;
        RequireApproval = requireApproval;
        CertificateEnabled = certificateEnabled;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result<CourseLevel> AddLevel(
        string title,
        string code,
        int levelOrder,
        int sessionsCount,
        Money tuition,
        int minAge = 0,
        int maxAge = 99,
        int durationMinutes = 90)
    {
        var levelResult = CourseLevel.Create(TenantId, Id, title, code, levelOrder, sessionsCount, tuition, minAge, maxAge, durationMinutes);
        if (levelResult.IsFailure)
            return levelResult.Error;

        _levels.Add(levelResult.Value);
        return levelResult.Value;
    }

    public Result<CoursePrerequisite> AddPrerequisite(Guid prerequisiteCourseId, Guid? prerequisiteLevelId = null, bool isMandatory = true)
    {
        if (prerequisiteCourseId == Id)
            return Error.Validation("course.self_prerequisite", "یک دوره نمی‌تواند پیش‌نیاز خودش باشد");

        if (_prerequisites.Any(p => p.PrerequisiteCourseId == prerequisiteCourseId && p.PrerequisiteLevelId == prerequisiteLevelId))
            return Error.Conflict("course.prerequisite_exists", "این پیش‌نیاز قبلاً برای دوره ثبت شده است");

        var prereq = new CoursePrerequisite(TenantId, Id, prerequisiteCourseId, prerequisiteLevelId, isMandatory);
        _prerequisites.Add(prereq);
        return prereq;
    }

    public void RemovePrerequisite(Guid prerequisiteId)
    {
        _prerequisites.RemoveAll(p => p.Id == prerequisiteId);
    }

    public void SetStatus(CourseStatus status)
    {
        Status = status;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class CourseLevel : Entity<Guid>
{
    public Guid CourseId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public int LevelOrder { get; private set; } = 1;
    public int SessionsCount { get; private set; }
    public int DurationMinutes { get; private set; } = 90;
    public Money Tuition { get; private set; }
    public int MinAgeYears { get; private set; }
    public int MaxAgeYears { get; private set; }
    public bool IsActive { get; private set; } = true;

    internal CourseLevel() { }

    internal CourseLevel(
        Guid tenantId,
        Guid courseId,
        string title,
        string code,
        int levelOrder,
        int sessionsCount,
        Money tuition,
        int minAge,
        int maxAge,
        int durationMinutes)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        CourseId = courseId;
        Title = title.Trim();
        Code = code.Trim().ToUpperInvariant();
        LevelOrder = levelOrder;
        SessionsCount = sessionsCount;
        Tuition = tuition;
        MinAgeYears = minAge;
        MaxAgeYears = maxAge;
        DurationMinutes = durationMinutes;
        IsActive = true;
        CreatedAtUtc = DateTime.UtcNow;
    }

    public static Result<CourseLevel> Create(
        Guid tenantId,
        Guid courseId,
        string title,
        string code,
        int levelOrder,
        int sessionsCount,
        Money tuition,
        int minAge = 0,
        int maxAge = 99,
        int durationMinutes = 90)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("course_level.title_empty", "عنوان سطح دوره الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("course_level.code_empty", "کد سطح دوره الزامی است");
        if (sessionsCount <= 0)
            return Error.Validation("course_level.invalid_sessions", "تعداد جلسات سطح باید بزرگتر از صفر باشد");
        if (minAge < 0 || maxAge < minAge)
            return Error.Validation("course_level.invalid_age_range", "بازه سنی نامعتبر است (حداقل سن نمی‌تواند از حداکثر سن بیشتر باشد)");

        return new CourseLevel(tenantId, courseId, title, code, levelOrder, sessionsCount, tuition, minAge, maxAge, durationMinutes);
    }

    public Result Update(
        string title,
        string code,
        int levelOrder,
        int sessionsCount,
        Money tuition,
        int minAge,
        int maxAge,
        int durationMinutes)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("course_level.title_empty", "عنوان سطح دوره الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("course_level.code_empty", "کد سطح دوره الزامی است");
        if (sessionsCount <= 0)
            return Error.Validation("course_level.invalid_sessions", "تعداد جلسات سطح باید بزرگتر از صفر باشد");
        if (minAge < 0 || maxAge < minAge)
            return Error.Validation("course_level.invalid_age_range", "بازه سنی نامعتبر است");

        Title = title.Trim();
        Code = code.Trim().ToUpperInvariant();
        LevelOrder = levelOrder;
        SessionsCount = sessionsCount;
        Tuition = tuition;
        MinAgeYears = minAge;
        MaxAgeYears = maxAge;
        DurationMinutes = durationMinutes;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class CoursePrerequisite : Entity<Guid>
{
    public Guid CourseId { get; private set; }
    public Guid PrerequisiteCourseId { get; private set; }
    public Guid? PrerequisiteLevelId { get; private set; }
    public bool IsMandatory { get; private set; } = true;

    internal CoursePrerequisite() { }

    internal CoursePrerequisite(Guid tenantId, Guid courseId, Guid prerequisiteCourseId, Guid? prerequisiteLevelId, bool isMandatory)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        CourseId = courseId;
        PrerequisiteCourseId = prerequisiteCourseId;
        PrerequisiteLevelId = prerequisiteLevelId;
        IsMandatory = isMandatory;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class CoursePackage : AggregateRoot<Guid>
{
    public Guid CourseLevelId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public int SessionCount { get; private set; }
    public int ValidityDays { get; private set; } = 120; // e.g. 4 Months
    public Money Price { get; private set; }
    public Money DiscountAmount { get; private set; } = Money.Zero;
    public bool IsActive { get; private set; } = true;

    private readonly List<PackageAddon> _addons = new();
    public IReadOnlyCollection<PackageAddon> Addons => _addons.AsReadOnly();

    private CoursePackage() { }

    public static Result<CoursePackage> Create(
        Guid tenantId,
        Guid courseLevelId,
        string title,
        int sessionCount,
        int validityDays,
        Money price,
        Money? discount = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("package.title_empty", "عنوان پکیج الزامی است");
        if (sessionCount <= 0)
            return Error.Validation("package.invalid_sessions", "تعداد جلسات پکیج باید بزرگتر از صفر باشد");
        if (validityDays <= 0)
            return Error.Validation("package.invalid_validity", "مدت اعتبار پکیج باید بزرگتر از صفر روز باشد");

        return new CoursePackage
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            CourseLevelId = courseLevelId,
            Title = title.Trim(),
            SessionCount = sessionCount,
            ValidityDays = validityDays,
            Price = price,
            DiscountAmount = discount ?? Money.Zero,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result<PackageAddon> AddAddon(string title, Money price, bool isMandatory = false, string? description = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("addon.title_empty", "عنوان اقلام جانبی الزامی است");

        var addon = new PackageAddon(TenantId, Id, title, price, isMandatory, description);
        _addons.Add(addon);
        return addon;
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class PackageAddon : Entity<Guid>
{
    public Guid CoursePackageId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public Money Price { get; private set; }
    public bool IsMandatory { get; private set; } = false;
    public string? Description { get; private set; }

    internal PackageAddon() { }

    internal PackageAddon(Guid tenantId, Guid packageId, string title, Money price, bool isMandatory, string? description)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        CoursePackageId = packageId;
        Title = title.Trim();
        Price = price;
        IsMandatory = isMandatory;
        Description = description?.Trim();
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class TeacherCourseQualification : Entity<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public Guid CourseId { get; private set; }
    public Guid? CourseLevelId { get; private set; }
    public bool IsLeadTeacher { get; private set; } = false;
    public DateTime ApprovedAtUtc { get; private set; }
    public string? Notes { get; private set; }

    internal TeacherCourseQualification() { }

    public static Result<TeacherCourseQualification> Create(
        Guid tenantId,
        Guid teacherPersonId,
        Guid courseId,
        Guid? courseLevelId = null,
        bool isLeadTeacher = false,
        string? notes = null)
    {
        if (teacherPersonId == Guid.Empty)
            return Error.Validation("qualification.teacher_empty", "شناسه استاد الزامی است");
        if (courseId == Guid.Empty)
            return Error.Validation("qualification.course_empty", "شناسه دوره الزامی است");

        return new TeacherCourseQualification
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            CourseId = courseId,
            CourseLevelId = courseLevelId,
            IsLeadTeacher = isLeadTeacher,
            Notes = notes?.Trim(),
            ApprovedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class ClassSchedulePattern : Entity<Guid>
{
    public Guid ClassGroupId { get; private set; }
    public DayOfWeek DayOfWeek { get; private set; }
    public TimeSpan StartTime { get; private set; }
    public TimeSpan EndTime { get; private set; }
    public Guid? RoomId { get; private set; }

    internal ClassSchedulePattern() { }

    public static Result<ClassSchedulePattern> Create(
        Guid tenantId,
        Guid classGroupId,
        DayOfWeek dayOfWeek,
        TimeSpan startTime,
        TimeSpan endTime,
        Guid? roomId = null)
    {
        if (endTime <= startTime)
            return Error.Validation("pattern.invalid_time", "زمان پایان کلاس باید بعد از زمان شروع باشد");

        return new ClassSchedulePattern
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ClassGroupId = classGroupId,
            DayOfWeek = dayOfWeek,
            StartTime = startTime,
            EndTime = endTime,
            RoomId = roomId,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class ClassGroup : AggregateRoot<Guid>
{
    public Guid BranchId { get; private set; }
    public Guid CourseLevelId { get; private set; }
    public Guid? CourseOfferingId { get; private set; }
    public Guid TeacherPersonId { get; private set; }
    public Guid? AssistantTeacherPersonId { get; private set; }
    public Guid? RoomId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public int MinCapacity { get; private set; } = 4;
    public int MaxCapacity { get; private set; } = 15;
    public ClassType ClassType { get; private set; } = ClassType.Group;
    public GenderPolicy GenderPolicy { get; private set; } = GenderPolicy.CoEd;
    public DeliveryMode DeliveryMode { get; private set; } = DeliveryMode.InPerson;
    public ClassGroupStatus Status { get; private set; } = ClassGroupStatus.Planned;
    public DateTime StartDateUtc { get; private set; }
    public DateTime? EndDateUtc { get; private set; }
    public int TotalPlannedSessions { get; private set; } = 12;
    public int DurationHours { get; private set; } = 36;
    public string? Syllabus { get; private set; }

    private readonly List<ClassSchedulePattern> _schedulePatterns = new();
    public IReadOnlyCollection<ClassSchedulePattern> SchedulePatterns => _schedulePatterns.AsReadOnly();

    private readonly List<ClassSession> _sessions = new();
    public IReadOnlyCollection<ClassSession> Sessions => _sessions.AsReadOnly();

    private ClassGroup() { }

    public static Result<ClassGroup> Create(
        Guid tenantId,
        Guid branchId,
        Guid courseLevelId,
        Guid teacherPersonId,
        string title,
        string code,
        int minCapacity,
        int maxCapacity,
        DateTime startDateUtc,
        Guid? roomId = null,
        ClassType classType = ClassType.Group,
        GenderPolicy genderPolicy = GenderPolicy.CoEd,
        DeliveryMode deliveryMode = DeliveryMode.InPerson,
        int totalPlannedSessions = 12,
        int durationHours = 36,
        string? syllabus = null,
        Guid? courseOfferingId = null,
        Guid? assistantTeacherPersonId = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("class.title_empty", "عنوان کلاس الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("class.code_empty", "کد کلاس الزامی است");
        if (minCapacity <= 0)
            return Error.Validation("class.invalid_min_capacity", "حداقل ظرفیت باید بزرگتر از صفر باشد");
        if (maxCapacity < minCapacity)
            return Error.Validation("class.invalid_max_capacity", "حداکثر ظرفیت نمی‌تواند کمتر از حداقل ظرفیت باشد");
        if (totalPlannedSessions <= 0)
            return Error.Validation("class.invalid_sessions", "تعداد جلسات برنامه‌ریزی‌شده باید بزرگتر از صفر باشد");

        return new ClassGroup
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            BranchId = branchId,
            CourseLevelId = courseLevelId,
            CourseOfferingId = courseOfferingId == Guid.Empty ? null : courseOfferingId,
            TeacherPersonId = teacherPersonId,
            AssistantTeacherPersonId = assistantTeacherPersonId == Guid.Empty ? null : assistantTeacherPersonId,
            RoomId = roomId,
            Title = title.Trim(),
            Code = code.Trim().ToUpperInvariant(),
            MinCapacity = minCapacity,
            MaxCapacity = maxCapacity,
            ClassType = classType,
            GenderPolicy = genderPolicy,
            DeliveryMode = deliveryMode,
            Status = ClassGroupStatus.Planned,
            StartDateUtc = startDateUtc,
            TotalPlannedSessions = totalPlannedSessions,
            DurationHours = durationHours > 0 ? durationHours : 36,
            Syllabus = syllabus?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result UpdateDetails(
        Guid teacherPersonId,
        string title,
        string code,
        int maxCapacity,
        DateTime startDateUtc,
        int durationHours,
        string? syllabus)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("class.title_empty", "عنوان کلاس الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("class.code_empty", "کد کلاس الزامی است");
        if (maxCapacity <= 0)
            return Error.Validation("class.invalid_max_capacity", "ظرفیت کلاس باید بزرگتر از صفر باشد");

        TeacherPersonId = teacherPersonId;
        Title = title.Trim();
        Code = code.Trim().ToUpperInvariant();
        MaxCapacity = maxCapacity;
        StartDateUtc = startDateUtc;
        DurationHours = durationHours > 0 ? durationHours : 36;
        Syllabus = syllabus?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result TransitionStatus(ClassGroupStatus targetStatus, string? reason = null)
    {
        if (Status == targetStatus)
            return Result.Success();

        var isValid = (Status, targetStatus) switch
        {
            (ClassGroupStatus.Planned, ClassGroupStatus.Enrolling) => true,
            (ClassGroupStatus.Planned, ClassGroupStatus.Cancelled) => true,
            (ClassGroupStatus.Enrolling, ClassGroupStatus.Ongoing) => true,
            (ClassGroupStatus.Enrolling, ClassGroupStatus.Cancelled) => true,
            (ClassGroupStatus.Ongoing, ClassGroupStatus.Completed) => true,
            (ClassGroupStatus.Ongoing, ClassGroupStatus.Cancelled) => true,
            _ => false
        };

        if (!isValid)
        {
            return Error.Conflict(
                "class.invalid_status_transition",
                $"امکان انتقال وضعیت کلاس از {Status} به {targetStatus} وجود ندارد.");
        }

        Status = targetStatus;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result<ClassSchedulePattern> AddSchedulePattern(DayOfWeek dayOfWeek, TimeSpan startTime, TimeSpan endTime, Guid? roomId = null)
    {
        var patternResult = ClassSchedulePattern.Create(TenantId, Id, dayOfWeek, startTime, endTime, roomId ?? RoomId);
        if (patternResult.IsFailure)
            return patternResult.Error;

        _schedulePatterns.Add(patternResult.Value);
        return patternResult.Value;
    }

    /// تبدیل الفهرس روز هفته ایرانی (0=شنبه، 1=یکشنبه، ...، 6=جمعه) به System.DayOfWeek
    public static DayOfWeek ToSystemDayOfWeek(int iranDayIndex)
    {
        return (DayOfWeek)((iranDayIndex + 6) % 7);
    }

    /// تبدیل System.DayOfWeek به الفهرس روز هفته ایرانی (0=شنبه، 1=یکشنبه، ...، 6=جمعه)
    public static int ToIranDayIndex(DayOfWeek dayOfWeek)
    {
        return ((int)dayOfWeek + 1) % 7;
    }

    /// جایگزینی کامل الگوهای زمانی هفتگی کلاس.
    /// الگوهای قبلی به‌صورت منطقی (soft delete) حذف و الگوهای جدید جایگزین می‌شوند.
    public Result ReplaceSchedulePatterns(
        IReadOnlyList<(int IranDayOfWeek, TimeSpan StartTime, TimeSpan EndTime, Guid? RoomId)> patterns)
    {
        if (patterns.Count == 0)
            return Error.Validation("class.no_patterns", "برای ذخیره زمان‌بندی، حداقل یک الگوی هفتگی باید تعریف شده باشد");

        foreach (var old in _schedulePatterns.ToList())
            old.SoftDelete(DateTime.UtcNow);

        foreach (var pattern in patterns)
        {
            var patternResult = ClassSchedulePattern.Create(
                TenantId,
                Id,
                ToSystemDayOfWeek(pattern.IranDayOfWeek),
                pattern.StartTime,
                pattern.EndTime,
                pattern.RoomId ?? RoomId);
            if (patternResult.IsFailure)
                return patternResult.Error;

            _schedulePatterns.Add(patternResult.Value);
        }

        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result<IReadOnlyList<ClassSession>> GenerateSessions(
        DateTime startDateUtc,
        int totalSessions,
        IReadOnlyCollection<DateTime>? holidaysUtc = null)
    {
        if (_schedulePatterns.Count == 0)
            return Error.Validation("class.no_patterns", "برای تولید جلسات، حداقل یک الگوی هفتگی باید تعریف شده باشد");

        if (totalSessions <= 0)
            return Error.Validation("class.invalid_total_sessions", "تعداد جلسات برای تولید باید بزرگتر از صفر باشد");

        var holidayDates = holidaysUtc?.Select(h => h.Date).ToHashSet() ?? new HashSet<DateTime>();
        var generated = new List<ClassSession>();
        var currentDate = startDateUtc.Date;
        var sessionNumber = _sessions.Count + 1;

        // Sort patterns by day of week
        var patterns = _schedulePatterns.OrderBy(p => (int)p.DayOfWeek).ToList();

        while (generated.Count < totalSessions)
        {
            var matchingPattern = patterns.FirstOrDefault(p => p.DayOfWeek == currentDate.DayOfWeek);
            if (matchingPattern != null && !holidayDates.Contains(currentDate))
            {
                var sessionStart = currentDate.Add(matchingPattern.StartTime);
                var sessionEnd = currentDate.Add(matchingPattern.EndTime);

                var sessionResult = ClassSession.Create(
                    TenantId,
                    Id,
                    sessionNumber++,
                    sessionStart,
                    sessionEnd,
                    TeacherPersonId,
                    matchingPattern.RoomId);

                if (sessionResult.IsSuccess)
                {
                    _sessions.Add(sessionResult.Value);
                    generated.Add(sessionResult.Value);
                }
            }

            currentDate = currentDate.AddDays(1);
        }

        EndDateUtc = generated.LastOrDefault()?.ScheduledEndUtc;
        UpdatedAtUtc = DateTime.UtcNow;

        return generated.AsReadOnly();
    }
}
