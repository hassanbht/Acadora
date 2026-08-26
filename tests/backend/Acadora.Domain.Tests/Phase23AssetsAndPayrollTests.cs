using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase23AssetsAndPayrollTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void EquipmentLoanRecord_CalculatesOverdueFineAccurately()
    {
        // Arrange
        var assetId = Guid.NewGuid();
        var borrowerId = Guid.NewGuid();
        var borrowedDate = new DateOnly(2026, 8, 10);
        var dueDate = new DateOnly(2026, 8, 20);
        var dailyFine = Money.FromTomans(50_000); // 500,000 Rials daily

        var loan = EquipmentLoanRecord.Create(
            _tenantId,
            assetId,
            borrowerId,
            borrowedDate,
            dueDate,
            Money.FromTomans(1_000_000)).Value;

        // Act 1: Returned 5 days late (August 25)
        var returnDate = new DateOnly(2026, 8, 25);
        var fineResult = loan.CompleteReturn(returnDate, dailyFine);

        // Assert
        Assert.True(fineResult.IsSuccess);
        Assert.Equal(AssetLoanStatus.Returned, loan.Status);
        Assert.Equal(2_500_000L, loan.OverdueFinePaid.Rials); // 5 days * 500,000 = 2,500,000 Rials
        Assert.Equal(250_000L, loan.OverdueFinePaid.ToTomans());

        // Act 2: Returned on time (August 19) -> 0 fine
        var onTimeLoan = EquipmentLoanRecord.Create(
            _tenantId, assetId, borrowerId, borrowedDate, dueDate, Money.FromTomans(500_000)).Value;
        onTimeLoan.CompleteReturn(new DateOnly(2026, 8, 19), dailyFine);
        Assert.Equal(0, onTimeLoan.OverdueFinePaid.Rials);
    }

    [Fact]
    public void TeacherPayrollTaxCalculator_Deducts10PercentTaxAndComputesNetPayable()
    {
        // Arrange
        var calculator = new TeacherPayrollTaxCalculator();
        var teacherId = Guid.NewGuid();
        var grossAmount = Money.FromTomans(10_000_000); // 100,000,000 Rials
        var insuranceAmount = Money.FromTomans(500_000); // 5,000,000 Rials

        // Act
        var payslip = calculator.CalculateMonthlyPayslip(
            _tenantId,
            teacherId,
            year: 1405,
            month: 5,
            totalFinalizedSessions: 20,
            grossPayable: grossAmount,
            insuranceDeduction: insuranceAmount);

        // Assert
        Assert.Equal(100_000_000L, payslip.GrossPayable.Rials);
        Assert.Equal(10_000_000L, payslip.TaxDeduction10Percent.Rials); // 10% of 100M = 10M Rials
        Assert.Equal(1_000_000L, payslip.TaxDeduction10Percent.ToTomans());
        Assert.Equal(5_000_000L, payslip.InsuranceDeduction.Rials);
        Assert.Equal(85_000_000L, payslip.NetPayableAmount.Rials); // 100M - 10M - 5M = 85M Rials
        Assert.Equal(8_500_000L, payslip.NetPayableAmount.ToTomans());
    }

    [Fact]
    public void LedgerIntegrityVerifier_ValidatesBalancedLedgerAndDetectsDiscrepancies()
    {
        // Arrange
        var verifier = new LedgerIntegrityVerifier();
        var accountResult = BillingAccount.Create(_tenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "حساب شهریه هنرجو");
        Assert.True(accountResult.IsSuccess);
        var account = accountResult.Value;

        // Record balanced transactions (Credit first to add balance, then Debit)
        account.RecordTransaction(LedgerEntryType.Credit, Money.FromTomans(5_000_000), LedgerCategory.Payment, "پرداخت آنلاین شهریه");
        account.RecordTransaction(LedgerEntryType.Debit, Money.FromTomans(5_000_000), LedgerCategory.Tuition, "بدهکاری شهریه");

        // Act 1: Verify balanced
        var balancedReport = verifier.VerifyLedgerIntegrity(account.LedgerEntries);
        Assert.True(balancedReport.IsBalanced);
        Assert.Equal(0, balancedReport.DiscrepancyRials);
        Assert.Equal(2, balancedReport.TotalEntriesAudited);

        // Act 2: Unbalanced ledger (add extra credit)
        account.RecordTransaction(LedgerEntryType.Credit, Money.FromTomans(2_000_000), LedgerCategory.Payment, "واریز مازاد");
        var unbalancedReport = verifier.VerifyLedgerIntegrity(account.LedgerEntries);
        Assert.False(unbalancedReport.IsBalanced);
        Assert.Equal(20_000_000L, unbalancedReport.DiscrepancyRials); // 20M Rials difference
    }
}
