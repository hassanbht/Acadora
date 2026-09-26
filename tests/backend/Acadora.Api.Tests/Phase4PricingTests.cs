using Acadora.Api.Payments;
using Acadora.Api.Registration;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;

namespace Acadora.Api.Tests;

/// <summary>Phase 4 — pure discount selection (sibling / referral / coupon / manual) and the online payment amount rule.</summary>
public class Phase4PricingTests
{
    private static readonly DateTime Now = new(2026, 9, 26, 8, 0, 0, DateTimeKind.Utc);
    private static readonly Guid Actor = Guid.NewGuid();

    private static RegistrationPricingInput Input(int siblings = 0, string? referralText = null, ReferralCandidate? referral = null, RegistrationError? referralError = null,
        string? coupon = null, Coupon? couponEntity = null, long? manual = null, string? reason = null, bool canManual = false, bool allowDiscount = true) =>
        new(Money.FromRials(80_000_000), Money.FromRials(5_000_000), Money.FromRials(3_000_000), allowDiscount, true,
            coupon, couponEntity, manual, reason, canManual, Actor, RegistrationPaymentPlan.Full, null, false, Now,
            siblings, siblings > 1 ? "siblings:x" : null, referralText, referral, referralError);

    [Theory]
    [InlineData(0, 0)]
    [InlineData(1, 0)]
    [InlineData(2, 8_000_000)]   // 2nd child: 10% of the 80,000,000-rial tuition (fees are not discounted)
    [InlineData(3, 12_000_000)]  // 3rd+ child: 15%
    [InlineData(5, 12_000_000)]
    public void Sibling_RuleByActiveChildCount_OnTuitionOnly(int activeChildren, long expectedDiscount)
    {
        var q = RegistrationPricing.Calculate(Input(siblings: activeChildren)).Value;
        Assert.Equal(expectedDiscount, q.Discount.Rials);
        Assert.Equal(expectedDiscount == 0 ? RegistrationDiscountKind.None : RegistrationDiscountKind.Sibling, q.Snapshot.DiscountKind);
        if (expectedDiscount > 0) Assert.Equal("siblings:x", q.Snapshot.DiscountSource);
    }

    [Fact]
    public void Sibling_NotApplied_WhenCourseDisallowsDiscounts()
    {
        Assert.Equal(0, RegistrationPricing.Calculate(Input(siblings: 3, allowDiscount: false)).Value.Discount.Rials);
    }

    [Fact]
    public void Referral_Valid_PercentOfTuition_SnapshotKeepsPercentAndSource()
    {
        var referral = new ReferralCandidate(Guid.NewGuid(), "REF-1", 10m);
        var q = RegistrationPricing.Calculate(Input(referralText: "REF-1", referral: referral)).Value;
        Assert.Equal(RegistrationDiscountKind.Referral, q.Snapshot.DiscountKind);
        Assert.Equal(8_000_000, q.Discount.Rials);
        Assert.Equal(10m, q.Snapshot.DiscountPercent);
        Assert.Equal($"referral:{referral.Id}", q.Snapshot.DiscountSource);
        Assert.Same(referral, q.Referral); // usage is counted only when the referral is the applied discount
    }

    [Fact]
    public void Referral_InvalidFromWorkflow_IsReported_NotSilentlyIgnored()
    {
        var error = new RegistrationError("registration.referral_already_used", "x", 409);
        Assert.Equal("registration.referral_already_used", RegistrationPricing.Calculate(Input(referralText: "REF-1", referralError: error)).Error!.Code);
    }

    [Fact]
    public void LargestEligibleDiscountWins_NoStacking_ManualOverrides()
    {
        var coupon = Coupon.Create(Guid.NewGuid(), "OFF5", "پنج درصد", DiscountType.Percentage, 5, Now.AddDays(-1), Now.AddDays(1)).Value; // 5% of 88M = 4.4M
        var withSibling = RegistrationPricing.Calculate(Input(siblings: 2, coupon: "OFF5", couponEntity: coupon)).Value;
        Assert.Equal(RegistrationDiscountKind.Sibling, withSibling.Snapshot.DiscountKind);   // 8M sibling beats the 4.4M coupon
        Assert.Null(withSibling.Coupon);                                                      // coupon usage is not consumed
        Assert.Equal(8_000_000, withSibling.Discount.Rials);

        var manual = RegistrationPricing.Calculate(Input(siblings: 3, manual: 1_000_000, reason: "مصوبه مدیر", canManual: true)).Value;
        Assert.Equal(RegistrationDiscountKind.Manual, manual.Snapshot.DiscountKind);           // explicit, authorized override
        Assert.Equal(1_000_000, manual.Discount.Rials);

        Assert.Equal("registration.single_discount_only", RegistrationPricing.Calculate(Input(referralText: "R", referral: new ReferralCandidate(Guid.NewGuid(), "R", 10m), coupon: "OFF5", couponEntity: coupon)).Error!.Code);
    }

    [Fact]
    public void OnlineAmount_FamilyPaysDueNow_CollectorMayPayPartial_NeverAboveRemaining()
    {
        var invoice = Invoice.Create(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), "INV-T-1").Value;
        invoice.AddItem("شهریه", Money.FromRials(90_000));
        invoice.AddInstallment(new Installment(invoice.TenantId, invoice.Id, 1, Now, Money.FromRials(30_000)));
        invoice.AddInstallment(new Installment(invoice.TenantId, invoice.Id, 2, Now.AddDays(30), Money.FromRials(30_000)));
        invoice.AddInstallment(new Installment(invoice.TenantId, invoice.Id, 3, Now.AddDays(60), Money.FromRials(30_000)));
        invoice.Issue(Now.AddDays(60));

        Assert.Equal(30_000, OnlinePaymentService.AmountToCharge(invoice, 1, isCollector: false).Rials);        // family: first installment
        Assert.Equal(30_000, OnlinePaymentService.AmountToCharge(invoice, 90_000, isCollector: false).Rials);   // cannot choose more either
        Assert.Equal(12_345, OnlinePaymentService.AmountToCharge(invoice, 12_345, isCollector: true).Rials);    // collector partial
        Assert.Equal(30_000, OnlinePaymentService.AmountToCharge(invoice, 999_999, isCollector: true).Rials);   // above remaining → due now
    }
}
