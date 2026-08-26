using Acadora.Infrastructure.Services;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase3GrowthEnterpriseTests
{
    [Fact]
    public void CrmAndMarketingEngine_ScoresLeads_AndTransitionsStages()
    {
        var engine = new CrmAndMarketingEngine();
        var lead = new LeadEntryModel(
            Id: Guid.NewGuid(),
            TenantId: Guid.NewGuid(),
            FullName: "بردیا فرهمند",
            MobilePhone: PhoneNumber.Create("09121112233").Value,
            CourseInterestId: Guid.NewGuid(),
            Stage: LeadPipelineStage.New,
            Utm: new UtmTrackingData("Instagram", "cpc", "summer_art_1405", null, null),
            LeadScore: 10,
            CreatedAtUtc: DateTime.UtcNow
        );

        // Score with 2 interactions and trial attended
        int score = engine.CalculateLeadScore(lead, interactionCount: 2, attendedTrial: true);
        Assert.True(score >= 70); // 10 base + 15 insta + 20 interaction + 40 trial = 85

        var enrolledLead = engine.TransitionStage(lead, LeadPipelineStage.Converted);
        Assert.Equal(LeadPipelineStage.Converted, enrolledLead.Stage);
        Assert.Null(enrolledLead.LostReason);
    }

    [Fact]
    public void CorporateBillingEngine_CalculatesSplits_AndGeneratesConsolidatedInvoice()
    {
        var engine = new CorporateBillingEngine();
        var terms = new CorporateContractTerms(
            OrganizationId: Guid.NewGuid(),
            OrganizationName: "شرکت فناوران همراه",
            EmployerSubsidyPercentage: 0.70m, // 70% paid by company
            MaxSubsidyCapPerEmployee: Money.FromTomans(3000000)
        );

        var enrollments = new List<(Guid StudentId, string EmployeeName, Guid CourseId, Money Price)>
        {
            (Guid.NewGuid(), "علی رضایی", Guid.NewGuid(), Money.FromTomans(3500000)),
            (Guid.NewGuid(), "نرگس کریمی", Guid.NewGuid(), Money.FromTomans(2000000))
        };

        var consolidated = engine.GenerateConsolidatedInvoice(terms, "CORP-INV-1405-01", enrollments);

        Assert.Equal(2, consolidated.TotalEmployeesCount);
        Assert.Equal(Money.FromTomans(5500000).Rials, consolidated.TotalTuitionAmount.Rials);
        Assert.True(consolidated.TotalEmployerPayable.Rials > 0);
        Assert.True(consolidated.TotalEmployeePayable.Rials > 0);
        Assert.Equal(consolidated.TotalTuitionAmount.Rials, consolidated.TotalEmployerPayable.Rials + consolidated.TotalEmployeePayable.Rials);
    }

    [Fact]
    public void MultiBranchClearing_ExecutesTransfer_AndCalculatesInterBranchNetBalance()
    {
        var engine = new MultiBranchClearingEngine();
        var tenantId = Guid.NewGuid();
        var branchA = Guid.NewGuid();
        var branchB = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        var transfer = engine.ExecuteBranchTransfer(
            tenantId: tenantId,
            studentId: studentId,
            sourceBranchId: branchA,
            destinationBranchId: branchB,
            currentWalletBalance: Money.FromTomans(800000),
            currentSessionCredits: 5
        );

        Assert.NotNull(transfer.ClearingReferenceNumber);
        Assert.StartsWith("CLR-", transfer.ClearingReferenceNumber);

        var settlement = engine.SettleInterBranchAccounts(branchA, branchB, new List<BranchTransferClearingRecord> { transfer });
        Assert.Equal(1, settlement.TotalTransfersCount);
        Assert.Equal(Money.FromTomans(800000).Rials, settlement.NetReceivableOrPayable.Rials);
    }

    [Fact]
    public void EcosystemAndPkiEngine_ValidatesApiKeys_VerifiesWebhooks_AndSignsContracts()
    {
        var engine = new EcosystemAndPkiEngine();

        // 1. Scoped API Key Validation
        var apiKey = new ApiKeyDefinition("KEY-123", "HASH", Guid.NewGuid(), new List<string> { "attendance:read", "finance:write" }, true, DateTime.UtcNow.AddDays(30));
        Assert.True(engine.ValidateApiKeyScope(apiKey, "finance:write"));
        Assert.False(engine.ValidateApiKeyScope(apiKey, "admin:delete"));

        // 2. Webhook HMAC-SHA256 Signature
        string payload = "{\"event\":\"payment.settled\",\"amount\":35000000}";
        string secret = "WEBHOOK_SECRET_KEY_9988";
        string sig = engine.GenerateWebhookHmacSignature(payload, secret);
        Assert.True(engine.VerifyWebhookSignature(payload, sig, secret));
        Assert.False(engine.VerifyWebhookSignature(payload, "invalid_sig", secret));

        // 3. PKI Contract Digital Signature
        var pkiDoc = engine.SignContractDocument(Guid.NewGuid(), Guid.NewGuid(), "0012345678", "متن رسمی قرارداد آموزشی ترم پاییز", "PKI-CERT-CERT-2026-X509");
        Assert.NotNull(pkiDoc.DocumentSha256Hash);
        Assert.Equal(64, pkiDoc.DocumentSha256Hash.Length);
        Assert.NotNull(pkiDoc.PkiDigitalSignatureHex);
    }
}
