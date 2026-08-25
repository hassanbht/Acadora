using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum BillingAccountOwnerType
{
    Family = 1,
    Student = 2,
    Organization = 3
}

public enum InvoiceStatus
{
    Draft = 1,
    Issued = 2,
    PartiallyPaid = 3,
    Paid = 4,
    Cancelled = 5
}

public enum PaymentStatus
{
    Pending = 1,
    Verified = 2,
    Failed = 3,
    Cancelled = 4
}

public enum LedgerEntryType
{
    Credit = 1, // افزایش بستانکاری / واریز
    Debit = 2   // بدهکاری / کسر شهریه
}

public sealed class BillingAccount : AggregateRoot<Guid>
{
    public BillingAccountOwnerType OwnerType { get; private set; }
    public Guid OwnerPersonId { get; private set; }
    public string Title { get; private set; } = string.Empty;

    private readonly List<AccountLedgerEntry> _ledgerEntries = new();
    public IReadOnlyCollection<AccountLedgerEntry> LedgerEntries => _ledgerEntries.AsReadOnly();

    private BillingAccount() { }

    public static Result<BillingAccount> Create(Guid tenantId, BillingAccountOwnerType ownerType, Guid ownerPersonId, string title)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("billing.title_empty", "عنوان حساب مالی الزامی است");

        return new BillingAccount
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            OwnerType = ownerType,
            OwnerPersonId = ownerPersonId,
            Title = title.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    // Invariant Rule #5: Ledger is Append-Only. No updates allowed.
    public Result<AccountLedgerEntry> AddLedgerEntry(LedgerEntryType type, Money amount, string reason, string? refType = null, Guid? refId = null)
    {
        if (amount.Rials <= 0)
            return Error.Validation("ledger.invalid_amount", "مبلغ تراکنش لجر باید بیشتر از صفر باشد");

        var entry = new AccountLedgerEntry(TenantId, Id, type, amount, reason, refType, refId);
        _ledgerEntries.Add(entry);
        return entry;
    }
}

public sealed class AccountLedgerEntry : Entity<Guid>
{
    public Guid BillingAccountId { get; private set; }
    public LedgerEntryType EntryType { get; private set; }
    public Money Amount { get; private set; }
    public string Reason { get; private set; } = string.Empty;
    public string? ReferenceType { get; private set; }
    public Guid? ReferenceId { get; private set; }

    internal AccountLedgerEntry() { }

