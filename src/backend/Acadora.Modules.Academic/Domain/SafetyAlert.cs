using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum SafetyAlertType
{
    AbsentWithoutNotice = 1,
    InBuildingNotInClass = 2,
    NotPickedUpOnTime = 3,
    UnauthorizedPickup = 4
}

public enum SafetyAlertSeverity
{
    Low = 1,
    Medium = 2,
    High = 3,
    Critical = 4
}

public enum SafetyAlertStatus
{
    Active = 1,
    Acknowledged = 2,
    Resolved = 3
}

public sealed class SafetyAlert : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid? ClassSessionId { get; private set; }
    public SafetyAlertType AlertType { get; private set; }
    public SafetyAlertSeverity Severity { get; private set; }
    public SafetyAlertStatus Status { get; private set; } = SafetyAlertStatus.Active;
    public string Title { get; private set; } = string.Empty;
    public string Description { get; private set; } = string.Empty;
    public DateTime RaisedAtUtc { get; private set; }
    public DateTime? AcknowledgedAtUtc { get; private set; }
    public Guid? AcknowledgedByStaffPersonId { get; private set; }
    public DateTime? ResolvedAtUtc { get; private set; }
    public Guid? ResolvedByStaffPersonId { get; private set; }
    public string? ResolutionNotes { get; private set; }

    private SafetyAlert() { }

    public static Result<SafetyAlert> Create(
        Guid tenantId,
        Guid studentPersonId,
        SafetyAlertType type,
        SafetyAlertSeverity severity,
        string title,
        string description,
        Guid? classSessionId = null,
        DateTime? raisedAtUtc = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("safety_alert.student_required", "شناسه هنرجو الزامی است");

        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("safety_alert.title_required", "عنوان هشدار ایمنی الزامی است");

        return new SafetyAlert
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            ClassSessionId = classSessionId,
            AlertType = type,
            Severity = severity,
            Status = SafetyAlertStatus.Active,
            Title = title.Trim(),
            Description = description?.Trim() ?? string.Empty,
            RaisedAtUtc = raisedAtUtc ?? DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Acknowledge(Guid staffPersonId, DateTime acknowledgedAtUtc)
    {
        if (Status != SafetyAlertStatus.Active)
            return Error.Conflict("safety_alert.not_active", "فقط هشدارهای ایمنی فعال قابل رویت و تایید هستند");

        Status = SafetyAlertStatus.Acknowledged;
        AcknowledgedAtUtc = acknowledgedAtUtc;
        AcknowledgedByStaffPersonId = staffPersonId;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    // Invariant Rule: Never auto-resolve a safety alert. Explicit acknowledge/resolve trail with human attribution.
    public Result Resolve(Guid staffPersonId, string resolutionNotes, DateTime resolvedAtUtc)
    {
        if (Status == SafetyAlertStatus.Resolved)
            return Error.Conflict("safety_alert.already_resolved", "این هشدار ایمنی قبلاً تعیین تکلیف و مختومه شده است");

        if (string.IsNullOrWhiteSpace(resolutionNotes))
            return Error.Validation("safety_alert.notes_required", "ثبت شرح اقدامات و دلیل مختومه شدن هشدار الزامی است");

        Status = SafetyAlertStatus.Resolved;
        ResolvedAtUtc = resolvedAtUtc;
        ResolvedByStaffPersonId = staffPersonId;
        ResolutionNotes = resolutionNotes.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
