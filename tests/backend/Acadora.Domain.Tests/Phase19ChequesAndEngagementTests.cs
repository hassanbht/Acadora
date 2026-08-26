using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase19ChequesAndEngagementTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void SayadCheque_Lifecycle_TransitionsFromReceivedToClearedOrBounced()
    {
        // Arrange
        var payerId = Guid.NewGuid();
        var amount = Money.FromTomans(5_000_000); // 50,000,000 Rials

        // Act 1: Create Valid Cheque (16 digits)
        var chequeResult = SayadCheque.Create(
            _tenantId,
            payerId,
            "1234567890123456",
            "بانک ملت",
            amount,
            DateOnly.FromDateTime(DateTime.UtcNow.AddMonths(2)));

        Assert.True(chequeResult.IsSuccess);
        var cheque = chequeResult.Value;
        Assert.Equal(ChequeStatus.Received, cheque.Status);

        // Act 2: Transition to InCollection
        var inColResult = cheque.MarkInCollection();
        Assert.True(inColResult.IsSuccess);
        Assert.Equal(ChequeStatus.InCollection, cheque.Status);

        // Act 3: Transition to Cleared
        var clearedResult = cheque.MarkCleared();
        Assert.True(clearedResult.IsSuccess);
        Assert.Equal(ChequeStatus.Cleared, cheque.Status);
        Assert.NotNull(cheque.ClearedAtUtc);

        // Act 4: Invalid Sayad ID (less than 16 digits)
        var invalidSayadResult = SayadCheque.Create(
            _tenantId,
            payerId,
            "12345",
            "بانک ملی",
            amount,
            DateOnly.FromDateTime(DateTime.UtcNow));

        Assert.True(invalidSayadResult.IsFailure);
        Assert.Equal("cheque.invalid_sayad_id", invalidSayadResult.Error.Code);
    }

    [Fact]
    public void StudentWallet_TopUpAndPayInvoice_UpdatesBalanceCorrectly()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var wallet = StudentWallet.Create(_tenantId, studentId);
        Assert.Equal(0, wallet.Balance.Rials);

        // Act 1: TopUp 10,000,000 Rials (1,000,000 Tomans)
        var topUpResult = wallet.TopUp(Money.FromTomans(1_000_000), "REF-ONLINE-101");
        Assert.True(topUpResult.IsSuccess);
        Assert.Equal(10_000_000L, wallet.Balance.Rials);
        Assert.Equal(1_000_000L, wallet.Balance.ToTomans());

        // Act 2: Pay Invoice of 4,000,000 Rials (400,000 Tomans)
        var invoiceId = Guid.NewGuid();
        var payResult = wallet.PayInvoice(invoiceId, Money.FromTomans(400_000));
        Assert.True(payResult.IsSuccess);
        Assert.Equal(6_000_000L, wallet.Balance.Rials);
        Assert.Equal(600_000L, wallet.Balance.ToTomans());

        // Assert: 2 transactions recorded in wallet
        Assert.Equal(2, wallet.Transactions.Count);
    }

    [Fact]
    public void StudentWallet_PayInvoice_ThrowsErrorOnInsufficientBalance()
    {
        // Arrange
        var wallet = StudentWallet.Create(_tenantId, Guid.NewGuid());
        wallet.TopUp(Money.FromTomans(200_000)); // 2,000,000 Rials balance

        // Act: Attempt to pay 5,000,000 Rials (500,000 Tomans)
        var payResult = wallet.PayInvoice(Guid.NewGuid(), Money.FromTomans(500_000));

        // Assert
        Assert.True(payResult.IsFailure);
        Assert.Equal("wallet.insufficient_balance", payResult.Error.Code);
        Assert.Equal(2_000_000L, wallet.Balance.Rials); // Balance remains intact
    }

    [Fact]
    public void AbandonedRegistrationFollowUp_EnforcesAntiSpamMax3Messages()
    {
        // Arrange
        var lead = AbandonedRegistrationLead.Create(
            _tenantId,
            "کیان بهتویی",
            "09121112233",
            Guid.NewGuid(),
            AbandonedStage.Payment);

        Assert.True(lead.CanSendFollowUp());
        Assert.Equal(0, lead.MessagesSentCount);

        // Step 1: Follow-up message 1
        lead.RecordFollowUpSent(DateTime.UtcNow);
        Assert.Equal(1, lead.MessagesSentCount);
        Assert.True(lead.CanSendFollowUp());

        // Step 2: Follow-up message 2
        lead.RecordFollowUpSent(DateTime.UtcNow.AddDays(1));
        Assert.Equal(2, lead.MessagesSentCount);
        Assert.True(lead.CanSendFollowUp());

        // Step 3: Follow-up message 3 (Hit the limit)
        lead.RecordFollowUpSent(DateTime.UtcNow.AddDays(3));
        Assert.Equal(3, lead.MessagesSentCount);
        Assert.Equal(AbandonedLeadStatus.MaxAttemptsReached, lead.Status);

        // Step 4: Cannot send 4th message (Anti-spam guard active)
        Assert.False(lead.CanSendFollowUp());
    }

    [Fact]
    public void NotificationAudienceSegmenter_FiltersDebtorsAndCourseCategoryAccurately()
    {
        // Arrange
        var segmenter = new NotificationAudienceSegmenter();
        var branchA = Guid.NewGuid();
        var artCategory = Guid.NewGuid();
        var musicCategory = Guid.NewGuid();

        var members = new[]
        {
            new AudienceMember(Guid.NewGuid(), "آراد بهتویی", "0912111", "Student", branchA, artCategory, OutstandingDebtRials: 15_000_000),
            new AudienceMember(Guid.NewGuid(), "سارا راد", "0912222", "Student", branchA, musicCategory, OutstandingDebtRials: 0),
            new AudienceMember(Guid.NewGuid(), "استاد رفیعی", "0912333", "Teacher", branchA, null, OutstandingDebtRials: 0)
        };

        // 1. Filter only debtors
        var debtors = segmenter.FilterAudience(members, new AudienceSegmentFilter(HasDebtOnly: true));
        Assert.Single(debtors);
        Assert.Equal("آراد بهتویی", debtors[0].FullName);

        // 2. Filter Art category students
        var artStudents = segmenter.FilterAudience(members, new AudienceSegmentFilter(CourseCategoryId: artCategory));
        Assert.Single(artStudents);
        Assert.Equal("آراد بهتویی", artStudents[0].FullName);

        // 3. Filter Teachers
        var teachers = segmenter.FilterAudience(members, new AudienceSegmentFilter(Role: "Teacher"));
        Assert.Single(teachers);
        Assert.Equal("استاد رفیعی", teachers[0].FullName);
    }
}