    internal AccountLedgerEntry(Guid tenantId, Guid billingAccountId, LedgerEntryType type, Money amount, string reason, string? refType, Guid? refId)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        BillingAccountId = billingAccountId;
        EntryType = type;
        Amount = amount;
        Reason = reason;
        ReferenceType = refType;
        ReferenceId = refId;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Invoice : AggregateRoot<Guid>
{
    public Guid BillingAccountId { get; private set; }
    public string InvoiceNumber { get; private set; } = string.Empty;
    public Money TotalAmount { get; private set; }
    public Money DiscountAmount { get; private set; }
    public Money PaidAmount { get; private set; }
    public InvoiceStatus Status { get; private set; } = InvoiceStatus.Draft;
    public DateTime? IssuedAtUtc { get; private set; }

    private readonly List<InvoiceItem> _items = new();
    public IReadOnlyCollection<InvoiceItem> Items => _items.AsReadOnly();

    private readonly List<Installment> _installments = new();
    public IReadOnlyCollection<Installment> Installments => _installments.AsReadOnly();

    private Invoice() { }

    public static Result<Invoice> Create(Guid tenantId, Guid billingAccountId, string invoiceNumber, Money discount)
    {
        if (string.IsNullOrWhiteSpace(invoiceNumber))
            return Error.Validation("invoice.number_empty", "شماره فاکتور الزامی است");

        return new Invoice
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            BillingAccountId = billingAccountId,
            InvoiceNumber = invoiceNumber.Trim(),
            TotalAmount = Money.Zero,
            DiscountAmount = discount,
            PaidAmount = Money.Zero,
            Status = InvoiceStatus.Draft,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result AddItem(string description, Money unitPrice, int quantity = 1)
    {
        if (Status is InvoiceStatus.Paid or InvoiceStatus.Cancelled)
            return Error.Conflict("invoice.cannot_modify", "امکان افزودن آیتم به فاکتور بسته شده وجود ندارد");

        var item = new InvoiceItem(TenantId, Id, description, unitPrice, quantity);
        _items.Add(item);
        RecalculateTotal();
        return Result.Success();
    }

    public void AddInstallment(DateTime dueDateUtc, Money amount)
    {
        _installments.Add(new Installment(TenantId, Id, dueDateUtc, amount));
    }

    public void RecordPayment(Money amount)
    {
        PaidAmount += amount;
        if (PaidAmount >= TotalAmount)
        {
            Status = InvoiceStatus.Paid;
        }
        else if (PaidAmount.Rials > 0)
        {
            Status = InvoiceStatus.PartiallyPaid;
        }
        UpdatedAtUtc = DateTime.UtcNow;
    }

    private void RecalculateTotal()
    {
        var itemsSum = _items.Aggregate(Money.Zero, (acc, item) => acc + item.TotalPrice);
        TotalAmount = itemsSum > DiscountAmount ? itemsSum - DiscountAmount : Money.Zero;
    }
}

public sealed class InvoiceItem : Entity<Guid>
{
    public Guid InvoiceId { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public Money UnitPrice { get; private set; }
    public int Quantity { get; private set; }
    public Money TotalPrice => UnitPrice * Quantity;

    internal InvoiceItem() { }

    internal InvoiceItem(Guid tenantId, Guid invoiceId, string description, Money unitPrice, int quantity)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        InvoiceId = invoiceId;
        Description = description;
        UnitPrice = unitPrice;
        Quantity = quantity;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Installment : Entity<Guid>
{
    public Guid InvoiceId { get; private set; }
    public DateTime DueDateUtc { get; private set; }
    public Money Amount { get; private set; }
    public Money PaidAmount { get; private set; }
    public bool IsPaid => PaidAmount >= Amount;

    internal Installment() { }

    internal Installment(Guid tenantId, Guid invoiceId, DateTime dueDateUtc, Money amount)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        InvoiceId = invoiceId;
        DueDateUtc = dueDateUtc;
        Amount = amount;
        PaidAmount = Money.Zero;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class PaymentTransaction : AggregateRoot<Guid>
{
    public Guid InvoiceId { get; private set; }
    public Money Amount { get; private set; }
    public string GatewayProvider { get; private set; } = "PayPing";
    public string? TrackingCode { get; private set; }
    public string? ReferenceId { get; private set; }
    public PaymentStatus Status { get; private set; } = PaymentStatus.Pending;
    public string IdempotencyKey { get; private set; } = string.Empty;

    private PaymentTransaction() { }

    public static Result<PaymentTransaction> Initiate(
        Guid tenantId,
        Guid invoiceId,
        Money amount,
        string idempotencyKey,
        string gateway = "PayPing")
    {
        if (string.IsNullOrWhiteSpace(idempotencyKey))
            return Error.Validation("payment.idempotency_required", "کلید یکتایی (Idempotency-Key) الزامی است");

        return new PaymentTransaction
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            InvoiceId = invoiceId,
            Amount = amount,
            IdempotencyKey = idempotencyKey.Trim(),
            GatewayProvider = gateway,
            Status = PaymentStatus.Pending,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void Verify(string trackingCode, string? referenceId)
    {
        Status = PaymentStatus.Verified;
        TrackingCode = trackingCode;
        ReferenceId = referenceId;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkFailed(string reason)
    {
        Status = PaymentStatus.Failed;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
