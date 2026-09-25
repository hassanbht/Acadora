using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Adapters;

/// <summary>
/// Configuration options for Local Storage.
/// </summary>
public sealed class LocalStorageOptions
{
    public string RootDirectory { get; set; } = Path.Combine(AppContext.BaseDirectory, "app_data", "storage");
    // SEC-02: کلید ثابت داخل کد حذف شد؛ در Api از Configuration (Storage:SigningSecret) مقداردهی می‌شود.
    // مقدار پیش‌فرض فقط برای استفاده مستقیم (مثلاً تست) است و در هر اجرا تصادفی است.
    public string SigningSecret { get; set; } = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
    public long MaxFileSizeBytes { get; set; } = 50 * 1024 * 1024; // 50MB
}

/// <summary>
/// Production-grade local disk implementation of IFileStorage with strict tenant isolation,
/// Path Traversal attack immunity, streaming SHA-256 calculation, and HMAC-signed URLs.
/// </summary>
public sealed class LocalStorageAdapter : IFileStorage
{
    private static readonly HashSet<string> BlockedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".exe", ".bat", ".cmd", ".sh", ".dll", ".so", ".dylib", ".vbs", ".js", ".ps1", ".msi", ".com", ".scr", ".pif", ".jar", ".php", ".asp", ".aspx", ".cgi"
    };

    private readonly string _rootDir;
    private readonly string _signingSecret;
    private readonly long _maxSizeBytes;

    public LocalStorageAdapter(LocalStorageOptions? options = null)
    {
        var opts = options ?? new LocalStorageOptions();
        _rootDir = Path.GetFullPath(opts.RootDirectory);
        _signingSecret = opts.SigningSecret;
        _maxSizeBytes = opts.MaxFileSizeBytes;

        if (!Directory.Exists(_rootDir))
        {
            Directory.CreateDirectory(_rootDir);
        }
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
            return Error.Validation("storage.disallowed_extension", $"آپلود فایل با پسوند '{ext}' به دلایل امنیتی مجاز نیست");

        var safeCategory = string.IsNullOrWhiteSpace(category) ? "general" : SanitizeSegment(category.Trim().ToLowerInvariant());
        var fileId = Guid.NewGuid();

        var tenantDir = Path.Combine(_rootDir, tenantId.ToString("N"));
        var categoryDir = Path.Combine(tenantDir, safeCategory);

        EnsurePathSafe(tenantDir, categoryDir);

        Directory.CreateDirectory(categoryDir);

        var storedFileName = $"{fileId:N}_{SanitizeSegment(cleanFileName)}";
        var targetFilePath = Path.Combine(categoryDir, storedFileName);
        EnsurePathSafe(categoryDir, targetFilePath);

        long totalBytes = 0;
        string sha256Hex;

        using (var hashAlgorithm = IncrementalHash.CreateHash(HashAlgorithmName.SHA256))
        {
            await using (var fileOut = new FileStream(targetFilePath, FileMode.CreateNew, FileAccess.Write, FileShare.None, bufferSize: 81920, useAsync: true))
            {
                var buffer = new byte[81920];
                int read;
                while ((read = await contentStream.ReadAsync(buffer.AsMemory(0, buffer.Length), ct)) > 0)
                {
                    totalBytes += read;
                    if (totalBytes > _maxSizeBytes)
                    {
                        fileOut.Close();
                        try { File.Delete(targetFilePath); } catch { /* ignore */ }
                        return Error.Validation("storage.file_too_large", $"حجم فایل بیشتر از سقف مجاز ({_maxSizeBytes / (1024 * 1024)} مگابایت) است");
                    }

                    hashAlgorithm.AppendData(buffer, 0, read);
                    await fileOut.WriteAsync(buffer.AsMemory(0, read), ct);
                }
            }

            sha256Hex = Convert.ToHexString(hashAlgorithm.GetHashAndReset()).ToLowerInvariant();
        }

        var relativeKey = $"{safeCategory}/{storedFileName}";
        var descriptor = new StoredFileDescriptor(
            FileId: fileId,
            TenantId: tenantId,
            Category: safeCategory,
            StorageKey: relativeKey,
            FileName: cleanFileName,
            ContentType: string.IsNullOrWhiteSpace(contentType) ? "application/octet-stream" : contentType,
            SizeBytes: totalBytes,
            Sha256Hash: sha256Hex,
            CreatedAtUtc: DateTime.UtcNow,
            DownloadUrl: $"/api/v1/storage/download/{fileId}"
        );

        // Save metadata index JSON file
        var metaFilePath = Path.Combine(categoryDir, $"{fileId:N}.meta.json");
        var metaJson = JsonSerializer.Serialize(descriptor, new JsonSerializerOptions { WriteIndented = true });
        await File.WriteAllTextAsync(metaFilePath, metaJson, ct);

        return descriptor;
    }

    public async Task<Result<FileDownloadStream>> OpenReadAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        var metaResult = await GetMetadataAsync(tenantId, fileId, ct);
        if (metaResult.IsFailure)
            return metaResult.Error;

        var descriptor = metaResult.Value;
        var filePath = ResolveFilePath(tenantId, descriptor.Category, descriptor.FileId, descriptor.FileName);

        if (!File.Exists(filePath))
            return Error.NotFound("storage.file_not_found", "فایل در محل ذخیره‌سازی یافت نشد");

        var stream = new FileStream(filePath, FileMode.Open, FileAccess.Read, FileShare.Read, bufferSize: 81920, useAsync: true);
        return new FileDownloadStream(
            Content: stream,
            ContentType: descriptor.ContentType,
            FileName: descriptor.FileName,
            SizeBytes: descriptor.SizeBytes,
            Sha256Hash: descriptor.Sha256Hash
        );
    }

    public async Task<Result<StoredFileDescriptor>> GetMetadataAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("storage.invalid_tenant", "شناسه مستأجر نامعتبر است");

        var tenantDir = Path.Combine(_rootDir, tenantId.ToString("N"));
        if (!Directory.Exists(tenantDir))
            return Error.NotFound("storage.not_found", "فایلی برای این شناسه و مستأجر یافت نشد");

        var searchPattern = $"{fileId:N}.meta.json";
        var metaFiles = Directory.GetFiles(tenantDir, searchPattern, SearchOption.AllDirectories);

        if (metaFiles.Length == 0)
            return Error.NotFound("storage.not_found", "شناسه فایل یافت نشد یا متعلق به این موسسه نیست");

        var metaPath = metaFiles[0];
        EnsurePathSafe(tenantDir, metaPath);

        var json = await File.ReadAllTextAsync(metaPath, ct);
        var descriptor = JsonSerializer.Deserialize<StoredFileDescriptor>(json);

        if (descriptor == null || descriptor.TenantId != tenantId)
            return Error.NotFound("storage.not_found", "اطلاعات فایل یافت نشد یا دسترسی مجاز نیست");

        return descriptor;
    }

    public async Task<Result> DeleteAsync(
        Guid tenantId,
        Guid fileId,
        CancellationToken ct = default)
    {
        var metaResult = await GetMetadataAsync(tenantId, fileId, ct);
        if (metaResult.IsFailure)
            return metaResult.Error;

        var descriptor = metaResult.Value;
        var filePath = ResolveFilePath(tenantId, descriptor.Category, descriptor.FileId, descriptor.FileName);
        var metaPath = ResolveMetaPath(tenantId, descriptor.Category, descriptor.FileId);

        if (File.Exists(filePath))
        {
            File.Delete(filePath);
        }

        if (File.Exists(metaPath))
        {
            File.Delete(metaPath);
        }

        return Result.Success();
    }

    public Task<Result<PresignedUrlResult>> GeneratePresignedDownloadUrlAsync(
        Guid tenantId,
        Guid fileId,
        TimeSpan expiry,
        CancellationToken ct = default)
    {
        var expiresAt = DateTime.UtcNow.Add(expiry);
        var unixTimestamp = new DateTimeOffset(expiresAt).ToUnixTimeSeconds();
        var rawPayload = $"{tenantId:N}:{fileId:N}:{unixTimestamp}";

        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(_signingSecret));
        var signature = Convert.ToHexString(hmac.ComputeHash(Encoding.UTF8.GetBytes(rawPayload))).ToLowerInvariant();

        var url = $"/api/v1/storage/download/{fileId}?tenantId={tenantId}&expires={unixTimestamp}&sig={signature}";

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
        var unixTimestamp = new DateTimeOffset(expiresAt).ToUnixTimeSeconds();
        var safeCat = string.IsNullOrWhiteSpace(category) ? "general" : SanitizeSegment(category.Trim().ToLowerInvariant());
        var rawPayload = $"UPLOAD:{tenantId:N}:{safeCat}:{cleanFileName}:{unixTimestamp}";

        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(_signingSecret));
        var signature = Convert.ToHexString(hmac.ComputeHash(Encoding.UTF8.GetBytes(rawPayload))).ToLowerInvariant();

        var url = $"/api/v1/storage/upload?tenantId={tenantId}&category={safeCat}&fileName={Uri.EscapeDataString(cleanFileName)}&expires={unixTimestamp}&sig={signature}";

        var headers = new Dictionary<string, string>
        {
            ["Content-Type"] = string.IsNullOrWhiteSpace(contentType) ? "application/octet-stream" : contentType
        };

        return Task.FromResult<Result<PresignedUrlResult>>(new PresignedUrlResult(
            Url: url,
            Method: "POST",
            ExpiresAtUtc: expiresAt,
            Headers: headers
        ));
    }

    public bool VerifyPresignedDownloadSignature(Guid tenantId, Guid fileId, long unixExpires, string signature)
    {
        if (DateTimeOffset.UtcNow.ToUnixTimeSeconds() > unixExpires)
            return false;

        var rawPayload = $"{tenantId:N}:{fileId:N}:{unixExpires}";
        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(_signingSecret));
        var expected = Convert.ToHexString(hmac.ComputeHash(Encoding.UTF8.GetBytes(rawPayload))).ToLowerInvariant();

        return CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(expected),
            Encoding.UTF8.GetBytes(signature.ToLowerInvariant()));
    }

    private string ResolveFilePath(Guid tenantId, string category, Guid fileId, string fileName)
    {
        var tenantDir = Path.Combine(_rootDir, tenantId.ToString("N"));
        var categoryDir = Path.Combine(tenantDir, SanitizeSegment(category));
        var storedFileName = $"{fileId:N}_{SanitizeSegment(fileName)}";
        var path = Path.Combine(categoryDir, storedFileName);
        EnsurePathSafe(tenantDir, path);
        return path;
    }

    private string ResolveMetaPath(Guid tenantId, string category, Guid fileId)
    {
        var tenantDir = Path.Combine(_rootDir, tenantId.ToString("N"));
        var categoryDir = Path.Combine(tenantDir, SanitizeSegment(category));
        var metaPath = Path.Combine(categoryDir, $"{fileId:N}.meta.json");
        EnsurePathSafe(tenantDir, metaPath);
        return metaPath;
    }

    private static string SanitizeSegment(string input)
    {
        var invalid = Path.GetInvalidFileNameChars();
        var sb = new StringBuilder();
        foreach (var ch in input)
        {
            if (!invalid.Contains(ch) && ch != '/' && ch != '\\')
                sb.Append(ch);
            else
                sb.Append('_');
        }
        return sb.ToString().Replace("..", "_");
    }

    private static void EnsurePathSafe(string rootDirectory, string targetPath)
    {
        var fullRoot = Path.GetFullPath(rootDirectory).TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar) + Path.DirectorySeparatorChar;
        var fullTarget = Path.GetFullPath(targetPath);

        if (!fullTarget.StartsWith(fullRoot, StringComparison.OrdinalIgnoreCase))
        {
            throw new InvalidOperationException("Path traversal attempt detected.");
        }
    }
}
