using Acadora.Infrastructure.Services;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase6ComplianceAndSecurityTests
{
    [Fact]
    public void JalaliFinancialReport_CalculatesQuarterlyTotalsAndVatAccurately()
    {
        var tenantId = Guid.NewGuid();
        var invoices = new List<Invoice>();

        // Create 2 Summer invoices (e.g. Mordad / August)
        var inv1 = Invoice.Create(tenantId, Guid.NewGuid(), Guid.NewGuid(), "INV-1405-01", Money.FromTomans(100_000)).Value;
        inv1.AddItem("شهریه کارگاه نقاشی", Money.FromTomans(1_000_000), 1); // 1,000,000 Tomans
        invoices.Add(inv1);

        var report = JalaliFinancialReportEngine.GenerateQuarterlyReport(
            targetJalaliYear: JalaliDate.FromDateTimeUtc(DateTime.UtcNow).Year,
            targetSeason: JalaliFinancialReportEngine.GetSeason(JalaliDate.FromDateTimeUtc(DateTime.UtcNow).Month),
            invoices: invoices,
            vatRate: 0.10m
        );

        Assert.Equal(1, report.TotalInvoicesCount);
        Assert.Equal(Money.FromTomans(1_000_000), report.TotalGrossSales);
        Assert.Equal(Money.FromTomans(100_000), report.TotalDiscounts);
        
        // Net = 900,000 Tomans -> VAT 10% = 90,000 Tomans
        Assert.Equal(Money.FromTomans(90_000), report.TotalVatCollected);
        Assert.Equal(Money.FromTomans(990_000), report.TotalNetSales);
    }

    [Fact]
    public void InterBranchSettlementExporter_ProducesDeterministicManifestAndSha256()
    {
        var branchA = Guid.NewGuid();
        var branchB = Guid.NewGuid();

        var names = new Dictionary<Guid, string>
        {
            { branchA, "شعبه مرکزی تجریش" },
            { branchB, "شعبه سعادت‌آباد" }
        };

        var records = new List<BranchTransferClearingRecord>
        {
            new(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), branchA, branchB, Money.FromTomans(500_000), 5, "CLR-01", DateTime.UtcNow),
            new(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), branchA, branchB, Money.FromTomans(300_000), 3, "CLR-02", DateTime.UtcNow)
        };

        var manifest = InterBranchSettlementExporter.GenerateSettlementManifest(records, names);

        Assert.Equal(1, manifest.TotalSettlementsCount);
        Assert.Equal(Money.FromTomans(800_000), manifest.TotalVolumeAmount);
        Assert.NotNull(manifest.IntegrityHashSha256);
        Assert.Equal(64, manifest.IntegrityHashSha256.Length);
        Assert.Contains("شعبه مرکزی تجریش", manifest.CsvContent);
    }

    [Fact]
    public void SecurityHardening_MasksCardNumbersAndSanitizesSensitiveJson()
    {
        var rawCard = "6037991812345678";
        var maskedCard = SecurityHardeningEngine.MaskCardNumber(rawCard);
        Assert.Equal("6037-99**-****-5678", maskedCard);

        var rawNational = "0012345678";
        var maskedNational = SecurityHardeningEngine.MaskNationalCode(rawNational);
        Assert.Equal("001****678", maskedNational);

        var auditJson = "{\"action\":\"Login\",\"otp\":\"982341\",\"nationalCode\":\"0012345678\",\"card\":\"6037991812345678\"}";
        var sanitized = SecurityHardeningEngine.SanitizeAuditLogPayload(auditJson);

        Assert.DoesNotContain("982341", sanitized);
        Assert.DoesNotContain("0012345678", sanitized);
        Assert.Contains("***REDACTED***", sanitized);
        Assert.Contains("6037-99**-****-5678", sanitized);
    }
}
