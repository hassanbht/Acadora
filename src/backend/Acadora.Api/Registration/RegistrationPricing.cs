using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;

namespace Acadora.Api.Registration;

/// <summary>A registration business error with its HTTP status (400 validation, 403, 404, 409, 422).</summary>
public sealed record RegistrationError(string Code, string Message, int Status, object? Details = null)
{
    public IResult ToHttp() => Results.Json(new { error = Code, message = Message, details = Details }, statusCode: Status);
}

/// <summary>Value-or-<see cref="RegistrationError"/> (the shared <c>Result</c> has no HTTP status).</summary>
public sealed class RegistrationResult<T>
{
    private RegistrationResult(T? value, RegistrationError? error) { ValueOrDefault = value; Error = error; }
    public T? ValueOrDefault { get; }
    public RegistrationError? Error { get; }
    public bool IsFailure => Error != null;
    public T Value => IsFailure ? throw new InvalidOperationException(Error!.Code) : ValueOrDefault!;
    public static RegistrationResult<T> Ok(T value) => new(value, null);
    public static implicit operator RegistrationResult<T>(T value) => new(value, null);
    public static implicit operator RegistrationResult<T>(RegistrationError error) => new(default, error);
}

public sealed record InstallmentPlanItem(int Number, DateTime DueDateUtc, Money Amount);

/// <summary>A referral code already validated by the workflow (existence, active, usage limit, not own family, new student, not used before).</summary>
public sealed record ReferralCandidate(Guid Id, string Code, decimal Percent);

/// <summary>The server-calculated price for one registration (the client never supplies any amount).</summary>
public sealed record RegistrationQuote(RegistrationPriceSnapshot Snapshot, IReadOnlyList<InstallmentPlanItem> Installments, Coupon? Coupon, ReferralCandidate? Referral = null)
{
    public Money Subtotal => Snapshot.Subtotal;
    public Money Discount => Snapshot.Discount;
    public Money Final => Snapshot.Subtotal - Snapshot.Discount;
    /// <summary>Amount that must be paid before the registration becomes Approved (policy: full / first installment / nothing).</summary>
    public Money AmountDueForApproval => Snapshot.Plan switch
    {
        RegistrationPaymentPlan.Full => Final,
        RegistrationPaymentPlan.Installments => Installments.Count > 0 ? Installments[0].Amount : Final,
        _ => Money.Zero
    };
}

public sealed record RegistrationPricingInput(
    Money BasePrice,
    Money RegistrationFee,
    Money MaterialFee,
    bool AllowDiscount,
    bool AllowInstallment,
    string? CouponCode,
    Coupon? Coupon,
    long? ManualDiscountRials,
    string? ManualDiscountReason,
    bool CanAuthorizeManualDiscount,
    Guid ActorUserId,
    RegistrationPaymentPlan Plan,
    int? InstallmentCount,
    bool CanUsePayLater,
    DateTime UtcNow,
    int ActiveSiblingCount = 0,
    string? SiblingSource = null,
    string? ReferralCodeText = null,
    ReferralCandidate? Referral = null,
    RegistrationError? ReferralError = null);

/// <summary>
/// Phase 3/4 pricing — pure and deterministic. Price source: the class's CourseOffering (base + registration fee +
/// material fee) or, for a class without an offering, the CourseLevel tuition (loaded by the caller).
/// <para><b>Discounts (one per registration, never stacked; all gated by <c>Course.AllowDiscount</c>):</b> a manual
/// discount (staff with <c>finance.invoices.manage</c>, reason required) is an explicit override and replaces the
/// automatic ones. Otherwise the server compares the eligible candidates — an entered coupon, an entered referral code
/// (validated by the workflow) and the automatic sibling rule (family's 2nd child 10%, 3rd+ 15% of tuition, siblings from
/// guardian links only) — and applies the largest. At most one explicit code (coupon or referral) per request.</para>
/// Payment plans: Full, Installments (Course.AllowInstallment, 2–12, remainder on the first installment, first due now,
/// then every 30 days) and PayLater (staff exception only).
/// </summary>
public static class RegistrationPricing
{
    public const int MinInstallments = 2;
    public const int MaxInstallments = 12;
    public const int InstallmentIntervalDays = 30;

