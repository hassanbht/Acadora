using Acadora.Modules.Finance.Domain;
using FluentValidation;

namespace Acadora.Modules.Finance.Validation;

public sealed record ForeignCurrencyLedgerRequestDto(
    Guid StudentPersonId,
    CurrencyType Currency,
    decimal ForeignAmount,
    decimal ExchangeRateToRials,
    string Description,
    string? ReferenceId = null);

public sealed class ForeignCurrencyLedgerRequestValidator : AbstractValidator<ForeignCurrencyLedgerRequestDto>
{
    public ForeignCurrencyLedgerRequestValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.ForeignAmount).GreaterThan(0).WithMessage("مبلغ ارزی باید بیشتر از صفر باشد");
        RuleFor(x => x.ExchangeRateToRials).GreaterThan(0).WithMessage("نرخ برابری ارز الزامی است");
    }
}
