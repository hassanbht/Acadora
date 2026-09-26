using Acadora.Infrastructure.Services;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;

namespace Acadora.Domain.Tests;

/// <summary>Phase 4 — refund accounting, payment attempt guards, registration edit/contract rules, contract lifecycle, student number.</summary>
public class Phase4DomainTests
{
    private static readonly Guid Tenant = Guid.NewGuid();
    private static readonly Guid Actor = Guid.NewGuid();
    private static readonly DateTime Now = new(2026, 9, 26, 8, 0, 0, DateTimeKind.Utc);

    private static Invoice PaidInvoice(long total, long paid)
    {
        var invoice = Invoice.Create(Tenant, Guid.NewGuid(), Guid.NewGuid(), "INV-P4").Value;
        invoice.AddItem("شهریه", Money.FromRials(total));
        invoice.Issue(Now.AddDays(7));
        if (paid > 0) invoice.RecordPayment(Money.FromRials(paid), Now);
        return invoice;
    }

    private static RegistrationApplication NewRegistration()
    {
        var catalog = new RegistrationCatalogSnapshot(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), null, Guid.NewGuid(), null, "دوره", "سطح", "کلاس", null);
        var price = new RegistrationPriceSnapshot(Money.FromRials(1_000), Money.Zero, Money.Zero, Money.Zero, RegistrationDiscountKind.None, null, null, null, null,
            RegistrationPaymentPlan.Full, 1);
        return RegistrationApplication.Create(Tenant, "REG-P4", Guid.NewGuid(), RegistrationChannel.Staff, Actor, null, catalog, price, "k", "h", Now).Value;
    }

    [Fact]
    public void Refund_ReducesNetPaid_TracksRefundedTotal_RecomputesStatus()
    {
        var invoice = PaidInvoice(1_000, 1_000);
        Assert.True(invoice.RecordRefund(Money.FromRials(400), Now).IsSuccess);
        Assert.Equal(600, invoice.PaidAmount.Rials);
        Assert.Equal(400, invoice.RefundedAmount.Rials);
        Assert.Equal(400, invoice.RemainingAmount.Rials);
        Assert.Equal(InvoiceStatus.PartiallyPaid, invoice.Status);
        Assert.True(invoice.RecordRefund(Money.FromRials(600), Now).IsSuccess);
        Assert.Equal(InvoiceStatus.Refunded, invoice.Status);
        Assert.Equal(0, invoice.PaidAmount.Rials);
        Assert.Equal(1_000, invoice.RefundedAmount.Rials);
    }

    [Fact]
    public void Refund_CannotExceedNetPaid_OrApplyToUnpaidOrCancelledInvoices()
    {
        Assert.Equal("refund.limit_exceeded", PaidInvoice(1_000, 300).RecordRefund(Money.FromRials(301), Now).Error.Code);
        Assert.Equal("refund.amount_invalid", PaidInvoice(1_000, 300).RecordRefund(Money.Zero, Now).Error.Code);
        var draft = Invoice.Create(Tenant, Guid.NewGuid(), Guid.NewGuid(), "INV-D").Value;
        Assert.True(draft.RecordRefund(Money.FromRials(1), Now).IsFailure);
        var cancelled = PaidInvoice(1_000, 0);
        cancelled.Cancel("x");
        Assert.True(cancelled.RecordRefund(Money.FromRials(1), Now).IsFailure);
        // A fully refunded invoice can be cancelled (nothing is held any more).
        var refunded = PaidInvoice(1_000, 1_000);
        refunded.RecordRefund(Money.FromRials(1_000), Now);
        Assert.True(refunded.Cancel("registration cancelled after refund").IsSuccess);
    }

    [Fact]
    public void PaymentAttempt_SettlesOnce_FailsOnlyWhilePending_Expires()
    {
        var attempt = PaymentTransaction.Initiate(Tenant, Guid.NewGuid(), Money.FromRials(100), "key").Value;
        Assert.True(attempt.Verify("TRK", "REF").IsSuccess);
        Assert.Equal("payment.already_processed", attempt.Verify("TRK2", "REF2").Error.Code);
        Assert.True(attempt.MarkFailed("late failure").IsFailure); // a settled payment is never downgraded
        Assert.Equal(PaymentStatus.Verified, attempt.Status);

        var pending = PaymentTransaction.Initiate(Tenant, Guid.NewGuid(), Money.FromRials(100), "key2").Value;
        Assert.True(pending.Expire().IsSuccess);
        Assert.Equal(PaymentStatus.Cancelled, pending.Status);
        Assert.True(pending.Expire().IsFailure);
        var failing = PaymentTransaction.Initiate(Tenant, Guid.NewGuid(), Money.FromRials(100), "key3").Value;
        Assert.True(failing.MarkFailed("gateway declined").IsSuccess);
        Assert.Equal("gateway declined", failing.FailureReason);
    }

    [Fact]
    public void Registration_Notes_EditableUntilTerminal_Audited()
    {
        var r = NewRegistration();
        Assert.True(r.UpdateNotes("یادداشت", Actor, Now).IsSuccess);
        Assert.Equal("یادداشت", r.Notes);
        Assert.Contains(r.History(), h => h.Note == "notes_updated");
        r.Cancel(Actor, "انصراف", Now);
        Assert.Equal("registration.not_editable", r.UpdateNotes("بعد از لغو", Actor, Now).Error.Code);
    }

    [Fact]
    public void Registration_Pricing_ChangeableOnlyBeforeInvoice()
    {
        var r = NewRegistration();
        r.SendForApproval(Actor, Now);
        var plan = new RegistrationPriceSnapshot(r.BasePrice, r.RegistrationFee, r.MaterialFee, r.DiscountAmount, r.DiscountKind, null, null, null, null,
            RegistrationPaymentPlan.Installments, 2);
        Assert.True(r.ChangePricing(plan, Actor, Now).IsSuccess);
        Assert.Equal(RegistrationPaymentPlan.Installments, r.PaymentPlan);
        r.AwaitPayment(Guid.NewGuid(), Actor, Now);
        Assert.Equal("registration.not_editable", r.ChangePricing(plan with { Plan = RegistrationPaymentPlan.Full, InstallmentCount = 1 }, Actor, Now).Error.Code);
    }

    [Fact]
    public void Registration_ContractLink_Once_AndAwaitContract_IsPendingCompletion()
    {
        var r = NewRegistration();
        var contractId = Guid.NewGuid();
        Assert.True(r.LinkContract(contractId).IsSuccess);
        Assert.True(r.LinkContract(Guid.NewGuid()).IsFailure);
        Assert.True(r.AwaitContract(Actor, Now).IsSuccess);
        Assert.Equal(RegistrationApplicationStatus.PendingPayment, r.Status);
        Assert.Null(r.InvoiceId);
    }

    [Fact]
    public void Contract_Lifecycle_Guarded_SignedIsImmutable_SnapshotAndSeal()
    {
        var contract = DigitalEnrollmentContract.CreateForRegistration(Tenant, Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), "REG-1405-AB",
            "registration_contract", 3, "متن نسخه ۳", "هنرجو", null, "کلاس", "مدرس", 1_000, 100, 900, Now).Value;
        Assert.Equal(ContractStatus.PendingSignature, contract.Status);
        Assert.Equal(3, contract.TemplateVersion);
        Assert.Equal("متن نسخه ۳", contract.TermsAndConditionsText);
        var sealBefore = contract.Sha256IntegrityHash;
        Assert.Equal("contract.signature_required", contract.SignRegistrationContract("x", Guid.NewGuid(), Actor, Now).Error.Code);
        Assert.True(contract.SignRegistrationContract("data:image/png;base64,AAAAAAAAAAAAAAAA", Guid.NewGuid(), Actor, Now).IsSuccess);
        Assert.NotEqual(sealBefore, contract.Sha256IntegrityHash);
        Assert.Equal("contract.not_signable", contract.SignRegistrationContract("data:image/png;base64,BBBBBBBBBBBBBBBB", Guid.NewGuid(), Actor, Now).Error.Code);
        Assert.True(contract.DeclineRegistrationContract("x", Guid.NewGuid(), Now).IsFailure);
        Assert.True(contract.CancelRegistrationContract("x", Now).IsFailure);
        Assert.True(contract.SignContract("sig", "0012345678").IsFailure); // legacy signing path cannot overwrite it
    }

    [Fact]
    public void StudentNumber_AssignedOnce_Formatted()
    {
        var profile = StudentProfile.Create(Tenant, Guid.NewGuid()).Value;
        Assert.Null(profile.StudentNumber);
        Assert.True(profile.AssignStudentNumber(123).IsSuccess);
        Assert.Equal("S-000123", profile.StudentNumber);
        Assert.Equal("student.number_immutable", profile.AssignStudentNumber(124).Error.Code);
        Assert.True(StudentProfile.Create(Tenant, Guid.NewGuid()).Value.AssignStudentNumber(0).IsFailure);
    }

    [Fact]
    public void SiblingRule_SingleSource()
    {
        Assert.Equal(0m, FinanceService.SiblingDiscountPercent(1));
        Assert.Equal(10m, FinanceService.SiblingDiscountPercent(2));
        Assert.Equal(15m, FinanceService.SiblingDiscountPercent(4));
        Assert.Equal(1_500, new FinanceService().CalculateSiblingDiscount(3, Money.FromRials(10_000)).Rials);
    }

    [Fact]
    public void SizPayKeyData_Parser_RejectsMalformedInput()
    {
        Assert.Empty(SizPayOptions.ParseKeyData("X0003abc"));
        Assert.Empty(SizPayOptions.ParseKeyData("V0005abc"));        // length beyond the string
        Assert.Equal(new[] { "abc", "de" }, SizPayOptions.ParseKeyData("V0003abc002de"));
    }
}
