using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum SessionStatus
{
    Scheduled = 1,
    Held = 2,
    Finalized = 3,
    Cancelled = 4
}

public enum AttendanceStatus
{
    Present = 1,
    Absent = 2,
    Late = 3,
    Excused = 4
}

public sealed class ClassSession : AggregateRoot<Guid>
{
    public Guid ClassGroupId { get; private set; }
    public int SessionNumber { get; private set; }
    public DateTime ScheduledStartUtc { get; private set; }
    public DateTime ScheduledEndUtc { get; private set; }
    public SessionStatus Status { get; private set; } = SessionStatus.Scheduled;
    public Guid TeacherPersonId { get; private set; }
    public string? RoomName { get; private set; }
    public DateTime? FinalizedAtUtc { get; private set; }

    private readonly List<AttendanceRecord> _attendanceRecords = new();
    public IReadOnlyCollection<AttendanceRecord> AttendanceRecords => _attendanceRecords.AsReadOnly();

    public TeacherSessionConfirmation? TeacherConfirmation { get; private set; }

    private ClassSession() { }

    public static Result<ClassSession> Create(
        Guid tenantId,
        Guid classGroupId,
        int sessionNumber,
        DateTime startUtc,
        DateTime endUtc,
        Guid teacherPersonId,
        string? roomName = null)
    {
        if (endUtc <= startUtc)
            return Error.Validation("session.invalid_time", "زمان پایان جلسه باید بعد از زمان شروع باشد");

        return new ClassSession
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ClassGroupId = classGroupId,
            SessionNumber = sessionNumber,
            ScheduledStartUtc = startUtc,
            ScheduledEndUtc = endUtc,
            TeacherPersonId = teacherPersonId,
            RoomName = roomName,
            Status = SessionStatus.Scheduled,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result MarkAttendance(Guid studentPersonId, AttendanceStatus status, string? notes = null)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("attendance.session_finalized", "جلسه قبلاً نهایی شده و امکان ویرایش حضور و غیاب وجود ندارد");

        var existing = _attendanceRecords.FirstOrDefault(a => a.StudentPersonId == studentPersonId);
        if (existing != null)
        {
            existing.UpdateStatus(status, notes);
        }
        else
        {
            _attendanceRecords.Add(new AttendanceRecord(TenantId, Id, studentPersonId, status, notes));
        }

        return Result.Success();
    }

    public Result ConfirmByTeacher(Guid teacherPersonId, string? topicCovered = null, string? notes = null)
    {
        if (TeacherPersonId != teacherPersonId)
            return Error.Forbidden("attendance.unauthorized_teacher", "فقط مدرس اختصاص یافته به جلسه می‌تواند آن را تأیید کند");

        TeacherConfirmation = new TeacherSessionConfirmation(TenantId, Id, teacherPersonId, topicCovered, notes);
        return Result.Success();
    }

    public Result FinalizeSession(IClock clock)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("session.already_finalized", "جلسه قبلاً نهایی شده است");

        if (_attendanceRecords.Count == 0)
            return Error.Validation("session.no_attendance", "قبل از نهایی کردن جلسه، ثبت حداقل یک رکورد حضور و غیاب الزامی است");

        Status = SessionStatus.Finalized;
        FinalizedAtUtc = clock.UtcNow;

        var presentStudents = _attendanceRecords
            .Where(a => a.Status is AttendanceStatus.Present or AttendanceStatus.Late)
            .Select(a => a.StudentPersonId)
            .ToList();

        // Invariant Rule #6: Financial deduction and credit event emitted only on finalization
        AddDomainEvent(new SessionFinalizedDomainEvent(Id, TenantId, ClassGroupId, TeacherPersonId, FinalizedAtUtc.Value, presentStudents));

        return Result.Success();
    }
}

public sealed class AttendanceRecord : Entity<Guid>
{
    public Guid ClassSessionId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public AttendanceStatus Status { get; private set; }
    public DateTime? CheckInAtUtc { get; private set; }
    public string? Notes { get; private set; }

    internal AttendanceRecord() { }

    internal AttendanceRecord(Guid tenantId, Guid classSessionId, Guid studentPersonId, AttendanceStatus status, string? notes)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        ClassSessionId = classSessionId;
        StudentPersonId = studentPersonId;
        Status = status;
        Notes = notes;
        CheckInAtUtc = status is AttendanceStatus.Present or AttendanceStatus.Late ? DateTime.UtcNow : null;
        CreatedAtUtc = DateTime.UtcNow;
    }

    internal void UpdateStatus(AttendanceStatus status, string? notes)
    {
        Status = status;
        Notes = notes;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class TeacherSessionConfirmation : Entity<Guid>
{
    public Guid ClassSessionId { get; private set; }
    public Guid TeacherPersonId { get; private set; }
    public string? TopicCovered { get; private set; }
    public string? Notes { get; private set; }
    public DateTime ConfirmedAtUtc { get; private set; }

    internal TeacherSessionConfirmation() { }

    internal TeacherSessionConfirmation(Guid tenantId, Guid classSessionId, Guid teacherPersonId, string? topicCovered, string? notes)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        ClassSessionId = classSessionId;
        TeacherPersonId = teacherPersonId;
        TopicCovered = topicCovered;
        Notes = notes;
        ConfirmedAtUtc = DateTime.UtcNow;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class SessionFinalizedDomainEvent : DomainEventBase
{
    public Guid SessionId { get; }
    public Guid TenantId { get; }
    public Guid ClassGroupId { get; }
    public Guid TeacherPersonId { get; }
    public DateTime FinalizedAtUtc { get; }
    public IReadOnlyList<Guid> PresentStudentIds { get; }

    public SessionFinalizedDomainEvent(
        Guid sessionId,
        Guid tenantId,
        Guid classGroupId,
        Guid teacherPersonId,
        DateTime finalizedAtUtc,
        IReadOnlyList<Guid> presentStudentIds)
    {
        SessionId = sessionId;
        TenantId = tenantId;
        ClassGroupId = classGroupId;
        TeacherPersonId = teacherPersonId;
        FinalizedAtUtc = finalizedAtUtc;
        PresentStudentIds = presentStudentIds;
    }
}
