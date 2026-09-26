using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

/// <summary>Who may read a stored file beyond its owner/uploader (Phase 2 — file ownership).</summary>
public enum StoredFileVisibility
{
    /// <summary>Owner, uploader and staff/teachers whose data scope covers the owner / class / branch.</summary>
    Private = 1,
    /// <summary>Staff only (never the owning student/guardian), e.g. internal review notes, expense receipts.</summary>
    StaffOnly = 2,
    /// <summary>Every authenticated user of the tenant (e.g. academy-wide handouts).</summary>
    Academy = 3
}

/// <summary>
/// Phase 2 (P0): server-side ownership record for every file stored through <c>IFileStorage</c>. The blob itself
/// (disk/object storage) carries no authorization information; this row answers "who owns it, which tenant,
/// which person/student, which class/branch, is it staff-only?". Download, preview, metadata, presigned URLs and
/// delete all authorize against this row — never against the storage file name.
/// Table <c>stored_file</c> (same concept as <c>db/schema.sql</c> → stored_file, see docs/02-DOMAIN-MODEL "StoredFile").
/// </summary>
public sealed class StoredFileRecord : AggregateRoot<Guid>
{
    public string Category { get; private set; } = "general";
    public string OriginalFileName { get; private set; } = string.Empty;
    public string ContentType { get; private set; } = "application/octet-stream";
    public long SizeBytes { get; private set; }
    public string Sha256Hash { get; private set; } = string.Empty;
    public string StorageKey { get; private set; } = string.Empty;

    /// <summary>Person the file belongs to (student, guardian, teacher or staff). Null = academy/branch/class file.</summary>
    public Guid? OwnerPersonId { get; private set; }
    /// <summary>Class the file relates to (e.g. homework handout / submission), if any.</summary>
    public Guid? ClassGroupId { get; private set; }
    /// <summary>Branch the file relates to (e.g. branch expense receipt), if any.</summary>
    public Guid? BranchId { get; private set; }
    public StoredFileVisibility Visibility { get; private set; } = StoredFileVisibility.Private;

    public Guid UploadedByUserId { get; private set; }
    public Guid? UploadedByPersonId { get; private set; }
    public Guid? DeletedByUserId { get; private set; }

    private StoredFileRecord() { }

    public static Result<StoredFileRecord> Create(
        Guid tenantId,
        Guid fileId,
        string category,
        string originalFileName,
        string contentType,
        long sizeBytes,
        string sha256Hash,
        string storageKey,
        Guid uploadedByUserId,
        Guid? uploadedByPersonId,
        Guid? ownerPersonId,
        Guid? classGroupId,
        Guid? branchId,
        StoredFileVisibility visibility)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است");
        if (fileId == Guid.Empty)
            return Error.Validation("storage.invalid_file_id", "شناسه فایل نامعتبر است");
        if (uploadedByUserId == Guid.Empty)
            return Error.Validation("storage.uploader_required", "کاربر آپلودکننده نامشخص است");

        return new StoredFileRecord
        {
            Id = fileId,
            TenantId = tenantId,
            Category = string.IsNullOrWhiteSpace(category) ? "general" : category.Trim().ToLowerInvariant(),
            OriginalFileName = originalFileName.Trim(),
            ContentType = string.IsNullOrWhiteSpace(contentType) ? "application/octet-stream" : contentType,
            SizeBytes = sizeBytes,
            Sha256Hash = sha256Hash,
            StorageKey = storageKey,
            UploadedByUserId = uploadedByUserId,
            UploadedByPersonId = uploadedByPersonId,
            OwnerPersonId = ownerPersonId,
            ClassGroupId = classGroupId,
            BranchId = branchId,
            Visibility = visibility,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    /// <summary>Soft delete (AGENTS.md rule 4): the row stays for audit; the blob is kept too.</summary>
    public void MarkDeleted(Guid deletedByUserId, DateTime utcNow)
    {
        DeletedByUserId = deletedByUserId;
        SoftDelete(utcNow);
        UpdatedAtUtc = utcNow;
    }
}
