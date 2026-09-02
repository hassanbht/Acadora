using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum WalletTransactionType
{
    TopUp = 1,          // شارژ کیف پول
    InvoicePayment = 2, // پرداخت فاکتور
    Refund = 3,         // استرداد وجه به حساب بانکی
    Adjustment = 4      // تعدیل دستی حسابرسی
}

public sealed class WalletTransaction : Entity<Guid>
{
    public Guid WalletId { get; private set; }
    public WalletTransactionType Type { get; private set; }
    public Money Amount { get; private set; }
    public Money BalanceAfter { get; private set; }
    public string? ReferenceId { get; private set; }
    public string? Description { get; private set; }

    internal WalletTransaction() { }

    public static WalletTransaction Create(
        Guid tenantId,
        Guid walletId,
        WalletTransactionType type,
        Money amount,
        Money balanceAfter,
        string? referenceId = null,
        string? description = null)
    {
        return new WalletTransaction
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            WalletId = walletId,
            Type = type,
            Amount = amount,
            BalanceAfter = balanceAfter,
            ReferenceId = referenceId?.Trim(),
            Description = description?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class StudentWallet : AggregateRoot<Guid>
{
    private readonly List<WalletTransaction> _transactions = new();

    public Guid StudentPersonId { get; private set; }
    public Money Balance { get; private set; } = Money.Zero;
    public bool IsFrozen { get; private set; } = false;

    public IReadOnlyCollection<WalletTransaction> Transactions => _transactions.AsReadOnly();

    private StudentWallet() { }

    public static StudentWallet Create(Guid tenantId, Guid studentPersonId)
    {
        return new StudentWallet
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            Balance = Money.Zero,
            IsFrozen = false,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result<WalletTransaction> TopUp(Money amount, string? referenceId = null, string? description = null)
    {
        if (IsFrozen)
        {
            return Error.Validation("wallet.frozen", "کیف پول در وضعیت مسدود قرار دارد");
        }

        if (amount.Rials <= 0)
        {
            return Error.Validation("wallet.invalid_amount", "مبلغ شارژ باید بیشتر از صفر باشد");
        }

        Balance += amount;
        var tx = WalletTransaction.Create(
            TenantId,
            Id,
            WalletTransactionType.TopUp,
            amount,
            Balance,
            referenceId,
            description ?? "شارژ کیف پول");

        _transactions.Add(tx);
        UpdatedAtUtc = DateTime.UtcNow;

        return Result<WalletTransaction>.Success(tx);
    }

    public Result<WalletTransaction> PayInvoice(Guid invoiceId, Money amount)
    {
        if (IsFrozen)
        {
            return Error.Validation("wallet.frozen", "کیف پول در وضعیت مسدود قرار دارد");
        }

        if (amount.Rials <= 0)
        {
            return Error.Validation("wallet.invalid_amount", "مبلغ پرداخت باید بیشتر از صفر باشد");
        }

        if (Balance.Rials < amount.Rials)
        {
            return Error.Validation("wallet.insufficient_balance", "موجودی کیف پول جهت پرداخت فاکتور کافی نیست");
        }

        Balance -= amount;
        var tx = WalletTransaction.Create(
            TenantId,
            Id,
            WalletTransactionType.InvoicePayment,
            amount,
            Balance,
            referenceId: invoiceId.ToString(),
            description: $"پرداخت فاکتور {invoiceId}");

        _transactions.Add(tx);
        UpdatedAtUtc = DateTime.UtcNow;

        return Result<WalletTransaction>.Success(tx);
    }

    public Result<WalletTransaction> Refund(Money amount, string? referenceId = null, string? description = null)
    {
        if (IsFrozen)
        {
            return Error.Validation("wallet.frozen", "کیف پول در وضعیت مسدود قرار دارد");
        }

        if (amount.Rials <= 0)
        {
            return Error.Validation("wallet.invalid_amount", "مبلغ استرداد باید بیشتر از صفر باشد");
        }

        if (Balance.Rials < amount.Rials)
        {
            return Error.Validation("wallet.insufficient_balance", "موجودی کیف پول جهت استرداد کافی نیست");
        }

        Balance -= amount;
        var tx = WalletTransaction.Create(
            TenantId,
            Id,
            WalletTransactionType.Refund,
            amount,
            Balance,
            referenceId,
            description ?? "استرداد وجه از کیف پول");

        _transactions.Add(tx);
        UpdatedAtUtc = DateTime.UtcNow;

        return Result<WalletTransaction>.Success(tx);
    }
}
