using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Adapters;

/// <summary>
/// Descriptor representing an uploaded/stored file.
/// </summary>
public sealed record StoredFileDescriptor(
    Guid FileId,
    Guid TenantId,
    string Category,
    string StorageKey,
    string FileName,
    string ContentType,
    long SizeBytes,
    string Sha256Hash,
    DateTime CreatedAtUtc,
    string DownloadUrl);

/// <summary>
/// Stream payload for downloading a stored file.
/// </summary>
public sealed record FileDownloadStream(
    Stream Content,
    string ContentType,
    string FileName,
    long SizeBytes,
    string Sha256Hash) : IAsyncDisposable, IDisposable
{
    public void Dispose() => Content.Dispose();
    public ValueTask DisposeAsync() => Content.DisposeAsync();
}

/// <summary>
/// Presigned URL information for direct cloud upload/download (e.g. S3 / ArvanCloud / MinIO).
/// </summary>
public sealed record PresignedUrlResult(
    string Url,
    string Method,
    DateTime ExpiresAtUtc,
    IDictionary<string, string>? Headers = null);

/// <summary>
/// File storage abstraction providing tenant-isolated file operations, streaming upload/download,
/// integrity checksums, and presigned URL capabilities.
/// </summary>
public interface IFileStorage
{
    /// <summary>
    /// Saves a file stream under the specified tenant and category.
    /// </summary>
    Task<Result<StoredFileDescriptor>> SaveAsync(
        Guid tenantId,
        string category,
        string fileName,
        string contentType,
        Stream contentStream,
        CancellationToken ct = default);

    /// <summary>
    /// Opens a read stream for downloading a file by its unique FileId.
    /// </summary>
    Task<Result<FileDownloadStream>> OpenReadAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default);

    /// <summary>
    /// Retrieves file metadata without downloading the full content.
    /// </summary>
    Task<Result<StoredFileDescriptor>> GetMetadataAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default);

    /// <summary>
    /// Deletes a stored file.
    /// </summary>
    Task<Result> DeleteAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default);

    /// <summary>
    /// Generates a presigned download URL for direct access with expiration.
    /// </summary>
    Task<Result<PresignedUrlResult>> GeneratePresignedDownloadUrlAsync(
        Guid tenantId,
        Guid fileId,
        TimeSpan expiry,
        CancellationToken ct = default);

    /// <summary>
    /// Generates a presigned upload URL for direct client-to-storage upload.
    /// </summary>
    Task<Result<PresignedUrlResult>> GeneratePresignedUploadUrlAsync(
        Guid tenantId,
        string category,
        string fileName,
        string contentType,
        TimeSpan expiry,
        CancellationToken ct = default);
}
