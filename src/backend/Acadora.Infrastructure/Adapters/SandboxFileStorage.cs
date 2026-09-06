using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Adapters;

/// <summary>
/// Thread-safe in-memory file storage adapter for unit tests, integration tests, and sandbox tenants.
/// Avoids disk I/O and external S3 dependencies while strictly validating tenant isolation and security rules.
/// </summary>
public sealed class SandboxFileStorage : IFileStorage
{
    private static readonly HashSet<string> BlockedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".exe", ".bat", ".cmd", ".sh", ".dll", ".so", ".dylib", ".vbs", ".js", ".ps1", ".msi", ".com", ".scr", ".pif", ".jar", ".php", ".asp", ".aspx", ".cgi"
    };

    private sealed record MemoryFileEntry(
        StoredFileDescriptor Descriptor,
        byte[] Data);

    private readonly ConcurrentDictionary<Guid, MemoryFileEntry> _files = new();
    private readonly long _maxSizeBytes;

    public SandboxFileStorage(long maxSizeBytes = 50 * 1024 * 1024)
    {
        _maxSizeBytes = maxSizeBytes;
    }

    public async Task<Result<StoredFileDescriptor>> SaveAsync(
        Guid tenantId,
        string category,
        string fileName,
        string contentType,
        Stream contentStream,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است");

        if (string.IsNullOrWhiteSpace(fileName))
            return Error.Validation("storage.invalid_filename", "نام فایل الزامی است");

        var cleanFileName = Path.GetFileName(fileName).Trim();
        var ext = Path.GetExtension(cleanFileName);

        if (BlockedExtensions.Contains(ext))
            return Error.Validation("storage.disallowed_extension", $"آپلود فایل با پسوند '{ext}' مجاز نیست");

        using var memoryStream = new MemoryStream();
        await contentStream.CopyToAsync(memoryStream, ct);
        var bytes = memoryStream.ToArray();

        if (bytes.Length > _maxSizeBytes)
            return Error.Validation("storage.file_too_large", $"حجم فایل بیشتر از سقف مجاز است");

        var hashBytes = SHA256.HashData(bytes);
        var sha256Hex = Convert.ToHexString(hashBytes).ToLowerInvariant();
        var fileId = Guid.NewGuid();
        var safeCategory = string.IsNullOrWhiteSpace(category) ? "general" : category.Trim().ToLowerInvariant();

        var descriptor = new StoredFileDescriptor(
            FileId: fileId,
            TenantId: tenantId,
            Category: safeCategory,
            StorageKey: $"{safeCategory}/{fileId:N}_{cleanFileName}",
            FileName: cleanFileName,
            ContentType: string.IsNullOrWhiteSpace(contentType) ? "application/octet-stream" : contentType,
            SizeBytes: bytes.Length,
            Sha256Hash: sha256Hex,
            CreatedAtUtc: DateTime.UtcNow,
            DownloadUrl: $"/api/v1/storage/download/{fileId}"
        );

        _files[fileId] = new MemoryFileEntry(descriptor, bytes);

        return descriptor;
    }

    public Task<Result<FileDownloadStream>> OpenReadAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Task.FromResult<Result<FileDownloadStream>>(Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است"));

        if (!_files.TryGetValue(fileId, out var entry) || entry.Descriptor.TenantId != tenantId)
            return Task.FromResult<Result<FileDownloadStream>>(Error.NotFound("storage.not_found", "فایل مورد نظر یافت نشد یا متعلق به این مستأجر نیست"));

        var stream = new MemoryStream(entry.Data, writable: false);
        var downloadStream = new FileDownloadStream(
            Content: stream,
            ContentType: entry.Descriptor.ContentType,
            FileName: entry.Descriptor.FileName,
            SizeBytes: entry.Descriptor.SizeBytes,
            Sha256Hash: entry.Descriptor.Sha256Hash
        );

        return Task.FromResult<Result<FileDownloadStream>>(downloadStream);
    }

    public Task<Result<StoredFileDescriptor>> GetMetadataAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Task.FromResult<Result<StoredFileDescriptor>>(Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است"));

        if (!_files.TryGetValue(fileId, out var entry) || entry.Descriptor.TenantId != tenantId)
            return Task.FromResult<Result<StoredFileDescriptor>>(Error.NotFound("storage.not_found", "فایل یافت نشد یا متعلق به این موسسه نیست"));

        return Task.FromResult<Result<StoredFileDescriptor>>(entry.Descriptor);
    }

    public Task<Result> DeleteAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Task.FromResult<Result>(Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است"));

        if (!_files.TryGetValue(fileId, out var entry) || entry.Descriptor.TenantId != tenantId)
            return Task.FromResult<Result>(Error.NotFound("storage.not_found", "فایل جهت حذف یافت نشد"));

        _files.TryRemove(fileId, out _);
        return Task.FromResult(Result.Success());
    }

    public Task<Result<PresignedUrlResult>> GeneratePresignedDownloadUrlAsync(
        Guid tenantId,
        Guid fileId,
        TimeSpan expiry,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Task.FromResult<Result<PresignedUrlResult>>(Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است"));

        if (!_files.TryGetValue(fileId, out var entry) || entry.Descriptor.TenantId != tenantId)
            return Task.FromResult<Result<PresignedUrlResult>>(Error.NotFound("storage.not_found", "فایل یافت نشد"));

        var expiresAt = DateTime.UtcNow.Add(expiry);
        var url = $"/api/v1/storage/download/{fileId}?sandbox=true&exp={new DateTimeOffset(expiresAt).ToUnixTimeSeconds()}";

        return Task.FromResult<Result<PresignedUrlResult>>(new PresignedUrlResult(
            Url: url,
            Method: "GET",
            ExpiresAtUtc: expiresAt
        ));
    }

    public Task<Result<PresignedUrlResult>> GeneratePresignedUploadUrlAsync(
        Guid tenantId,
        string category,
        string fileName,
        string contentType,
        TimeSpan expiry,
        CancellationToken ct = default)
    {
        var cleanFileName = Path.GetFileName(fileName).Trim();
        var ext = Path.GetExtension(cleanFileName);

        if (BlockedExtensions.Contains(ext))
            return Task.FromResult<Result<PresignedUrlResult>>(Error.Validation("storage.disallowed_extension", $"پسوند '{ext}' مجاز نیست"));

        var expiresAt = DateTime.UtcNow.Add(expiry);
        var safeCat = string.IsNullOrWhiteSpace(category) ? "general" : category.Trim().ToLowerInvariant();
        var url = $"/api/v1/storage/upload?sandbox=true&cat={safeCat}&fileName={Uri.EscapeDataString(cleanFileName)}";

        return Task.FromResult<Result<PresignedUrlResult>>(new PresignedUrlResult(
            Url: url,
            Method: "POST",
            ExpiresAtUtc: expiresAt,
            Headers: new Dictionary<string, string> { ["Content-Type"] = contentType }
        ));
    }

    public void Clear() => _files.Clear();
}
