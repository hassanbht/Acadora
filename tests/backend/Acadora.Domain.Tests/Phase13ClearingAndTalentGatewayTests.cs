using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase13ClearingAndTalentGatewayTests
{
    private readonly IClock _clock = new FakeClock();

    [Fact]
    public void MultiBranchClearingSettlementEngine_GeneratesDoubleEntryClearingVoucher_WithValidParameters()
    {
        var engine = new MultiBranchClearingSettlementEngine();
        var tenantId = Guid.NewGuid();
        var branchA = Guid.NewGuid();
        var branchB = Guid.NewGuid();
        var settlementAmount = Money.FromTomans(1_500_000);

        var result = engine.GenerateClearingVoucher(
            tenantId,
            branchA,
            branchB,
            settlementAmount,
            "سهم استاد مشترک کارگاه انیمیشن ترم تابستان",
            _clock);

        Assert.True(result.IsSuccess);
        var voucher = result.Value;
        Assert.Equal(tenantId, voucher.TenantId);
        Assert.Equal(branchA, voucher.SourceBranchId);
        Assert.Equal(branchB, voucher.DestinationBranchId);
        Assert.Equal(settlementAmount, voucher.Amount);
        Assert.StartsWith("CLR-", voucher.ReferenceCode);
    }

    [Fact]
    public void MultiBranchClearingSettlementEngine_RejectsSameBranchSettlement()
    {
        var engine = new MultiBranchClearingSettlementEngine();
        var tenantId = Guid.NewGuid();
        var branchA = Guid.NewGuid();

        var result = engine.GenerateClearingVoucher(
            tenantId,
            branchA,
            branchA,
            Money.FromTomans(500_000),
            "تسویه داخلی",
            _clock);

        Assert.True(result.IsFailure);
        Assert.Equal("clearing.same_branch", result.Error.Code);
    }

    [Fact]
    public void NationalArtTalentDiscoveryGateway_AllowsSyndication_WhenParentConsentGranted()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var artworkId = Guid.NewGuid();

        var result = NationalArtTalentDiscoveryGateway.CurateForNationalExhibition(
            tenantId,
            studentId,
            "آوا کاظمی",
            MediaConsentScope.FullMarketing,
            artworkId,
            "غروب در بیشه‌زار آبرنگ",
            "آبرنگ روی مقوای اشتنباخ",
            "نقاشی کودک و نوجوان",
            _clock);

        Assert.True(result.IsSuccess);
        var entry = result.Value;
        Assert.Equal("غروب در بیشه‌زار آبرنگ", entry.ArtTitle);
        Assert.False(string.IsNullOrWhiteSpace(entry.VerificationHash));
        Assert.StartsWith("https://acadora.ir/festival/verify/", entry.CertificateUrl);
    }

    [Fact]
    public void NationalArtTalentDiscoveryGateway_BlocksSyndication_WhenParentConsentDenied()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var artworkId = Guid.NewGuid();

        var result = NationalArtTalentDiscoveryGateway.CurateForNationalExhibition(
            tenantId,
            studentId,
            "سارا راد",
            MediaConsentScope.None,
            artworkId,
            "طراحی کاراکتر دیجیتال",
            "دیجیتال پینتینگ",
            "انیمیشن",
            _clock);

        Assert.True(result.IsFailure);
        Assert.Equal("talent.consent_denied", result.Error.Code);
    }

    private class FakeClock : IClock
    {
        public DateTime UtcNow => new(2026, 8, 26, 14, 0, 0, DateTimeKind.Utc);
    }
}
