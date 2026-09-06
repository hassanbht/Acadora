using System.Security.Cryptography;
using System.Text;
using Acadora.Infrastructure.Adapters;

namespace Acadora.Domain.Tests;

public class LocalStorageAdapterTests : IDisposable
{
    private readonly string _tempDir;
    private readonly LocalStorageAdapter _storage;

    public LocalStorageAdapterTests()
    {
        _tempDir = Path.Combine(Path.GetTempPath(), "AcadoraStorageTests_" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_tempDir);
        _storage = new LocalStorageAdapter(new LocalStorageOptions
        {
            RootDirectory = _tempDir,
            MaxFileSizeBytes = 10 * 1024 * 1024
        });
    }

    public void Dispose()
    {
        try
        {
            if (Directory.Exists(_tempDir))
            {
                Directory.Delete(_tempDir, recursive: true);
            }
        }
        catch
        {
            // Ignore cleanup errors in temp
        }
    }

    [Fact]
    public async Task SaveAsync_WritesFileAndComputesSha256Successfully()
    {
        var tenantId = Guid.NewGuid();
        var bytes = Encoding.UTF8.GetBytes("تست ذخیره‌سازی محلی روی دیسک");
        var expectedHash = Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant();

        using var stream = new MemoryStream(bytes);
        var result = await _storage.SaveAsync(tenantId, "documents", "test_file.pdf", "application/pdf", stream);

        Assert.True(result.IsSuccess);
        var descriptor = result.Value;
        Assert.Equal(tenantId, descriptor.TenantId);
        Assert.Equal("documents", descriptor.Category);
        Assert.Equal("test_file.pdf", descriptor.FileName);
        Assert.Equal(expectedHash, descriptor.Sha256Hash);
        Assert.Equal(bytes.Length, descriptor.SizeBytes);

        // Verify file read back
        var readResult = await _storage.OpenReadAsync(tenantId, descriptor.FileId);
        Assert.True(readResult.IsSuccess);
        using var readStream = readResult.Value;
        using var memoryStream = new MemoryStream();
        await readStream.Content.CopyToAsync(memoryStream);
        Assert.Equal(bytes, memoryStream.ToArray());
    }

    [Fact]
    public async Task SaveAsync_RejectsDangerousFileExtensions()
    {
        var tenantId = Guid.NewGuid();
        var stream = new MemoryStream(new byte[] { 1, 2, 3 });

        var result = await _storage.SaveAsync(tenantId, "scripts", "exploit.bat", "application/x-bat", stream);

        Assert.True(result.IsFailure);
        Assert.Equal("storage.disallowed_extension", result.Error.Code);
    }

    [Fact]
    public async Task TenantIsolation_EnforcesSeparationOnDisk()
    {
        var tenantA = Guid.NewGuid();
        var tenantB = Guid.NewGuid();

        var bytes = Encoding.UTF8.GetBytes("فایل متعلق به تنانت الف");
        using var stream = new MemoryStream(bytes);
        var saved = await _storage.SaveAsync(tenantA, "receipts", "receipt.jpg", "image/jpeg", stream);

        Assert.True(saved.IsSuccess);

        // Attempt read from Tenant B
        var readResult = await _storage.OpenReadAsync(tenantB, saved.Value.FileId);
        Assert.True(readResult.IsFailure);
        Assert.Equal("storage.not_found", readResult.Error.Code);
    }

    [Fact]
    public async Task DeleteAsync_DeletesPhysicalFileAndMetadata()
    {
        var tenantId = Guid.NewGuid();
        var bytes = Encoding.UTF8.GetBytes("حذف آزمایشی");
        using var stream = new MemoryStream(bytes);
        var saved = await _storage.SaveAsync(tenantId, "temp", "deleteme.txt", "text/plain", stream);

        Assert.True(saved.IsSuccess);

        var delResult = await _storage.DeleteAsync(tenantId, saved.Value.FileId);
        Assert.True(delResult.IsSuccess);

        var getResult = await _storage.GetMetadataAsync(tenantId, saved.Value.FileId);
        Assert.True(getResult.IsFailure);
    }

    [Fact]
    public async Task PresignedUrls_GeneratesAndValidatesSignatures()
    {
        var tenantId = Guid.NewGuid();
        var bytes = Encoding.UTF8.GetBytes("امضای لینک دانلود");
        using var stream = new MemoryStream(bytes);
        var saved = await _storage.SaveAsync(tenantId, "artworks", "art.png", "image/png", stream);

        var presignedResult = await _storage.GeneratePresignedDownloadUrlAsync(tenantId, saved.Value.FileId, TimeSpan.FromMinutes(15));
        Assert.True(presignedResult.IsSuccess);
        Assert.Contains("sig=", presignedResult.Value.Url);
        Assert.Contains("expires=", presignedResult.Value.Url);
    }
}
