using Acadora.Modules.Finance.Domain;
using FluentValidation;

namespace Acadora.Modules.Finance.Validation;

public sealed record RegisterSayadChequeRequestDto(
    Guid PayerPersonId,
    string SayadId16Digits,
    string BankName,
    long AmountRials,
    DateOnly DueDate,
    Guid? InvoiceId = null,
    string? BranchName = null);

public sealed record UpdateChequeStatusRequestDto(
    ChequeStatus NewStatus,
    string? Reason = null);

public sealed record WalletTopUpRequestDto(
    Guid StudentPersonId,
    long AmountRials,
    string? ReferenceId = null,
    string? Description = null);

public sealed record WalletPayInvoiceRequestDto(
    Guid StudentPersonId,
    Guid InvoiceId,
    long AmountRials);

public sealed record WalletRefundRequestDto(
    Guid StudentPersonId,
    long AmountRials,
    string? ReferenceId = null,
    string? Description = null);

public sealed class RegisterSayadChequeRequestValidator : AbstractValidator<RegisterSayadChequeRequestDto>
{
    public RegisterSayadChequeRequestValidator()
    {
        RuleFor(x => x.SayadId16Digits).NotEmpty().Length(16).WithMessage("شناسه صیاد باید دقیقاً ۱۶ رقم باشد");
        RuleFor(x => x.BankName).NotEmpty().WithMessage("نام بانک صادرکننده چک الزامی است");
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ چک باید بیشتر از صفر ریال باشد");
    }
}

public sealed class WalletTopUpRequestValidator : AbstractValidator<WalletTopUpRequestDto>
{
    public WalletTopUpRequestValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ شارژ باید بیشتر از صفر ریال باشد");
    }
}
