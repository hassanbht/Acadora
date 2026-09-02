using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum StudentActivityType
{
    GeneralNote = 1,
    EnrollmentCreated = 2,
    ClassTransfer = 3,
    EnrollmentDropped = 4,
    AttendanceRecorded = 5,
    InvoiceIssued = 6,
    PaymentReceived = 7,
    RefundIssued = 8,
    CertificateIssued = 9,
    ObservationRecorded = 10,
    CommunicationLogged = 11,
    MedicalOrSafetyAlert = 12,
    PickupAuthorized = 13,
    DocumentUploaded = 14
}

public sealed class StudentActivityTimeline : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public StudentActivityType ActivityType { get; private set; } = StudentActivityType.GeneralNote;
    public string Title { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public string? MetadataJson { get; private set; }
    public Guid? PerformedByUserId { get; private set; }
    public DateTime OccurredAtUtc { get; private set; } = DateTime.UtcNow;

    private StudentActivityTimeline() { }

    public static Result<StudentActivityTimeline> Create(
        Guid tenantId,
        Guid studentPersonId,
        StudentActivityType activityType,
        string title,
        string? description = null,
        string? metadataJson = null,
        Guid? performedByUserId = null,
        DateTime? occurredAtUtc = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("timeline.student_required", "شناسه هنرجو الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("timeline.title_required", "عنوان فعالیت یا رخداد الزامی است");

        return new StudentActivityTimeline
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            ActivityType = activityType,
            Title = title.Trim(),
            Description = description?.Trim(),
            MetadataJson = string.IsNullOrWhiteSpace(metadataJson) ? null : metadataJson.Trim(),
            PerformedByUserId = performedByUserId == Guid.Empty ? null : performedByUserId,
            OccurredAtUtc = occurredAtUtc ?? DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
