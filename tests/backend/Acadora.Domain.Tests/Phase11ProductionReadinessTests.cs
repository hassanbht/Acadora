using Acadora.Infrastructure.Services;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase11ProductionReadinessTests
{
    [Fact]
    public void ProductionReadinessEngine_CertifiesAll10UnbreakableInvariants()
    {
        var scorecard = ProductionReadinessEngine.RunCompleteProductionAudit();

        Assert.Equal(10, scorecard.TotalInvariantsCount);
        Assert.Equal(10, scorecard.PassedInvariantsCount);
        Assert.Equal(100.0, scorecard.CompliancePercentage);
        Assert.True(scorecard.IsCertifiedForProduction);

        // Ensure all rules are marked compliant
        Assert.All(scorecard.InvariantResults, item => Assert.True(item.IsCompliant));
    }

    [Fact]
    public void SystemHealthComplianceExporter_ProducesComprehensiveMarkdownReport()
    {
        var scorecard = ProductionReadinessEngine.RunCompleteProductionAudit();
        var markdown = SystemHealthComplianceExporter.ExportMarkdownCertificate(scorecard);

        Assert.NotNull(markdown);
        Assert.Contains("گواهی رسمی انطباق معماری و آمادگی پروداکشن", markdown);
        Assert.Contains("100%", markdown);
        Assert.Contains("تأیید شده (Certified)", markdown);
        Assert.Contains("قوانین ده‌گانه شکست‌ناپذیر", markdown);
        Assert.Contains("tenant_id", markdown);
        Assert.Contains("numeric(18,0)", markdown);
    }
}
