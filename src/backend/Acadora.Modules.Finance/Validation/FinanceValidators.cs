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

// Phase 8 DTOs
public sealed record ConfigurePaymentGatewayDto(
    PaymentGatewayProvider Provider,
    string? ApiKey = null,
    string? MerchantDisplayName = null,
    bool IsSandbox = false,
    string? MerchantId = null,
    string? TerminalId = null,
    string? Key = null,
    string? IV = null,
    string? SignKey = null,
    string? BaseUrl = null,
    string? KeyData = null);

public sealed record SubmitManualReceiptDto(
    Guid InvoiceId,
    Guid BillingAccountId,
    Guid StudentPersonId,
    long AmountRials,
    ManualPaymentMethod Method,
    string TrackingNumber,
    DateTime PaidAtUtc,
    string? CardLast4Digits = null,
    string? ReceiptAttachmentPath = null,
    string? Notes = null);

public sealed record ReviewManualReceiptDto(
    bool IsApproved,
    Guid StaffPersonId,
    string? RejectionReason = null);

public sealed record CreateExpenseDto(
    string Title,
    ExpenseCategory Category,
    long AmountRials,
    DateTime ExpenseDateUtc,
    Guid CreatedByPersonId,
    Guid? BranchId = null,
    string? Description = null,
    string? ReceiptAttachmentPath = null);

public sealed record CreateRefundDto(
    Guid InvoiceId,
    Guid BillingAccountId,
    Guid StudentPersonId,
    long AmountRials,
    string Reason,
    Guid ApprovedByStaffPersonId);

public sealed record CreateTeacherContractDto(
    Guid TeacherPersonId,
    TeacherPayrollModel Model,
    long BaseSalaryRials = 0,
    long PerSessionRateRials = 0,
    long PerHourRateRials = 0,
    long PerStudentRateRials = 0,
    decimal RevenueSharePercentage = 0,
    string? Iban = null);

public sealed record GeneratePayrollDto(
    Guid TeacherPersonId,
    Guid PayrollPeriodId);

public sealed record CreatePayrollPeriodDto(
    int JalaliYear,
    int JalaliMonth,
    string Title,
    DateTime StartDateUtc,
    DateTime EndDateUtc);

public sealed record AdjustPayslipDto(
    long BonusRials = 0,
    long DeductionRials = 0,
    long TaxRials = 0,
    long InsuranceRials = 0);

// Existing Phase 7 Validators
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

// Phase 8 Validators
public sealed class ConfigurePaymentGatewayValidator : AbstractValidator<ConfigurePaymentGatewayDto>
{
    public ConfigurePaymentGatewayValidator()
    {
        When(x => x.Provider == PaymentGatewayProvider.PayPing, () =>
        {
            RuleFor(x => x.ApiKey).NotEmpty().WithMessage("کلید درگاه پرداخت (API Key) الزامی است");
        });

        When(x => x.Provider == PaymentGatewayProvider.SizPay, () =>
        {
            RuleFor(x => x)
                .Must(x => !string.IsNullOrWhiteSpace(x.KeyData) ||
                           (!string.IsNullOrWhiteSpace(x.MerchantId) &&
                            !string.IsNullOrWhiteSpace(x.TerminalId) &&
                            !string.IsNullOrWhiteSpace(x.Key) &&
                            !string.IsNullOrWhiteSpace(x.IV)))
                .WithMessage("مشخصات درگاه سیزپی (KeyData یا شناسه پذیرنده، ترمینال، کلید و IV) الزامی است");
        });

        RuleFor(x => x.MerchantDisplayName).MaximumLength(128);
    }
}

public sealed class SubmitManualReceiptValidator : AbstractValidator<SubmitManualReceiptDto>
{
    public SubmitManualReceiptValidator()
    {
        RuleFor(x => x.InvoiceId).NotEmpty().WithMessage("شناسه فاکتور الزامی است");
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ رسید باید بیشتر از صفر باشد");
        RuleFor(x => x.TrackingNumber).NotEmpty().WithMessage("شماره پیگیری واریز الزامی است").MaximumLength(64);
    }
}

public sealed class CreateExpenseValidator : AbstractValidator<CreateExpenseDto>
{
    public CreateExpenseValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان هزینه الزامی است").MaximumLength(128);
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ هزینه باید بیشتر از صفر باشد");
        RuleFor(x => x.CreatedByPersonId).NotEmpty().WithMessage("شناسه ثبت‌کننده هزینه الزامی است");
    }
}

public sealed class CreateRefundValidator : AbstractValidator<CreateRefundDto>
{
    public CreateRefundValidator()
    {
        RuleFor(x => x.InvoiceId).NotEmpty().WithMessage("شناسه فاکتور الزامی است");
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ استرداد باید بیشتر از صفر باشد");
        RuleFor(x => x.Reason).NotEmpty().WithMessage("علت استرداد وجه الزامی است").MaximumLength(256);
        RuleFor(x => x.ApprovedByStaffPersonId).NotEmpty().WithMessage("شناسه پرسنل تأییدکننده الزامی است");
    }
}

public sealed class CreateTeacherContractValidator : AbstractValidator<CreateTeacherContractDto>
{
    public CreateTeacherContractValidator()
    {
        RuleFor(x => x.TeacherPersonId).NotEmpty().WithMessage("شناسه استاد الزامی است");
        RuleFor(x => x.RevenueSharePercentage).InclusiveBetween(0, 100).WithMessage("درصد سهم از درآمد باید بین ۰ تا ۱۰۰ باشد");
    }
}

public sealed class CreatePayrollPeriodValidator : AbstractValidator<CreatePayrollPeriodDto>
{
    public CreatePayrollPeriodValidator()
    {
        RuleFor(x => x.JalaliYear).InclusiveBetween(1300, 1500).WithMessage("سال جلالی نامعتبر است");
        RuleFor(x => x.JalaliMonth).InclusiveBetween(1, 12).WithMessage("ماه جلالی باید بین ۱ تا ۱۲ باشد");
        RuleFor(x => x.EndDateUtc).GreaterThan(x => x.StartDateUtc).WithMessage("تاریخ پایان باید بعد از تاریخ شروع باشد");
    }
}
