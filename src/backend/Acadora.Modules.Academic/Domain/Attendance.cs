using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum SessionStatus
{
    Scheduled = 1,
    InProgress = 2,
    Held = 3,
    Finalized = 4,
    Cancelled = 5,
    Rescheduled = 6
}

public enum AttendanceStatus
{
    Present = 1,
    Absent = 2,
    Late = 3,
    Excused = 4,
    MakeupScheduled = 5
}

public sealed class ClassSession : AggregateRoot<Guid>
{
    public Guid ClassGroupId { get; private set; }
    public int SessionNumber { get; private set; }
    public DateTime ScheduledStartUtc { get; private set; }
    public DateTime ScheduledEndUtc { get; private set; }
    public DateTime? ActualStartUtc { get; private set; }
    public DateTime? ActualEndUtc { get; private set; }
    public SessionStatus Status { get; private set; } = SessionStatus.Scheduled;
    public Guid TeacherPersonId { get; private set; }
    public Guid? SubstituteTeacherPersonId { get; private set; }
    public string? SubstituteTeacherNotes { get; private set; }
    public Guid? RoomId { get; private set; }
    public string? RoomName { get; private set; }
    public string? Topic { get; private set; }
    public string? Homework { get; private set; }
    public string? CancellationReason { get; private set; }
    public Guid? RescheduledToSessionId { get; private set; }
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
        Guid? roomId = null,
        string? roomName = null)
    {
        if (endUtc <= startUtc)
            return Error.Validation("session.invalid_time", "زمان پایان جلسه باید بعد از زمان شروع باشد");
        if (sessionNumber <= 0)
            return Error.Validation("session.invalid_number", "شماره جلسه باید بزرگتر از صفر باشد");

        return new ClassSession
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ClassGroupId = classGroupId,
            SessionNumber = sessionNumber,
            ScheduledStartUtc = startUtc,
            ScheduledEndUtc = endUtc,
            TeacherPersonId = teacherPersonId,
            RoomId = roomId,
            RoomName = roomName,
            Status = SessionStatus.Scheduled,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result StartSession(DateTime actualStartUtc)
    {
        if (Status is SessionStatus.Finalized or SessionStatus.Cancelled or SessionStatus.Rescheduled)
            return Error.Conflict("session.invalid_state", $"جلسه در وضعیت {Status} نمی‌تواند شروع شود");

        Status = SessionStatus.InProgress;
        ActualStartUtc = actualStartUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result CompleteSession(DateTime actualEndUtc, string? topic = null, string? homework = null)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("session.already_finalized", "جلسه قبلاً نهایی شده است");

        Status = SessionStatus.Held;
        ActualEndUtc = actualEndUtc;
        Topic = topic?.Trim();
        Homework = homework?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result CancelSession(string reason)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("session.cannot_cancel_finalized", "جلسه نهایی‌شده قابل لغو نیست");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("session.cancel_reason_empty", "ثبت دلیل لغو جلسه الزامی است");

        Status = SessionStatus.Cancelled;
        CancellationReason = reason.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result<ClassSession> RescheduleSession(DateTime newStartUtc, DateTime newEndUtc, string reason)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("session.cannot_reschedule_finalized", "جلسه نهایی‌شده قابل تغییر زمان نیست");

        if (newEndUtc <= newStartUtc)
            return Error.Validation("session.invalid_time", "زمان پایان جلسه جدید باید بعد از زمان شروع باشد");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("session.reschedule_reason_empty", "ثبت دلیل تغییر زمان جلسه الزامی است");

        var newSession = Create(
            TenantId,
            ClassGroupId,
            SessionNumber,
            newStartUtc,
            newEndUtc,
            SubstituteTeacherPersonId ?? TeacherPersonId,
            RoomId,
            RoomName).Value;

        Status = SessionStatus.Rescheduled;
        CancellationReason = $"تغییر زمان: {reason.Trim()}";
        RescheduledToSessionId = newSession.Id;
        UpdatedAtUtc = DateTime.UtcNow;

        return newSession;
    }

    public Result AssignSubstituteTeacher(Guid substituteTeacherId, string? notes = null)
    {
        if (substituteTeacherId == Guid.Empty)
            return Error.Validation("session.substitute_empty", "شناسه استاد جانشین الزامی است");

        if (Status == SessionStatus.Finalized)
            return Error.Conflict("session.already_finalized", "جلسه قبلاً نهایی شده و امکان تغییر استاد وجود ندارد");

        SubstituteTeacherPersonId = substituteTeacherId;
        SubstituteTeacherNotes = notes?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result MarkAttendance(
        Guid studentPersonId,
        AttendanceStatus status,
        AttendanceChannelType channel = AttendanceChannelType.TeacherApp,
        DateTime? checkInAtUtc = null,
        int lateMinutes = 0,
        string? excusedReason = null,
        string? notes = null,
        Guid? recordedByUserId = null)
    {
        if (Status == SessionStatus.Finalized)
            return Error.Conflict("attendance.session_finalized", "جلسه قبلاً نهایی شده و امکان ویرایش حضور و غیاب وجود ندارد");

        var existing = _attendanceRecords.FirstOrDefault(a => a.StudentPersonId == studentPersonId);
        if (existing != null)
        {
            existing.Update(status, channel, checkInAtUtc, lateMinutes, excusedReason, notes, recordedByUserId);
        }
        else
        {
            _attendanceRecords.Add(new AttendanceRecord(
                TenantId, Id, studentPersonId, status, channel,
                checkInAtUtc, lateMinutes, excusedReason, notes, recordedByUserId));
        }

        return Result.Success();
    }

    public Result ConfirmByTeacher(Guid teacherPersonId, string? topicCovered = null, string? notes = null)
    {
        var effectiveTeacher = SubstituteTeacherPersonId ?? TeacherPersonId;
        if (effectiveTeacher != teacherPersonId)
            return Error.Forbidden("attendance.unauthorized_teacher", "فقط مدرس اختصاص یافته (یا جانشین) به جلسه می‌تواند آن را تأیید کند");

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
            .Where(a => a.Status is AttendanceStatus.Present or AttendanceStatus.Late or AttendanceStatus.MakeupScheduled)
            .Select(a => a.StudentPersonId)
            .ToList();

        // Invariant Rule #6: Financial deduction and credit event emitted only on finalization
        var effectiveTeacher = SubstituteTeacherPersonId ?? TeacherPersonId;
        AddDomainEvent(new SessionFinalizedDomainEvent(Id, TenantId, ClassGroupId, effectiveTeacher, FinalizedAtUtc.Value, presentStudents));

        return Result.Success();
    }
}

public sealed class AttendanceRecord : Entity<Guid>
{
    public Guid ClassSessionId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public AttendanceStatus Status { get; private set; }
    public AttendanceChannelType Channel { get; private set; } = AttendanceChannelType.TeacherApp;
    public DateTime? CheckInAtUtc { get; private set; }
    public DateTime? CheckOutAtUtc { get; private set; }
    public int LateMinutes { get; private set; } = 0;
    public string? ExcusedReason { get; private set; }
    public string? Notes { get; private set; }
    public Guid? RecordedByUserId { get; private set; }

    internal AttendanceRecord() { }

    internal AttendanceRecord(
        Guid tenantId,
        Guid classSessionId,
        Guid studentPersonId,
        AttendanceStatus status,
        AttendanceChannelType channel,
        DateTime? checkInAtUtc,
        int lateMinutes,
        string? excusedReason,
        string? notes,
        Guid? recordedByUserId)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        ClassSessionId = classSessionId;
        StudentPersonId = studentPersonId;
        Status = status;
        Channel = channel;
        CheckInAtUtc = checkInAtUtc ?? (status is AttendanceStatus.Present or AttendanceStatus.Late ? DateTime.UtcNow : null);
        LateMinutes = lateMinutes;
        ExcusedReason = excusedReason;
        Notes = notes;
        RecordedByUserId = recordedByUserId;
        CreatedAtUtc = DateTime.UtcNow;
    }

    internal void Update(
        AttendanceStatus status,
        AttendanceChannelType channel,
        DateTime? checkInAtUtc,
        int lateMinutes,
        string? excusedReason,
        string? notes,
        Guid? recordedByUserId)
    {
        Status = status;
        Channel = channel;
        if (checkInAtUtc.HasValue) CheckInAtUtc = checkInAtUtc.Value;
        LateMinutes = lateMinutes;
        ExcusedReason = excusedReason;
        Notes = notes;
        RecordedByUserId = recordedByUserId;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void RecordCheckOut(DateTime checkOutAtUtc)
    {
        CheckOutAtUtc = checkOutAtUtc;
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
