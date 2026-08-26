using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

public sealed record ArchiveManifest(
    string ArchiveId,
    Guid TenantId,
    string EntityType,
    int RecordCount,
    DateTime CutoffDateUtc,
    DateTime ArchivedAtUtc,
    string ChecksumSha256,
    byte[] CompressedZipData);

public static class TenantColdStorageArchiver
{
    public static ArchiveManifest CreateColdStorageArchive<T>(
        Guid tenantId,
        string entityType,
        IEnumerable<T> records,
        DateTime cutoffDateUtc)
    {
        var recordsList = records.ToList();
        var json = JsonSerializer.Serialize(recordsList);
        var jsonBytes = Encoding.UTF8.GetBytes(json);

        // Compress data with GZip/Zip
        using var memoryStream = new MemoryStream();
        using (var gzip = new GZipStream(memoryStream, CompressionLevel.Optimal, leaveOpen: true))
        {
            gzip.Write(jsonBytes, 0, jsonBytes.Length);
        }

        var compressedBytes = memoryStream.ToArray();
        var checksumBytes = SHA256.HashData(compressedBytes);
        var checksum = Convert.ToHexString(checksumBytes).ToLowerInvariant();

        var archiveId = $"ARC-{entityType.ToUpperInvariant()}-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..6]}";

        return new ArchiveManifest(
            ArchiveId: archiveId,
            TenantId: tenantId,
            EntityType: entityType,
            RecordCount: recordsList.Count,
            CutoffDateUtc: cutoffDateUtc,
            ArchivedAtUtc: DateTime.UtcNow,
            ChecksumSha256: checksum,
            CompressedZipData: compressedBytes
        );
    }

    public static List<T> RestoreFromColdStorage<T>(ArchiveManifest manifest)
    {
        // Verify Checksum
        var actualChecksumBytes = SHA256.HashData(manifest.CompressedZipData);
        var actualChecksum = Convert.ToHexString(actualChecksumBytes).ToLowerInvariant();

        if (actualChecksum != manifest.ChecksumSha256)
        {
            throw new InvalidOperationException("Archive data corruption detected: Checksum mismatch.");
        }

        using var memoryStream = new MemoryStream(manifest.CompressedZipData);
        using var gzip = new GZipStream(memoryStream, CompressionMode.Decompress);
        using var reader = new StreamReader(gzip, Encoding.UTF8);

        var json = reader.ReadToEnd();
        return JsonSerializer.Deserialize<List<T>>(json) ?? new List<T>();
    }
}
