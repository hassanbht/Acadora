using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum DocumentType
{
    NationalCard = 1,
    BirthCertificate = 2,
    MedicalCertificate = 3,
    ParentalConsentForm = 4,
    TeacherDegree = 5,
    Other = 6
}

public enum DocumentVerificationStatus
{
    Pending = 1,
    Approved = 2,
    Rejected = 3
}

public sealed class PersonDocument : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public DocumentType DocType { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string FileStoragePath { get; private set; } = string.Empty;
    public string FileSha256Hash { get; private set; } = string.Empty;
    public DocumentVerificationStatus Status { get; private set; } = DocumentVerificationStatus.Pending;
    public Guid? VerifiedByUserId { get; private set; }
    public string? RejectionReason { get; private set; }
    public DateOnly? ExpiryDate { get; private set; }
    public DateTime? VerifiedAtUtc { get; private set; }
    public bool IsActive { get; private set; } = true;

    private PersonDocument() { }

    public static PersonDocument Create(
        Guid tenantId,
        Guid personId,
        DocumentType docType,
        string title,
        string fileStoragePath,
        string fileSha256Hash,
        DateOnly? expiryDate = null)
    {
        return new PersonDocument
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            DocType = docType,
            Title = title.Trim(),
            FileStoragePath = fileStoragePath.Trim(),
            FileSha256Hash = fileSha256Hash.Trim(),
            ExpiryDate = expiryDate,
            Status = DocumentVerificationStatus.Pending,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Approve(Guid verifiedByUserId)
    {
        Status = DocumentVerificationStatus.Approved;
        VerifiedByUserId = verifiedByUserId;
        RejectionReason = null;
        VerifiedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result Reject(Guid verifiedByUserId, string rejectionReason)
    {
        if (string.IsNullOrWhiteSpace(rejectionReason))
        {
            return Error.Validation("document.rejection_reason_required", "علت رد مدرک الزامی است");
        }

        Status = DocumentVerificationStatus.Rejected;
        VerifiedByUserId = verifiedByUserId;
        RejectionReason = rejectionReason.Trim();
        VerifiedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
