using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase7FinanceTests
{
    [Fact]
    public void AppendOnlyLedger_TracksRunningBalanceAndReverseEntry()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        // 1. Create Billing Account
        var accountResult = BillingAccount.Create(tenantId, BillingAccountOwnerType.Student, studentId, "حساب مالی هنرجو");
        Assert.True(accountResult.IsSuccess);
        var account = accountResult.Value;
        Assert.Equal(0, account.Balance.Rials);

        // 2. Deposit / Payment (Credit: +1,000,000 Tomans = 10,000,000 Rials)
        var creditEntry = account.RecordTransaction(
            LedgerEntryType.Credit,
            Money.FromTomans(1_000_000),
            LedgerCategory.Payment,
            "واریز اولیه شهریه").Value;

        Assert.Equal(10_000_000, account.Balance.Rials);
        Assert.Equal(10_000_000, creditEntry.BalanceAfter.Rials);

        // 3. Tuition Fee (Debit: -300,000 Tomans = 3,000,000 Rials)
        var debitEntry = account.RecordTransaction(
            LedgerEntryType.Debit,
            Money.FromTomans(300_000),
            LedgerCategory.Tuition,
            "شهریه ترم بهار").Value;

        Assert.Equal(7_000_000, account.Balance.Rials);
        Assert.Equal(7_000_000, debitEntry.BalanceAfter.Rials);

        // 4. Reverse debitEntry due to accounting error (Invariant Rule #5: Reverse Entry)
        var reverseResult = account.ReverseEntry(debitEntry, "اصلاح مبلغ اشتباه ثبت‌شده");
        Assert.True(reverseResult.IsSuccess);
        var reverseEntry = reverseResult.Value;

        // Balance restored back to 10,000,000 Rials
        Assert.Equal(10_000_000, account.Balance.Rials);
        Assert.Equal(LedgerEntryType.Credit, reverseEntry.EntryType);
        Assert.Equal(debitEntry.CorrelationId, reverseEntry.CorrelationId); // Correlated
        Assert.Equal(3, account.LedgerEntries.Count); // Strictly Append-Only (3 entries total)
    }

    [Fact]
    public void Invoice_NumberingAndLifecycle_CalculatesRemainingAndPaidStates()
    {
        var tenantId = Guid.NewGuid();
        var accountId = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        // 1. Invoice Number format check
        var invoiceNumber = Invoice.FormatInvoiceNumber(1405, 12);
        Assert.Equal("INV-1405-0012", invoiceNumber);

        // 2. Create Invoice
        var invoiceResult = Invoice.Create(tenantId, accountId, studentId, invoiceNumber, initialDiscount: Money.FromTomans(100_000));
        Assert.True(invoiceResult.IsSuccess);
        var invoice = invoiceResult.Value;
        Assert.Equal(InvoiceStatus.Draft, invoice.Status);

        // 3. Add Line Items (Tuition: 2M Tomans, Kit: 500k Tomans)
        invoice.AddItem("شهریه دوره آبرنگ", Money.FromTomans(2_000_000), quantity: 1, itemType: InvoiceItemType.Tuition);
        invoice.AddItem("کیت رنگ و قلم‌مو", Money.FromTomans(500_000), quantity: 1, itemType: InvoiceItemType.Kit);

        // Total = 2.5M - 100k discount = 2.4M Tomans (24,000,000 Rials)
        Assert.Equal(24_000_000, invoice.TotalAmount.Rials);
        Assert.Equal(24_000_000, invoice.RemainingAmount.Rials);

        // 4. Issue Invoice
        var issueResult = invoice.Issue(DateTime.UtcNow.AddDays(15));
        Assert.True(issueResult.IsSuccess);
        Assert.Equal(InvoiceStatus.Issued, invoice.Status);

        // 5. Partial Payment (10,000,000 Rials)
        invoice.RecordPayment(Money.FromRials(10_000_000), DateTime.UtcNow);
        Assert.Equal(InvoiceStatus.PartiallyPaid, invoice.Status);
        Assert.Equal(14_000_000, invoice.RemainingAmount.Rials);

        // 6. Final Payment (Remaining 14,000,000 Rials)
        invoice.RecordPayment(Money.FromRials(14_000_000), DateTime.UtcNow);
        Assert.Equal(InvoiceStatus.Paid, invoice.Status);
        Assert.Equal(0, invoice.RemainingAmount.Rials);
    }

    [Fact]
    public void FinanceService_GenerateInstallments_EnforcesExactSumEqualityWithRemainderAdjustment()
    {
        var service = new FinanceService();
        var tenantId = Guid.NewGuid();
        var accountId = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        var invoice = Invoice.Create(tenantId, accountId, studentId, "INV-1405-0005").Value;
        // Non-divisible amount by 3: 10,000,001 Rials
        invoice.AddItem("پکیج کامل", Money.FromRials(10_000_001), quantity: 1);
        invoice.Issue(DateTime.UtcNow.AddDays(30));

        Assert.Equal(10_000_001, invoice.RemainingAmount.Rials);

        // Generate 3 Installments
        var result = service.GenerateInstallments(invoice, installmentCount: 3, firstDueDateUtc: DateTime.UtcNow.AddDays(10), intervalDays: 30);
        Assert.True(result.IsSuccess);
        var installments = result.Value;

        Assert.Equal(3, installments.Count);
        Assert.Equal(3_333_333, installments[0].Amount.Rials);
        Assert.Equal(3_333_333, installments[1].Amount.Rials);
        Assert.Equal(3_333_335, installments[2].Amount.Rials); // Last installment absorbed remainder (+2 Rials)

        // Exact sum equality check (Must equal 10,000,001 Rials exactly!)
        var totalInstallmentsRials = installments.Sum(i => i.Amount.Rials);
        Assert.Equal(invoice.RemainingAmount.Rials, totalInstallmentsRials);

        // Due dates spaced by 30 days
        Assert.Equal(installments[0].DueDateUtc.AddDays(30), installments[1].DueDateUtc);
        Assert.Equal(installments[0].DueDateUtc.AddDays(60), installments[2].DueDateUtc);
    }

    [Fact]
    public void Coupon_And_SiblingDiscount_AppliesDiscountRulesAccurately()
    {
        var service = new FinanceService();
        var tenantId = Guid.NewGuid();
        var now = DateTime.UtcNow;

        // 1. Percentage Coupon with Max Cap (20% with max 300,000 Tomans)
        var couponResult = Coupon.Create(
            tenantId,
            code: "NOROOZ1405",
            title: "تخفیف نوروزی",
            discountType: DiscountType.Percentage,
            value: 20m,
            validFromUtc: now.AddDays(-1),
            validUntilUtc: now.AddDays(10),
            maxUsages: 50,
            maxDiscount: Money.FromTomans(300_000),
            minInvoiceAmount: Money.FromTomans(500_000));

        Assert.True(couponResult.IsSuccess);
        var coupon = couponResult.Value;

        // 20% on 2,000,000 Tomans is 400,000 Tomans, but capped at 300,000 Tomans (3,000,000 Rials)
        var discountOn2M = coupon.ValidateAndCalculateDiscount(Money.FromTomans(2_000_000), now);
        Assert.True(discountOn2M.IsSuccess);
        Assert.Equal(3_000_000, discountOn2M.Value.Rials);

        // Below minimum invoice amount -> Must Fail
        var belowMin = coupon.ValidateAndCalculateDiscount(Money.FromTomans(300_000), now);
        Assert.True(belowMin.IsFailure);
        Assert.Equal("coupon.min_amount_not_met", belowMin.Error.Code);

        // 2. Sibling Discounts (1st = 0%, 2nd = 10%, 3rd+ = 15%)
        var tuition = Money.FromTomans(2_000_000); // 20M Rials

        var singleChildDiscount = service.CalculateSiblingDiscount(1, tuition);
        Assert.Equal(0, singleChildDiscount.Rials);

        var secondChildDiscount = service.CalculateSiblingDiscount(2, tuition);
        Assert.Equal(2_000_000, secondChildDiscount.Rials); // 10% = 200,000 Tomans

        var thirdChildDiscount = service.CalculateSiblingDiscount(3, tuition);
        Assert.Equal(3_000_000, thirdChildDiscount.Rials); // 15% = 300,000 Tomans
    }
}