    public static RegistrationResult<RegistrationQuote> Calculate(RegistrationPricingInput input)
    {
        var subtotal = input.BasePrice + input.RegistrationFee + input.MaterialFee;
        var hasCoupon = !string.IsNullOrWhiteSpace(input.CouponCode);
        var hasManual = input.ManualDiscountRials.HasValue && input.ManualDiscountRials.Value != 0;
        var hasReferral = !string.IsNullOrWhiteSpace(input.ReferralCodeText);

        if ((hasCoupon ? 1 : 0) + (hasManual ? 1 : 0) + (hasReferral ? 1 : 0) > 1)
            return new RegistrationError("registration.single_discount_only", "فقط یک نوع تخفیف (کد تخفیف، کد معرف یا تخفیف دستی) قابل اعمال است", 400);
        if ((hasCoupon || hasManual || hasReferral) && !input.AllowDiscount)
            return new RegistrationError("registration.discount_not_allowed", "برای این دوره تخفیف مجاز نیست", 422);

        var discount = Money.Zero;
        var kind = RegistrationDiscountKind.None;
        Guid? couponId = null;
        string? couponCode = null;
        string? reason = null;
        Guid? authorizedBy = null;
        decimal? percent = null;
        string? source = null;
        Coupon? appliedCoupon = null;
        ReferralCandidate? appliedReferral = null;

        if (!hasManual)
        {
            // Candidates (explicit codes are validated even when a larger automatic discount wins, so a bad code is reported).
            var candidates = new List<(RegistrationDiscountKind Kind, Money Amount, decimal? Percent, string? Source)>();
            if (hasCoupon)
            {
                if (input.Coupon == null)
                    return new RegistrationError("registration.coupon_invalid", "کد تخفیف معتبر نیست", 422);
                var calc = input.Coupon.ValidateAndCalculateDiscount(subtotal, input.UtcNow);
                if (calc.IsFailure)
                    return new RegistrationError("registration.coupon_invalid", calc.Error.Message, 422, new { couponError = calc.Error.Code });
                candidates.Add((RegistrationDiscountKind.Coupon, calc.Value > subtotal ? subtotal : calc.Value, null, $"coupon:{input.Coupon.Id}"));
            }
            if (hasReferral)
            {
                if (input.ReferralError != null) return input.ReferralError;
                if (input.Referral == null)
                    return new RegistrationError("registration.referral_invalid", "کد معرف معتبر نیست", 422);
                var amount = PercentOf(input.BasePrice, input.Referral.Percent);
                candidates.Add((RegistrationDiscountKind.Referral, amount > subtotal ? subtotal : amount, input.Referral.Percent, $"referral:{input.Referral.Id}"));
            }
            var siblingPercent = input.AllowDiscount ? FinanceService.SiblingDiscountPercent(input.ActiveSiblingCount) : 0m;
            if (siblingPercent > 0)
            {
                var amount = PercentOf(input.BasePrice, siblingPercent);
                if (amount.Rials > 0)
                    candidates.Add((RegistrationDiscountKind.Sibling, amount > subtotal ? subtotal : amount, siblingPercent, input.SiblingSource));
            }
            if (candidates.Count > 0)
            {
                // Largest benefit wins; on a tie the explicit code the family entered is kept.
                var best = candidates.OrderByDescending(c => c.Amount.Rials).ThenBy(c => c.Kind == RegistrationDiscountKind.Sibling ? 1 : 0).First();
                discount = best.Amount;
                kind = best.Kind;
                percent = best.Percent;
                source = best.Source;
                if (best.Kind == RegistrationDiscountKind.Coupon)
                {
                    appliedCoupon = input.Coupon;
                    couponId = input.Coupon!.Id;
                    couponCode = input.Coupon.Code;
                }
                else if (best.Kind == RegistrationDiscountKind.Referral)
                {
                    appliedReferral = input.Referral;
                    couponCode = input.Referral!.Code;
                }
            }
        }
        else if (hasManual)
        {
            if (!input.CanAuthorizeManualDiscount)
                return new RegistrationError("registration.manual_discount_forbidden", "اعمال تخفیف دستی فقط برای کارمند مجاز مالی ممکن است", 403);
            if (input.ManualDiscountRials!.Value < 0)
                return new RegistrationError("registration.discount_invalid", "مبلغ تخفیف نامعتبر است", 400);
            if (string.IsNullOrWhiteSpace(input.ManualDiscountReason) || input.ManualDiscountReason.Trim().Length < 3)
                return new RegistrationError("registration.discount_reason_required", "برای تخفیف دستی ثبت دلیل الزامی است", 400);
            var manual = Money.FromRials(input.ManualDiscountRials.Value);
            if (manual > subtotal)
                return new RegistrationError("registration.discount_exceeds_total", "تخفیف نمی‌تواند از مبلغ کل بیشتر باشد", 422);
            discount = manual;
            kind = RegistrationDiscountKind.Manual;
            reason = input.ManualDiscountReason.Trim();
            authorizedBy = input.ActorUserId;
            source = "manual";
        }

        var final = subtotal - discount;
        var count = 1;
        IReadOnlyList<InstallmentPlanItem> plan = Array.Empty<InstallmentPlanItem>();

        switch (input.Plan)
        {
            case RegistrationPaymentPlan.Full:
                break;
            case RegistrationPaymentPlan.Installments:
                if (!input.AllowInstallment)
                    return new RegistrationError("registration.installments_not_allowed", "پرداخت اقساطی برای این دوره مجاز نیست", 422);
                count = input.InstallmentCount ?? 0;
                if (count < MinInstallments || count > MaxInstallments)
                    return new RegistrationError("registration.installment_count_invalid", $"تعداد اقساط باید بین {MinInstallments} و {MaxInstallments} باشد", 400);
                var built = BuildInstallmentPlan(final, count, input.UtcNow);
                if (built.IsFailure) return built.Error!;
                plan = built.Value;
                break;
            case RegistrationPaymentPlan.PayLater:
                if (!input.CanUsePayLater)
                    return new RegistrationError("registration.pay_later_forbidden", "پرداخت بعدی فقط با تأیید کارمند مالی ممکن است", 403);
                break;
            default:
                return new RegistrationError("registration.payment_plan_invalid", "روش پرداخت نامعتبر است", 400);
        }

        var snapshot = new RegistrationPriceSnapshot(input.BasePrice, input.RegistrationFee, input.MaterialFee, discount, kind,
            couponId, couponCode, reason, authorizedBy, input.Plan, count, percent, source);
        return new RegistrationQuote(snapshot, plan, appliedCoupon, appliedReferral);
    }

