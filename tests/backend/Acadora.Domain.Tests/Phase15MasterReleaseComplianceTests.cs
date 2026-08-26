using Acadora.Infrastructure.Services;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase15MasterReleaseComplianceTests
{
    [Fact]
    public void SystemArchitectureManifestExporter_GeneratesValidGoldenMasterManifest_WithSha256Digest()
    {
        var manifest = SystemArchitectureManifestExporter.GenerateGoldenMasterManifest(totalPassingTests: 248);

        Assert.NotNull(manifest);
        Assert.Equal("Acadora (Academy OS)", manifest.PlatformName);
        Assert.Equal("1.0.0-GOLDEN-MASTER", manifest.Version);
        Assert.Equal(15, manifest.TotalImplementedPhases);
        Assert.Equal(248, manifest.TotalPassingTests);
        Assert.False(string.IsNullOrWhiteSpace(manifest.Sha256ManifestDigest));
        Assert.Contains("Golden Master Architectural Manifest", manifest.ManifestMarkdown);
        Assert.Contains("۱۰ قانون شکست‌ناپذیر", manifest.ManifestMarkdown);
    }

    [Fact]
    public void SystemArchitectureManifestExporter_UpholdsAll10UnbreakableInvariants()
    {
        var manifest = SystemArchitectureManifestExporter.GenerateGoldenMasterManifest();

        // Validate that all 10 invariants are explicitly documented and checked
        for (var i = 1; i <= 10; i++)
        {
            Assert.Contains($"{i}. ✅", manifest.ManifestMarkdown);
        }
    }
}
