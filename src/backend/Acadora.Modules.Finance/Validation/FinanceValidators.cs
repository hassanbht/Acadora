using Acadora.Modules.Finance.Domain;
using FluentValidation;

namespace Acadora.Modules.Finance.Validation;

public sealed record CreateInvoiceDto(
    Guid BillingAccountId,
    Guid StudentPersonId,
    string InvoiceNumber,
    long InitialDiscountRials = 0);

public sealed record AddInvoiceItemDto(
    string Description,
    long UnitPriceRials,
    int Quantity = 1,
    InvoiceItemType ItemType = InvoiceItemType.Tuition,
    long DiscountRials = 0);

public sealed record IssueInvoiceDto(
    DateTime DueDateUtc);

public sealed record GenerateInstallmentsDto(
    int InstallmentCount,
    DateTime FirstDueDateUtc,
    int IntervalDays = 30);

public sealed record RecordPaymentDto(
    long AmountRials,
    DateTime? PaidAtUtc,
    string? Gateway,
    string IdempotencyKey);

public sealed record CreateCouponDto(
    string Code,
    string Title,
    DiscountType DiscountType,
    decimal Value,
    DateTime ValidFromUtc,
    DateTime ValidUntilUtc,
    int MaxUsages = 100,
    long MaxDiscountRials = 0,
    long MinInvoiceAmountRials = 0);

public sealed record ApplyCouponDto(
    string CouponCode);

public sealed record ApplySiblingDiscountDto(
    int ActiveSiblingCount);

public sealed class CreateInvoiceValidator : AbstractValidator<CreateInvoiceDto>
{
    public CreateInvoiceValidator()
    {
        RuleFor(x => x.BillingAccountId).NotEmpty().WithMessage("شناسه حساب مالی الزامی است");
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.InvoiceNumber).NotEmpty().WithMessage("شماره فاکتور الزامی است").MaximumLength(32);
        RuleFor(x => x.InitialDiscountRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ تخفیف اولیه نمی‌تواند منفی باشد");
    }
}

public sealed class AddInvoiceItemValidator : AbstractValidator<AddInvoiceItemDto>
{
    public AddInvoiceItemValidator()
    {
        RuleFor(x => x.Description).NotEmpty().WithMessage("شرح ردیف فاکتور الزامی است").MaximumLength(256);
        RuleFor(x => x.UnitPriceRials).GreaterThanOrEqualTo(0).WithMessage("قیمت واحد نمی‌تواند منفی باشد");
        RuleFor(x => x.Quantity).GreaterThan(0).WithMessage("تعداد باید بیشتر از صفر باشد");
        RuleFor(x => x.DiscountRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ تخفیف نمی‌تواند منفی باشد");
    }
}

public sealed class GenerateInstallmentsValidator : AbstractValidator<GenerateInstallmentsDto>
{
    public GenerateInstallmentsValidator()
    {
        RuleFor(x => x.InstallmentCount).GreaterThan(0).WithMessage("تعداد اقساط باید بیشتر از صفر باشد");
        RuleFor(x => x.IntervalDays).GreaterThan(0).WithMessage("فاصله بین اقساط باید بیشتر از صفر باشد");
    }
}

public sealed class RecordPaymentValidator : AbstractValidator<RecordPaymentDto>
{
    public RecordPaymentValidator()
    {
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ پرداختی باید بیشتر از صفر باشد");
        RuleFor(x => x.IdempotencyKey).NotEmpty().WithMessage("کلید یکتایی (Idempotency-Key) برای تراکنش مالی الزامی است");
    }
}

public sealed class CreateCouponValidator : AbstractValidator<CreateCouponDto>
{
    public CreateCouponValidator()
    {
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد کوپن الزامی است").MaximumLength(32);
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان کوپن الزامی است").MaximumLength(128);
        RuleFor(x => x.Value).GreaterThan(0).WithMessage("مقدار تخفیف باید بیشتر از صفر باشد");
        RuleFor(x => x.ValidUntilUtc).GreaterThan(x => x.ValidFromUtc).WithMessage("تاریخ انقضا باید بعد از تاریخ شروع باشد");
        RuleFor(x => x.MaxUsages).GreaterThan(0).WithMessage("سقف استفاده باید بیشتر از صفر باشد");
    }
}
