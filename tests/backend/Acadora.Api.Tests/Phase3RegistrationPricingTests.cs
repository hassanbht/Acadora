using Acadora.Api.Registration;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;

namespace Acadora.Api.Tests;

/// <summary>Phase 3 — pure pricing / discount / installment rules (server is the only price source).</summary>
public class Phase3RegistrationPricingTests
{
    private static readonly DateTime Now = new(2026, 9, 26, 8, 0, 0, DateTimeKind.Utc);
    private static readonly Guid Actor = Guid.NewGuid();

    private static RegistrationPricingInput Input(string? coupon = null, Coupon? couponEntity = null, long? manual = null, string? reason = null,
        bool canManual = false, RegistrationPaymentPlan plan = RegistrationPaymentPlan.Full, int? count = null, bool canPayLater = false,
        bool allowDiscount = true, bool allowInstallment = true) =>
        new(Money.FromRials(80_000_000), Money.FromRials(5_000_000), Money.FromRials(3_000_000), allowDiscount, allowInstallment,
            coupon, couponEntity, manual, reason, canManual, Actor, plan, count, canPayLater, Now);

    [Fact]
    public void FullPlan_NoDiscount_FinalIsSubtotal_DueNowIsFinal()
    {
        var q = RegistrationPricing.Calculate(Input()).Value;
        Assert.Equal(88_000_000, q.Final.Rials);
        Assert.Equal(88_000_000, q.AmountDueForApproval.Rials);
        Assert.Empty(q.Installments);
    }

    [Fact]
    public void Coupon_IsCappedAndRecorded_ManualNeedsAuthorityAndReason()
    {
        var coupon = Coupon.Create(Guid.NewGuid(), "OFF10", "ده درصد", DiscountType.Percentage, 10, Now.AddDays(-1), Now.AddDays(1), maxDiscount: Money.FromRials(5_000_000)).Value;
        var q = RegistrationPricing.Calculate(Input("OFF10", coupon)).Value;
        Assert.Equal(5_000_000, q.Discount.Rials); // 10% = 8.8M capped at 5M
        Assert.Equal(RegistrationDiscountKind.Coupon, q.Snapshot.DiscountKind);

        Assert.Equal("registration.manual_discount_forbidden", RegistrationPricing.Calculate(Input(manual: 1_000, reason: "x y z")).Error!.Code);
        Assert.Equal("registration.discount_reason_required", RegistrationPricing.Calculate(Input(manual: 1_000, canManual: true)).Error!.Code);
        Assert.Equal("registration.single_discount_only", RegistrationPricing.Calculate(Input("OFF10", coupon, 1_000, "دلیل", true)).Error!.Code);
        Assert.Equal("registration.discount_not_allowed", RegistrationPricing.Calculate(Input(manual: 1_000, reason: "دلیل", canManual: true, allowDiscount: false)).Error!.Code);
        var manual = RegistrationPricing.Calculate(Input(manual: 8_000_000, reason: "تخفیف همکار", canManual: true)).Value;
        Assert.Equal(80_000_000, manual.Final.Rials);
        Assert.Equal(Actor, manual.Snapshot.DiscountAuthorizedByUserId);
    }

    [Fact]
    public void ExpiredOrExhaustedCoupon_IsRejected()
    {
        var expired = Coupon.Create(Guid.NewGuid(), "OLD", "قدیمی", DiscountType.FixedAmount, 1_000, Now.AddDays(-10), Now.AddDays(-1)).Value;
        Assert.Equal("registration.coupon_invalid", RegistrationPricing.Calculate(Input("OLD", expired)).Error!.Code);
        Assert.Equal("registration.coupon_invalid", RegistrationPricing.Calculate(Input("MISSING")).Error!.Code);
    }

    [Theory]
    [InlineData(2)]
    [InlineData(3)]
    [InlineData(7)]
    [InlineData(12)]
    public void Installments_SumExactly_PositiveAmounts_IncreasingDueDates_FirstDueNow(int count)
    {
        var q = RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.Installments, count: count)).Value;
        Assert.Equal(count, q.Installments.Count);
        Assert.Equal(q.Final.Rials, q.Installments.Sum(i => i.Amount.Rials));
        Assert.All(q.Installments, i => Assert.True(i.Amount.Rials > 0));
        Assert.Equal(Now, q.Installments[0].DueDateUtc);
        Assert.Equal(q.Installments[0].Amount, q.AmountDueForApproval);
        Assert.Null(RegistrationPricing.ValidatePlan(q.Final, q.Installments));
    }

    [Fact]
    public void Installments_InvalidCount_NotAllowedByCourse_AndPlanValidationCatchesTampering()
    {
        Assert.Equal("registration.installment_count_invalid", RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.Installments, count: 1)).Error!.Code);
        Assert.Equal("registration.installment_count_invalid", RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.Installments, count: 13)).Error!.Code);
        Assert.Equal("registration.installments_not_allowed", RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.Installments, count: 3, allowInstallment: false)).Error!.Code);

        var total = Money.FromRials(1_000);
        Assert.Equal("registration.installment_sum_mismatch", RegistrationPricing.ValidatePlan(total,
            [new InstallmentPlanItem(1, Now, Money.FromRials(500)), new InstallmentPlanItem(2, Now.AddDays(30), Money.FromRials(499))])!.Code);
        Assert.Equal("registration.installment_amount_invalid", RegistrationPricing.ValidatePlan(total,
            [new InstallmentPlanItem(1, Now, Money.FromRials(1_000)), new InstallmentPlanItem(2, Now.AddDays(30), Money.Zero)])!.Code);
        Assert.Equal("registration.installment_due_dates_invalid", RegistrationPricing.ValidatePlan(total,
            [new InstallmentPlanItem(1, Now, Money.FromRials(500)), new InstallmentPlanItem(2, Now, Money.FromRials(500))])!.Code);
    }

    [Fact]
    public void PayLater_IsAStaffException_AndDueNowIsZero()
    {
        Assert.Equal("registration.pay_later_forbidden", RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.PayLater)).Error!.Code);
        var q = RegistrationPricing.Calculate(Input(plan: RegistrationPaymentPlan.PayLater, canPayLater: true)).Value;
        Assert.Equal(0, q.AmountDueForApproval.Rials);
        Assert.Equal(88_000_000, q.Final.Rials);
    }
}
