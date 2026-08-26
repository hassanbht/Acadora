using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase8PerformanceAndArchivalTests
{
    [Fact]
    public void TenantReadReplicaRouter_RoutesQueriesCorrectlyBasedOnIntent()
    {
        var masterConn = "Host=primary-pg.internal;Database=acadora;User Id=master;";
        var replicaConn = "Host=replica-pg.internal;Database=acadora;User Id=readonly;";

        var router = new TenantReadReplicaRouter(masterConn, replicaConn);
        var tenantId = Guid.NewGuid();

        Assert.True(router.HasDedicatedReplica);

        var writeConn = router.GetConnectionString(DatabaseQueryIntent.ReadWrite, tenantId);
        Assert.Equal(masterConn, writeConn);

        var readConn = router.GetConnectionString(DatabaseQueryIntent.ReadOnly, tenantId);
        Assert.Equal(replicaConn, readConn);

        // Fallback router without replica
        var singleNodeRouter = new TenantReadReplicaRouter(masterConn);
        Assert.False(singleNodeRouter.HasDedicatedReplica);
        var fallbackReadConn = singleNodeRouter.GetConnectionString(DatabaseQueryIntent.ReadOnly, tenantId);
        Assert.Equal(masterConn, fallbackReadConn);
    }

    [Fact]
    public void TenantColdStorageArchiver_CompressesAndRestoresRecordsWithSha256Checksum()
    {
        var tenantId = Guid.NewGuid();
        var sampleHistoricalRecords = new List<HistoricalLogItem>
        {
            new("SessionStarted", "استاد سپهری وارد کلاس شد", DateTime.UtcNow.AddYears(-1)),
            new("AttendanceMarked", "هنرجو آوا کاظمی حاضر", DateTime.UtcNow.AddYears(-1)),
            new("SessionFinalized", "جلسه شماره ۱۲ نهایی شد", DateTime.UtcNow.AddYears(-1))
        };

        var manifest = TenantColdStorageArchiver.CreateColdStorageArchive(
            tenantId,
            "HistoricalLogs",
            sampleHistoricalRecords,
            DateTime.UtcNow.AddMonths(-6)
        );

        Assert.Equal(3, manifest.RecordCount);
        Assert.Equal(tenantId, manifest.TenantId);
        Assert.NotNull(manifest.ChecksumSha256);
        Assert.Equal(64, manifest.ChecksumSha256.Length);
        Assert.True(manifest.CompressedZipData.Length > 0);

        // Restore
        var restored = TenantColdStorageArchiver.RestoreFromColdStorage<HistoricalLogItem>(manifest);
        Assert.Equal(3, restored.Count);
        Assert.Equal("SessionStarted", restored[0].Action);
        Assert.Equal("جلسه شماره ۱۲ نهایی شد", restored[2].Description);
    }

    [Fact]
    public void TenantColdStorageArchiver_ThrowsOnChecksumMismatch()
    {
        var tenantId = Guid.NewGuid();
        var records = new List<HistoricalLogItem> { new("Test", "Desc", DateTime.UtcNow) };

        var manifest = TenantColdStorageArchiver.CreateColdStorageArchive(tenantId, "TestEntity", records, DateTime.UtcNow);

        // Corrupt data
        var corruptedData = (byte[])manifest.CompressedZipData.Clone();
        corruptedData[0] ^= 0xFF;

        var corruptedManifest = manifest with { CompressedZipData = corruptedData };

        Assert.Throws<InvalidOperationException>(() =>
            TenantColdStorageArchiver.RestoreFromColdStorage<HistoricalLogItem>(corruptedManifest)
        );
    }

    public sealed record HistoricalLogItem(string Action, string Description, DateTime TimestampUtc);
}
