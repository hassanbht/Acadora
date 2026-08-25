using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed class Course : AggregateRoot<Guid>
{
    public string Title { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public string Category { get; private set; } = "General";
    public bool IsActive { get; private set; } = true;

    private readonly List<CourseLevel> _levels = new();
    public IReadOnlyCollection<CourseLevel> Levels => _levels.AsReadOnly();

    private Course() { }

    public static Result<Course> Create(Guid tenantId, string title, string category = "General", string? description = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("course.title_empty", "عنوان دوره الزامی است");

        return new Course
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            Category = category,
            Description = description,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public CourseLevel AddLevel(string title, int sessionsCount, Money tuition, int minAge = 0, int maxAge = 99)
    {
        var level = new CourseLevel(TenantId, Id, title, sessionsCount, tuition, minAge, maxAge);
        _levels.Add(level);
        return level;
    }
}

public sealed class CourseLevel : Entity<Guid>
{
    public Guid CourseId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public int SessionsCount { get; private set; }
    public Money Tuition { get; private set; }
    public int MinAgeYears { get; private set; }
    public int MaxAgeYears { get; private set; }

    internal CourseLevel() { }

    internal CourseLevel(Guid tenantId, Guid courseId, string title, int sessionsCount, Money tuition, int minAge, int maxAge)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        CourseId = courseId;
        Title = title;
        SessionsCount = sessionsCount;
        Tuition = tuition;
        MinAgeYears = minAge;
        MaxAgeYears = maxAge;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class ClassGroup : AggregateRoot<Guid>
{
    public Guid BranchId { get; private set; }
    public Guid CourseLevelId { get; private set; }
    public Guid TeacherPersonId { get; private set; }
    public string Code { get; private set; } = string.Empty;
    public string? RoomName { get; private set; }
    public int Capacity { get; private set; }
    public DateTime StartDateUtc { get; private set; }
    public DateTime? EndDateUtc { get; private set; }
    public bool IsActive { get; private set; } = true;

    private readonly List<ClassSession> _sessions = new();
    public IReadOnlyCollection<ClassSession> Sessions => _sessions.AsReadOnly();

    private ClassGroup() { }

    public static Result<ClassGroup> Create(
        Guid tenantId,
        Guid branchId,
        Guid courseLevelId,
        Guid teacherPersonId,
        string code,
        int capacity,
        DateTime startDateUtc,
        string? roomName = null)
    {
        if (capacity <= 0)
            return Error.Validation("class.invalid_capacity", "ظرفیت کلاس باید بزرگتر از صفر باشد");

        return new ClassGroup
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            BranchId = branchId,
            CourseLevelId = courseLevelId,
            TeacherPersonId = teacherPersonId,
            Code = code.Trim(),
            Capacity = capacity,
            StartDateUtc = startDateUtc,
            RoomName = roomName,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
