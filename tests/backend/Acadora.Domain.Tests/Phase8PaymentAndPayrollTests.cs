using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase8PaymentAndPayrollTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public async Task PayPingGateway_CurrencyConversionAndVerification_BehavesAccurately()
    {
        // Arrange
        var gateway = new PayPingGateway();
        var rialsAmount = Money.FromRials(50_000_000); // 50,000,000 Rials = 5,000,000 Tomans

        // Act - Unit conversion
        var tomans = PayPingGateway.ConvertRialsToTomans(rialsAmount);
        var backToRials = PayPingGateway.ConvertTomansToRials(tomans);

        // Assert conversion
        Assert.Equal(5_000_000, tomans);
        Assert.Equal(50_000_000, backToRials.Rials);

        // Act - Gateway Intent & Verification
        var meta = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), "09123456789", "شهریه نقاشی");
        var intentResult = await gateway.CreatePaymentIntentAsync(rialsAmount, "https://acadora.ir/callback", meta, "TEST-API-KEY", isSandbox: true);
        var verifyResult = await gateway.VerifyPaymentAsync(intentResult.Value.Authority, rialsAmount, "TEST-API-KEY", isSandbox: true);

        // Assert
        Assert.True(intentResult.IsSuccess);
        Assert.Contains(intentResult.Value.Authority, intentResult.Value.RedirectUrl);
        Assert.True(verifyResult.IsSuccess);
        Assert.True(verifyResult.Value.IsSuccess);
        Assert.Equal(50_000_000, verifyResult.Value.PaidAmount.Rials);
        Assert.False(string.IsNullOrEmpty(verifyResult.Value.TrackingCode));
    }

    [Fact]
    public async Task PayPingSandboxGateway_SimulatesSuccessfulPaymentAndVerification()
    {
        // Arrange
        var sandbox = new PayPingSandboxGateway();
        var amount = Money.FromTomans(1_200_000);
        var meta = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid());

        // Act
        var intent = await sandbox.CreatePaymentIntentAsync(amount, "https://acadora.ir/callback", meta, "DUMMY");
        var verify = await sandbox.VerifyPaymentAsync(intent.Value.Authority, amount, "DUMMY");

        // Assert
        Assert.True(intent.IsSuccess);
        Assert.True(verify.IsSuccess);
        Assert.StartsWith("SB-TRK-", verify.Value.TrackingCode);
        Assert.StartsWith("SB-REF-", verify.Value.ReferenceId);
        Assert.Equal(1_200_000, verify.Value.PaidAmount.ToTomans());
    }

    [Fact]
    public void ManualPaymentReceipt_ApprovalAndRejectionFlow_TransitionsProperly()
    {
        // Arrange
        var invoiceId = Guid.NewGuid();
        var billingAccountId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var staffId = Guid.NewGuid();
        var amount = Money.FromTomans(800_000);

        // Act - Submit Receipt
        var receipt = ManualPaymentReceipt.Submit(
            _tenantId,
            invoiceId,
            billingAccountId,
            studentId,
            amount,
            ManualPaymentMethod.CardToCard,
            trackingNumber: "TRK-987654321",
            paidAtUtc: DateTime.UtcNow.AddHours(-1),
            cardLast4Digits: "6037",
            receiptAttachmentPath: "/receipts/2026/08/fish-01.jpg",
            notes: "واریز به کارت خانم محمدی");

        // Assert Submission
        Assert.True(receipt.IsSuccess);
        Assert.Equal(ManualReceiptStatus.PendingApproval, receipt.Value.Status);
        Assert.Equal("TRK-987654321", receipt.Value.TrackingNumber);
        Assert.Equal("6037", receipt.Value.CardLast4Digits);

        // Act - Approve Receipt
        var approvalResult = receipt.Value.Approve(staffId, DateTime.UtcNow);

        // Assert Approval
        Assert.True(approvalResult.IsSuccess);
        Assert.Equal(ManualReceiptStatus.Approved, receipt.Value.Status);
        Assert.Equal(staffId, receipt.Value.ReviewedByStaffPersonId);

        // Act - Reject on already approved should fail
        var rejectResult = receipt.Value.Reject(staffId, "رد شد", DateTime.UtcNow);
        Assert.True(rejectResult.IsFailure);
    }

    [Fact]
    public void Expense_CreationAndStatusTransitions_BehavesCorrectly()
    {
        // Arrange
        var staffId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var amount = Money.FromTomans(3_500_000);

        // Act - Create Expense
        var expense = Expense.Create(
            _tenantId,
            "خرید بوم و رنگ روغن برای کارگاه",
            ExpenseCategory.Materials,
            amount,
            DateTime.UtcNow,
            staffId,
            branchId,
            "خرید ملزومات نقاشی ماه شهریور");

        // Assert
        Assert.True(expense.IsSuccess);
        Assert.Equal(ExpenseStatus.Approved, expense.Value.Status);
        Assert.Equal(ExpenseCategory.Materials, expense.Value.Category);
        Assert.Equal(3_500_000, expense.Value.Amount.ToTomans());

        // Act - Mark Paid
        expense.Value.MarkPaid();
        Assert.Equal(ExpenseStatus.Paid, expense.Value.Status);

        // Act - Cancel
        expense.Value.Cancel();
        Assert.Equal(ExpenseStatus.Cancelled, expense.Value.Status);
    }

    [Fact]
    public void RefundRecord_Creation_EnforcesValidation()
    {
        // Arrange
        var invoiceId = Guid.NewGuid();
        var billingAccountId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var staffId = Guid.NewGuid();
        var correlationId = Guid.NewGuid();

        // Act - Valid Refund
        var validRefund = RefundRecord.Create(
            _tenantId,
            invoiceId,
            billingAccountId,
            studentId,
            Money.FromTomans(500_000),
            "انصراف از جلسه آخر کارگاه انیمیشن",
            staffId,
            correlationId);

        // Act - Invalid Refund with empty reason
        var invalidRefund = RefundRecord.Create(
            _tenantId,
            invoiceId,
            billingAccountId,
            studentId,
            Money.FromTomans(500_000),
            "",
            staffId,
            correlationId);

        // Assert
        Assert.True(validRefund.IsSuccess);
        Assert.Equal(500_000, validRefund.Value.Amount.ToTomans());
        Assert.Equal(RefundStatus.Completed, validRefund.Value.Status);
        Assert.Equal(correlationId, validRefund.Value.CorrelationId);

        Assert.True(invalidRefund.IsFailure);
        Assert.Equal("refund.reason_empty", invalidRefund.Error.Code);
    }

    [Fact]
    public void TeacherPayrollCalculator_PerSessionModel_CalculatesAccurately()
    {
        // Arrange
        var calculator = new TeacherPayrollCalculator();
        var teacherId = Guid.NewGuid();
        var periodId = Guid.NewGuid();

        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.PerSession,
            perSessionRate: Money.FromTomans(450_000)).Value;

        var sessions = new List<PayrollSessionItemInput>
        {
            new(Guid.NewGuid(), Guid.NewGuid(), "طراحی کاراکتر ۱", DateTime.UtcNow.AddDays(-12), 90, 6, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true),
            new(Guid.NewGuid(), Guid.NewGuid(), "طراحی کاراکتر ۱", DateTime.UtcNow.AddDays(-8), 90, 7, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true),
            new(Guid.NewGuid(), Guid.NewGuid(), "طراحی کاراکتر ۱", DateTime.UtcNow.AddDays(-4), 90, 6, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true)
        };

        // Act
        var result = calculator.CalculatePayslip(_tenantId, periodId, contract, sessions);

        // Assert
        Assert.True(result.IsSuccess);
        var payslip = result.Value;
        Assert.Equal(TeacherPayrollModel.PerSession, payslip.PayrollModel);
        Assert.Equal(3, payslip.TotalSessionsCount);
        Assert.Equal(270, payslip.TotalMinutes);
        Assert.Equal(3 * 450_000, payslip.GrossAmount.ToTomans()); // 1,350,000 Tomans
        Assert.Equal(0, payslip.PendingUnconfirmedSessionsCount);
        Assert.Equal(3, payslip.LineItems.Count);
    }

    [Fact]
    public void TeacherPayrollCalculator_PerHourModel_CalculatesAccuratelyFromMinutes()
    {
        // Arrange
        var calculator = new TeacherPayrollCalculator();
        var teacherId = Guid.NewGuid();
        var periodId = Guid.NewGuid();

        // 300,000 Tomans per hour (60 minutes)
        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.PerHour,
            perHourRate: Money.FromTomans(300_000)).Value;

        var sessions = new List<PayrollSessionItemInput>
        {
            new(Guid.NewGuid(), Guid.NewGuid(), "انیمیشن دوبعدی", DateTime.UtcNow.AddDays(-10), 90, 5, Money.FromTomans(200_000), IsFinalized: true, IsTeacherConfirmed: true), // 1.5 hours = 450,000 T
            new(Guid.NewGuid(), Guid.NewGuid(), "انیمیشن دوبعدی", DateTime.UtcNow.AddDays(-5), 120, 5, Money.FromTomans(200_000), IsFinalized: true, IsTeacherConfirmed: true)   // 2.0 hours = 600,000 T
        };

        // Act
        var result = calculator.CalculatePayslip(_tenantId, periodId, contract, sessions);

        // Assert
        Assert.True(result.IsSuccess);
        var payslip = result.Value;
        Assert.Equal(210, payslip.TotalMinutes);
        Assert.Equal(1_050_000, payslip.GrossAmount.ToTomans()); // 450,000 + 600,000 = 1,050,000 Tomans
    }

    [Fact]
    public void TeacherPayrollCalculator_PercentageOfRevenue_CalculatesFromTuitionPerSession()
    {
        // Arrange
        var calculator = new TeacherPayrollCalculator();
        var teacherId = Guid.NewGuid();
        var periodId = Guid.NewGuid();

        // 40% of session revenue
        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.PercentageOfRevenue,
            revenueSharePercentage: 40m).Value;

        // Session 1: 10 students * 100,000 T = 1,000,000 T revenue -> 40% = 400,000 T
        // Session 2: 8 students * 100,000 T = 800,000 T revenue -> 40% = 320,000 T
        var sessions = new List<PayrollSessionItemInput>
        {
            new(Guid.NewGuid(), Guid.NewGuid(), "مجسمه‌سازی کودکان", DateTime.UtcNow.AddDays(-10), 60, 10, Money.FromTomans(100_000), IsFinalized: true, IsTeacherConfirmed: true),
            new(Guid.NewGuid(), Guid.NewGuid(), "مجسمه‌سازی کودکان", DateTime.UtcNow.AddDays(-5), 60, 8, Money.FromTomans(100_000), IsFinalized: true, IsTeacherConfirmed: true)
        };

        // Act
        var result = calculator.CalculatePayslip(_tenantId, periodId, contract, sessions);

        // Assert
        Assert.True(result.IsSuccess);
        var payslip = result.Value;
        Assert.Equal(720_000, payslip.GrossAmount.ToTomans()); // 400,000 + 320,000 Tomans
    }

    [Fact]
    public void TeacherPayrollCalculator_EnforcesSessionConfirmationGate_SeparatesUnconfirmedSessions()
    {
        // Arrange (Invariant Gate Rule)
        var calculator = new TeacherPayrollCalculator();
        var teacherId = Guid.NewGuid();
        var periodId = Guid.NewGuid();

        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.PerSession,
            perSessionRate: Money.FromTomans(500_000)).Value;

        var sessions = new List<PayrollSessionItemInput>
        {
            // Session 1: Finalized AND Teacher Confirmed -> Included in payout
            new(Guid.NewGuid(), Guid.NewGuid(), "نقاشی آبرنگ", DateTime.UtcNow.AddDays(-10), 90, 8, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true),
            // Session 2: Finalized but NOT Confirmed by Teacher -> Must NOT be included in payout (Gate block)
            new(Guid.NewGuid(), Guid.NewGuid(), "نقاشی آبرنگ", DateTime.UtcNow.AddDays(-5), 90, 8, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: false),
            // Session 3: Not Finalized -> Ignored completely
            new(Guid.NewGuid(), Guid.NewGuid(), "نقاشی آبرنگ", DateTime.UtcNow.AddDays(-1), 90, 8, Money.FromTomans(150_000), IsFinalized: false, IsTeacherConfirmed: false)
        };

        // Act
        var result = calculator.CalculatePayslip(_tenantId, periodId, contract, sessions);

        // Assert - Only 1 session paid, 1 session marked as PendingUnconfirmed
        Assert.True(result.IsSuccess);
        var payslip = result.Value;
        Assert.Equal(1, payslip.TotalSessionsCount);
        Assert.Equal(500_000, payslip.GrossAmount.ToTomans()); // Only session 1
        Assert.Equal(1, payslip.PendingUnconfirmedSessionsCount); // Session 2 is unconfirmed
        Assert.Single(payslip.LineItems);
    }

    [Fact]
    public void TeacherPayslip_AdjustmentsAndApprovalFlow_CalculatesNetAmountAccurately()
    {
        // Arrange
        var payslip = TeacherPayslip.Create(
            _tenantId,
            Guid.NewGuid(),
            Guid.NewGuid(),
            Guid.NewGuid(),
            TeacherPayrollModel.PerSession,
            grossAmount: Money.FromTomans(10_000_000),
            totalSessions: 10,
            totalMinutes: 900,
            pendingUnconfirmedSessions: 0);

        var staffId = Guid.NewGuid();

        // Act - Apply Adjustments (Bonus, Deduction, Tax, Insurance)
        var bonus = Money.FromTomans(1_000_000);
        var deduction = Money.FromTomans(200_000);
        var tax = Money.FromTomans(800_000);
        var insurance = Money.FromTomans(500_000);

        payslip.ApplyAdjustments(bonus, deduction, tax, insurance);

        // Assert Net Calculation
        // Gross (10M) + Bonus (1M) - Deduction (200k) - Tax (800k) - Insurance (500k) = 9,500,000 Tomans
        Assert.Equal(9_500_000, payslip.NetAmount.ToTomans());

        // Act - Approve & Pay
        var approveResult = payslip.Approve(staffId, DateTime.UtcNow);
        Assert.True(approveResult.IsSuccess);
        Assert.Equal(PayslipStatus.Approved, payslip.Status);

        var payResult = payslip.MarkPaid(DateTime.UtcNow);
        Assert.True(payResult.IsSuccess);
        Assert.Equal(PayslipStatus.Paid, payslip.Status);
    }
}
