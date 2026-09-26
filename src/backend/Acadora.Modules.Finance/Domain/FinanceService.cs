using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed class FinanceService
{
    public Result<IReadOnlyList<Installment>> GenerateInstallments(
        Invoice invoice,
        int installmentCount,
        DateTime firstDueDateUtc,
        int intervalDays = 30)
    {
        if (installmentCount <= 0)
            return Error.Validation("installments.invalid_count", "تعداد اقساط باید بیشتر از صفر باشد");

        if (invoice.RemainingAmount.Rials <= 0)
            return Error.Validation("installments.no_remaining_amount", "مبلغ مانده فاکتور صفر است و نیازی به تقسیط ندارد");

        invoice.ClearInstallments();

        var totalRemainingRials = invoice.RemainingAmount.Rials;
        var baseInstallmentRials = totalRemainingRials / installmentCount;
        var remainderRials = totalRemainingRials % installmentCount;

        var installments = new List<Installment>();

        for (int i = 1; i <= installmentCount; i++)
        {
            var isLast = (i == installmentCount);
            // Remainder rounding adjustment: Add remaining Rials to the last installment
            var installmentRials = isLast ? (baseInstallmentRials + remainderRials) : baseInstallmentRials;
            var dueDate = firstDueDateUtc.AddDays((i - 1) * (intervalDays > 0 ? intervalDays : 30));

            var installment = new Installment(
                invoice.TenantId,
                invoice.Id,
                installmentNumber: i,
                dueDateUtc: dueDate,
                amount: Money.FromRials(installmentRials));

            invoice.AddInstallment(installment);
            installments.Add(installment);
        }

        return installments;
    }

    /// <summary>
    /// Sibling rule (single source, also used by registration pricing): the family's 2nd active child 10%, 3rd and
    /// later 15% of tuition. <paramref name="activeSiblingCount"/> counts the children including the one being billed.
    /// </summary>
    public static decimal SiblingDiscountPercent(int activeSiblingCount) => activeSiblingCount switch
    {
        <= 1 => 0m,
        2 => 10m, // فرزند دوم: ۱۰٪ تخفیف
        _ => 15m  // فرزند سوم و بیشتر: ۱۵٪ تخفیف
    };

    public Money CalculateSiblingDiscount(int activeSiblingCount, Money tuitionAmount)
    {
        var discountPercentage = SiblingDiscountPercent(activeSiblingCount);
        if (discountPercentage == 0m || tuitionAmount.Rials <= 0)
            return Money.Zero;

        var discountRials = (long)Math.Round(tuitionAmount.Rials * (discountPercentage / 100m));
        return Money.FromRials(discountRials);
    }

    public Result<Money> ApplyCouponToInvoice(Invoice invoice, Coupon coupon, DateTime nowUtc)
    {
        var discountResult = coupon.ValidateAndCalculateDiscount(invoice.TotalAmount, nowUtc);
        if (discountResult.IsFailure)
            return discountResult.Error;

        var applyResult = invoice.ApplyDiscount(discountResult.Value);
        if (applyResult.IsFailure)
            return applyResult.Error;

        coupon.IncrementUsage();
        return discountResult.Value;
    }
}
