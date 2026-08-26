using System.Security.Cryptography;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase21MarketingAndHardwareTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void CampaignRoiCalculator_CalculatesConversionRateAndLeadAttribution()
    {
        // Arrange
        var calculator = new CampaignRoiCalculator();
        var landingId = Guid.NewGuid();

        var lead1 = LandingLeadConversion.Create(_tenantId, landingId, "آراد بهتویی", "0912111", utmSource: "instagram", utmMedium: "story", utmCampaign: "summer_art");
        var lead2 = LandingLeadConversion.Create(_tenantId, landingId, "سارا راد", "0912222", utmSource: "instagram", utmMedium: "post", utmCampaign: "summer_art");
        var lead3 = LandingLeadConversion.Create(_tenantId, landingId, "کیان حسینی", "0912333", utmSource: "google", utmMedium: "cpc", utmCampaign: "search_animation");
        var lead4 = LandingLeadConversion.Create(_tenantId, landingId, "مریم تقوی", "0912444", utmSource: "instagram", utmMedium: "story", utmCampaign: "summer_art");

        // 2 students enrolled
        lead1.MarkEnrolled();
        lead3.MarkEnrolled();

        var leads = new[] { lead1, lead2, lead3, lead4 };

        // Act
        var report = calculator.CalculatePerformance(leads);

        // Assert
        Assert.Equal(4, report.TotalLeads);
        Assert.Equal(2, report.TotalEnrolled);
        Assert.Equal(50.0, report.ConversionRatePercentage);
        Assert.Equal(3, report.LeadsBySource["instagram"]);
        Assert.Equal(1, report.LeadsBySource["google"]);
    }

    [Fact]
    public void NfcCardBinding_ValidatesHexUidAndBindsToPerson()
    {
        // Arrange
        var personId = Guid.NewGuid();

        // Act 1: Valid Hex UID
        var validResult = NfcCardBinding.Create(_tenantId, personId, "04:A1:B2:C3:D4:E5:F6", "کارت تردد مستر");
        Assert.True(validResult.IsSuccess);
        var card = validResult.Value;
        Assert.Equal("04A1B2C3D4E5F6", card.CardHexUid);
        Assert.True(card.IsActive);

        // Act 2: Invalid Non-Hex UID
        var invalidResult = NfcCardBinding.Create(_tenantId, personId, "INVALID-CARD-UID-XYZ", "کارت نامعتبر");
        Assert.True(invalidResult.IsFailure);
        Assert.Equal("nfc.invalid_uid", invalidResult.Error.Code);
    }

    [Fact]
    public void NfcHardwareGateway_ProcessesCardScanAndGeneratesAccessEvent()
    {
        // Arrange
        var gateway = new NfcHardwareGateway();
        var studentPersonId = Guid.NewGuid();
        var validCard = NfcCardBinding.Create(_tenantId, studentPersonId, "04A1B2C3D4E5F6", "کارت هنرجو").Value;
        var registeredCards = new[] { validCard };

        // Act 1: Scan valid registered card
        var scan1 = gateway.ProcessCardScan("04:a1:b2:c3:d4:e5:f6", registeredCards);
        Assert.True(scan1.IsAuthorized);
        Assert.Equal(studentPersonId, scan1.PersonId);

        // Act 2: Scan unregistered card
        var scan2 = gateway.ProcessCardScan("11223344556677", registeredCards);
        Assert.False(scan2.IsAuthorized);
        Assert.Null(scan2.PersonId);
    }

    [Fact]
    public void PkiSignatureBridge_GeneratesAsymmetricSignatureAndVerifiesIntegrity()
    {
        // Arrange
        var bridge = new PkiSignatureBridge();
        using var rsa = RSA.Create(2048);
        var contractText = "متن رسمی قرارداد استخدام مدرس در آکادورا — سال تحصیلی ۱۴۰۵";

        // Act: Sign
        var signResult = bridge.SignDocument(contractText, rsa);

        // Assert
        Assert.NotNull(signResult.SignatureBase64);
        Assert.NotNull(signResult.ContentSha256Hash);

        // Verify with public key
        var isValid = bridge.VerifySignature(contractText, signResult.SignatureBase64, rsa);
        Assert.True(isValid);
    }

    [Fact]
    public void PkiSignatureBridge_DetectsDocumentTamperingAndRejectsSignature()
    {
        // Arrange
        var bridge = new PkiSignatureBridge();
        using var rsa = RSA.Create(2048);
        var originalText = "مبلغ حق‌التدریس: ۵۰,۰۰۰,۰۰۰ ریال";
        var tamperedText = "مبلغ حق‌التدریس: ۹۰,۰۰۰,۰۰۰ ریال"; // 1 character changed!

        // Act: Sign original
        var signResult = bridge.SignDocument(originalText, rsa);

        // Assert: Verification fails on tampered content
        var isTamperedValid = bridge.VerifySignature(tamperedText, signResult.SignatureBase64, rsa);
        Assert.False(isTamperedValid);
    }
}