    /// <summary>Percentage of an amount, rounded to the rial.</summary>
    public static Money PercentOf(Money amount, decimal percent) =>
        percent <= 0 ? Money.Zero : Money.FromRials((long)Math.Round(amount.Rials * (percent / 100m), MidpointRounding.AwayFromZero));

    /// <summary>Equal split to the exact rial (remainder on the first installment); first due now, then every 30 days.</summary>
    public static RegistrationResult<IReadOnlyList<InstallmentPlanItem>> BuildInstallmentPlan(Money total, int count, DateTime firstDueUtc)
    {
        if (count < MinInstallments || count > MaxInstallments)
            return new RegistrationError("registration.installment_count_invalid", $"تعداد اقساط باید بین {MinInstallments} و {MaxInstallments} باشد", 400);
        if (total.Rials < count)
            return new RegistrationError("registration.installment_amount_too_low", "مبلغ برای تقسیط کافی نیست", 422);

        var baseRials = total.Rials / count;
        var remainder = total.Rials % count;
        var items = Enumerable.Range(1, count)
            .Select(i => new InstallmentPlanItem(i, firstDueUtc.AddDays((i - 1) * InstallmentIntervalDays), Money.FromRials(baseRials + (i == 1 ? remainder : 0))))
            .ToList();
        var check = ValidatePlan(total, items);
        if (check != null) return check;
        return RegistrationResult<IReadOnlyList<InstallmentPlanItem>>.Ok(items);
    }

    /// <summary>Plan invariants: sum = total to the rial, every amount &gt; 0, due dates strictly increasing, numbers 1..n.</summary>
    public static RegistrationError? ValidatePlan(Money total, IReadOnlyList<InstallmentPlanItem> items)
    {
        if (items.Count == 0)
            return new RegistrationError("registration.installment_plan_empty", "برنامه اقساط خالی است", 422);
        if (items.Any(i => i.Amount.Rials <= 0))
            return new RegistrationError("registration.installment_amount_invalid", "مبلغ هر قسط باید بیشتر از صفر باشد", 422);
        if (items.Sum(i => i.Amount.Rials) != total.Rials)
            return new RegistrationError("registration.installment_sum_mismatch", "جمع اقساط با مبلغ نهایی برابر نیست", 422);
        for (var i = 0; i < items.Count; i++)
        {
            if (items[i].Number != i + 1)
                return new RegistrationError("registration.installment_numbering_invalid", "شماره‌گذاری اقساط نامعتبر است", 422);
            if (i > 0 && items[i].DueDateUtc <= items[i - 1].DueDateUtc)
                return new RegistrationError("registration.installment_due_dates_invalid", "سررسید اقساط باید صعودی باشد", 422);
        }
        return null;
    }
}
