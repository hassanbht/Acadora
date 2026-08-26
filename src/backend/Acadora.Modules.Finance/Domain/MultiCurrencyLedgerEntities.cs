using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum CurrencyType
{
    USD = 1,
    EUR = 2,
    AED = 3,
    IRR = 4
}

public sealed class MultiCurrencyLedgerEntry : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public CurrencyType Currency { get; private set; }
    public decimal ForeignAmount { get; private set; }
    public decimal ExchangeRateToRials { get; private set; }
    public Money EquivalentRials { get; private set; }
    public string? ReferenceId { get; private set; }
    public string Description { get; private set; } = string.Empty;

    private MultiCurrencyLedgerEntry() { }

    public static Result<MultiCurrencyLedgerEntry> Create(
        Guid tenantId,
        Guid studentPersonId,
        CurrencyType currency,
        decimal foreignAmount,
        decimal exchangeRateToRials,
        string description,
        string? referenceId = null)
    {
        if (foreignAmount <= 0)
        {
            return Error.Validation("currency.invalid_amount", "مبلغ ارزی باید بیشتر از صفر باشد");
        }

        if (exchangeRateToRials <= 0)
        {
            return Error.Validation("currency.invalid_rate", "نرخ برابری ارز به ریال باید بیشتر از صفر باشد");
        }

        var totalRials = (long)Math.Round(foreignAmount * exchangeRateToRials, 0);

        return new MultiCurrencyLedgerEntry
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            Currency = currency,
            ForeignAmount = foreignAmount,
            ExchangeRateToRials = exchangeRateToRials,
            EquivalentRials = Money.FromRials(totalRials),
            Description = description.Trim(),
            ReferenceId = referenceId?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class CurrencyExchangeEngine
{
    public Money ConvertToRials(decimal foreignAmount, decimal exchangeRateToRials)
    {
        var rials = (long)Math.Round(foreignAmount * exchangeRateToRials, 0);
        return Money.FromRials(rials);
    }
}
