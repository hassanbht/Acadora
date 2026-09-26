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
    Overdue = 5,
    Cancelled = 6,
    /// <summary>Phase 4: every captured payment was refunded (net paid = 0 after at least one refund).</summary>
    Refunded = 7
}

public enum InvoiceItemType
{
    Tuition = 1,
    Addon = 2,
    Kit = 3,
    PlacementFee = 4,
    LateFee = 5
}

public enum InstallmentStatus
{
    Pending = 1,
    PartiallyPaid = 2,
    Paid = 3,
    Overdue = 4
}

public enum DiscountType
{
    Percentage = 1,
    FixedAmount = 2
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

public enum LedgerCategory
{
    Tuition = 1,
    RegistrationFee = 2,
    AddonKit = 3,
    PlacementFee = 4,
    Discount = 5,
    Refund = 6,
    Payment = 7,
    Adjustment = 8
}

public sealed class BillingAccount : AggregateRoot<Guid>
{
    public BillingAccountOwnerType OwnerType { get; private set; }
    public Guid OwnerPersonId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public Money Balance { get; private set; } = Money.Zero;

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
            Balance = Money.Zero,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    // Invariant Rule #5: Ledger is STRICTLY Append-Only. No updates or physical deletes allowed.
    public Result<AccountLedgerEntry> RecordTransaction(
        LedgerEntryType type,
        Money amount,
        LedgerCategory category,
        string description,
        string? referenceType = null,
        Guid? referenceId = null,
        Guid? correlationId = null)
    {
        if (amount.Rials <= 0)
            return Error.Validation("ledger.invalid_amount", "مبلغ تراکنش لجر باید بیشتر از صفر باشد");

        if (type == LedgerEntryType.Credit)
        {
            Balance += amount;
        }
        else
        {
            Balance -= amount;
        }

        var entry = new AccountLedgerEntry(
            TenantId,
            Id,
            type,
            amount,
            Balance,
            category,
            description,
            referenceType,
            referenceId,
            correlationId ?? Guid.NewGuid());

        _ledgerEntries.Add(entry);
        UpdatedAtUtc = DateTime.UtcNow;
        return entry;
    }

    // Reverse entry with correlation id (اصلاح اشتباهات مالی فقط از طریق ورودی معکوس)
    public Result<AccountLedgerEntry> ReverseEntry(AccountLedgerEntry originalEntry, string reason)
    {
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("ledger.reverse_reason_empty", "دلیل ثبت سند معکوس الزامی است");

        var reverseType = originalEntry.EntryType == LedgerEntryType.Credit ? LedgerEntryType.Debit : LedgerEntryType.Credit;
        var description = $"سند اصلاحی معکوس (عطف به {originalEntry.Id}): {reason.Trim()}";

        return RecordTransaction(
            reverseType,
            originalEntry.Amount,
            LedgerCategory.Adjustment,
            description,
            referenceType: "AccountLedgerEntry",
            referenceId: originalEntry.Id,
            correlationId: originalEntry.CorrelationId);
    }
}

public sealed class AccountLedgerEntry : Entity<Guid>
{
    public Guid BillingAccountId { get; private set; }
    public LedgerEntryType EntryType { get; private set; }
    public Money Amount { get; private set; }
    public Money BalanceAfter { get; private set; }
    public LedgerCategory Category { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public string? ReferenceType { get; private set; }
    public Guid? ReferenceId { get; private set; }
    public Guid CorrelationId { get; private set; }

    internal AccountLedgerEntry() { }

    internal AccountLedgerEntry(
        Guid tenantId,
        Guid billingAccountId,
        LedgerEntryType type,
        Money amount,
        Money balanceAfter,
        LedgerCategory category,
        string description,
        string? refType,
        Guid? refId,
        Guid correlationId)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        BillingAccountId = billingAccountId;
        EntryType = type;
        Amount = amount;
        BalanceAfter = balanceAfter;
        Category = category;
        Description = description;
        ReferenceType = refType;
        ReferenceId = refId;
        CorrelationId = correlationId;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Invoice : AggregateRoot<Guid>
{
    public Guid BillingAccountId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public string InvoiceNumber { get; private set; } = string.Empty;
    public Money TotalAmount { get; private set; } = Money.Zero;
    public Money DiscountAmount { get; private set; } = Money.Zero;
    /// <summary>
    /// Net paid = captured payments − refunds (Phase 4: the refund accounting rule). Refunds never delete or rewrite a
    /// payment; each refund is its own <c>RefundRecord</c> + ledger debit, and <see cref="RefundedAmount"/> keeps the total.
    /// </summary>
    public Money PaidAmount { get; private set; } = Money.Zero;
    /// <summary>Phase 4: cumulative refunded amount (captured = PaidAmount + RefundedAmount).</summary>
    public Money RefundedAmount { get; private set; } = Money.Zero;
    public Money RemainingAmount => TotalAmount > PaidAmount ? (TotalAmount - PaidAmount) : Money.Zero;
    public InvoiceStatus Status { get; private set; } = InvoiceStatus.Draft;
    public DateTime? IssuedAtUtc { get; private set; }
    public DateTime? DueDateUtc { get; private set; }
    /// <summary>
    /// Phase 3: the Registration this invoice bills (null for manual/legacy invoices). Branch and class attribution
    /// are derived from it (Invoice → Registration → Class/Offering → Branch) instead of a duplicated BranchId column.
    /// Unique when set, so a retried registration can never produce a second invoice.
    /// </summary>
    public Guid? RegistrationId { get; private set; }

    public Result LinkRegistration(Guid registrationId)
    {
        if (registrationId == Guid.Empty)
            return Error.Validation("invoice.registration_empty", "شناسه ثبت‌نام الزامی است");
        if (RegistrationId.HasValue && RegistrationId != registrationId)
            return Error.Conflict("invoice.registration_already_linked", "این فاکتور به ثبت‌نام دیگری متصل است");
        RegistrationId = registrationId;
        return Result.Success();
    }

    private readonly List<InvoiceItem> _items = new();
    public IReadOnlyCollection<InvoiceItem> Items => _items.AsReadOnly();

    private readonly List<Installment> _installments = new();
    public IReadOnlyCollection<Installment> Installments => _installments.AsReadOnly();

    private Invoice() { }

    public static string FormatInvoiceNumber(int jalaliYear, int sequenceNumber) =>
        $"INV-{jalaliYear}-{sequenceNumber:D4}";

    public static Result<Invoice> Create(
        Guid tenantId,
        Guid billingAccountId,
        Guid studentPersonId,
        string invoiceNumber,
        Money? initialDiscount = null)
    {
        if (string.IsNullOrWhiteSpace(invoiceNumber))
            return Error.Validation("invoice.number_empty", "شماره فاکتور الزامی است");

        return new Invoice
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            BillingAccountId = billingAccountId,
            StudentPersonId = studentPersonId,
            InvoiceNumber = invoiceNumber.Trim(),
            TotalAmount = Money.Zero,
            DiscountAmount = initialDiscount ?? Money.Zero,
            PaidAmount = Money.Zero,
            Status = InvoiceStatus.Draft,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result AddItem(string description, Money unitPrice, int quantity = 1, InvoiceItemType itemType = InvoiceItemType.Tuition, Money? itemDiscount = null)
    {
        if (Status is InvoiceStatus.Paid or InvoiceStatus.Cancelled)
            return Error.Conflict("invoice.cannot_modify", "امکان افزودن آیتم به فاکتور بسته شده وجود ندارد");

        var item = new InvoiceItem(TenantId, Id, description, unitPrice, quantity, itemType, itemDiscount);
        _items.Add(item);
        RecalculateTotal();
        return Result.Success();
    }

    public Result ApplyDiscount(Money additionalDiscount)
    {
        if (Status is InvoiceStatus.Paid or InvoiceStatus.Cancelled)
            return Error.Conflict("invoice.cannot_modify", "امکان اعمال تخفیف روی فاکتور بسته شده وجود ندارد");

        DiscountAmount += additionalDiscount;
        RecalculateTotal();
        return Result.Success();
    }

    public Result Issue(DateTime dueDateUtc)
    {
        if (_items.Count == 0)
            return Error.Validation("invoice.no_items", "فاکتور بدون آیتم قابل صدور نیست");

        if (Status != InvoiceStatus.Draft)
            return Error.Conflict("invoice.already_issued", "فاکتور قبلاً صادر شده است");

        Status = InvoiceStatus.Issued;
        IssuedAtUtc = DateTime.UtcNow;
        DueDateUtc = dueDateUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public void AddInstallment(Installment installment)
    {
        _installments.Add(installment);
    }

    public void ClearInstallments()
    {
        _installments.Clear();
    }

    public Result RecordPayment(Money amount, DateTime paidAtUtc)
    {
        if (Status is InvoiceStatus.Cancelled)
            return Error.Conflict("invoice.cancelled", "امکان ثبت پرداخت برای فاکتور لغو شده وجود ندارد");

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
        return Result.Success();
    }

    /// <summary>
    /// Phase 4 refund accounting: reduces the net paid amount (never below zero) and recomputes the status from the
    /// remaining net amount. The refundable amount is exactly <see cref="PaidAmount"/> (captured − already refunded).
    /// </summary>
    public Result RecordRefund(Money amount, DateTime refundedAtUtc)
    {
        if (amount.Rials <= 0)
            return Error.Validation("refund.amount_invalid", "مبلغ استرداد باید بیشتر از صفر باشد");
        if (Status is InvoiceStatus.Draft or InvoiceStatus.Cancelled)
            return Error.Conflict("refund.invoice_not_refundable", "برای این فاکتور پرداختی قابل استرداد ثبت نشده است");
        if (amount > PaidAmount)
            return Error.Conflict("refund.limit_exceeded", "مبلغ استرداد از مبلغ خالص پرداخت‌شده فاکتور بیشتر است");

        PaidAmount -= amount;
        RefundedAmount += amount;
        if (PaidAmount.Rials == 0)
            Status = InvoiceStatus.Refunded;
        else if (PaidAmount >= TotalAmount)
            Status = InvoiceStatus.Paid;
        else
            Status = InvoiceStatus.PartiallyPaid;
        UpdatedAtUtc = refundedAtUtc;
        return Result.Success();
    }

    public Result Cancel(string reason)
    {
        if (PaidAmount.Rials > 0)
            return Error.Conflict("invoice.has_payments", "فاکتوری که برای آن پرداخت ثبت شده قابل لغو نیست؛ باید استرداد ثبت شود");

        Status = InvoiceStatus.Cancelled;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    private void RecalculateTotal()
    {
        var itemsSum = _items.Aggregate(Money.Zero, (acc, item) => acc + item.TotalPrice);
        TotalAmount = itemsSum > DiscountAmount ? (itemsSum - DiscountAmount) : Money.Zero;
    }
}

public sealed class InvoiceItem : Entity<Guid>
{
    public Guid InvoiceId { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public Money UnitPrice { get; private set; }
    public int Quantity { get; private set; }
    public InvoiceItemType ItemType { get; private set; }
    public Money DiscountAmount { get; private set; }
    public Money TotalPrice => ((UnitPrice * Quantity) > DiscountAmount) ? ((UnitPrice * Quantity) - DiscountAmount) : Money.Zero;

    internal InvoiceItem() { }

    internal InvoiceItem(
        Guid tenantId,
        Guid invoiceId,
        string description,
        Money unitPrice,
        int quantity,
        InvoiceItemType itemType,
        Money? discount)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        InvoiceId = invoiceId;
        Description = description;
        UnitPrice = unitPrice;
        Quantity = quantity > 0 ? quantity : 1;
        ItemType = itemType;
        DiscountAmount = discount ?? Money.Zero;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class Installment : Entity<Guid>
{
    public Guid InvoiceId { get; private set; }
    public int InstallmentNumber { get; private set; }
    public DateTime DueDateUtc { get; private set; }
    public Money Amount { get; private set; }
    public Money PaidAmount { get; private set; } = Money.Zero;
    public Money PenaltyAmount { get; private set; } = Money.Zero;
    public InstallmentStatus Status { get; private set; } = InstallmentStatus.Pending;
    public DateTime? PaidAtUtc { get; private set; }

    internal Installment() { }

    public Installment(Guid tenantId, Guid invoiceId, int installmentNumber, DateTime dueDateUtc, Money amount)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        InvoiceId = invoiceId;
        InstallmentNumber = installmentNumber;
        DueDateUtc = dueDateUtc;
        Amount = amount;
        PaidAmount = Money.Zero;
        Status = InstallmentStatus.Pending;
        CreatedAtUtc = DateTime.UtcNow;
    }

    public void RecordPayment(Money amount, DateTime paidAtUtc)
    {
        PaidAmount += amount;
        if (PaidAmount >= Amount)
        {
            Status = InstallmentStatus.Paid;
            PaidAtUtc = paidAtUtc;
        }
        else if (PaidAmount.Rials > 0)
        {
            Status = InstallmentStatus.PartiallyPaid;
        }
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void CheckOverdue(DateTime nowUtc)
    {
        if (Status != InstallmentStatus.Paid && nowUtc > DueDateUtc)
        {
            Status = InstallmentStatus.Overdue;
            UpdatedAtUtc = DateTime.UtcNow;
        }
    }
}

public sealed class Coupon : AggregateRoot<Guid>
{
    public string Code { get; private set; } = string.Empty;
    public string Title { get; private set; } = string.Empty;
    public DiscountType DiscountType { get; private set; }
    public decimal Value { get; private set; }
    public Money? MaxDiscountAmount { get; private set; }
    public DateTime ValidFromUtc { get; private set; }
    public DateTime ValidUntilUtc { get; private set; }
    public int MaxUsages { get; private set; }
    public int CurrentUsageCount { get; private set; }
    public Money MinInvoiceAmount { get; private set; } = Money.Zero;
    public bool IsActive { get; private set; } = true;

    private Coupon() { }

    public static Result<Coupon> Create(
        Guid tenantId,
        string code,
        string title,
        DiscountType discountType,
        decimal value,
        DateTime validFromUtc,
        DateTime validUntilUtc,
        int maxUsages = 100,
        Money? maxDiscount = null,
        Money? minInvoiceAmount = null)
    {
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("coupon.code_empty", "کد کوپن تخفیف الزامی است");
        if (value <= 0)
            return Error.Validation("coupon.invalid_value", "مقدار تخفیف باید بیشتر از صفر باشد");
        if (discountType == DiscountType.Percentage && value > 100)
            return Error.Validation("coupon.invalid_percentage", "درصد تخفیف نمی‌تواند بیشتر از ۱۰۰ باشد");

        return new Coupon
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Code = code.Trim().ToUpperInvariant(),
            Title = title.Trim(),
            DiscountType = discountType,
            Value = value,
            MaxDiscountAmount = maxDiscount,
            ValidFromUtc = validFromUtc,
            ValidUntilUtc = validUntilUtc,
            MaxUsages = maxUsages,
            CurrentUsageCount = 0,
            MinInvoiceAmount = minInvoiceAmount ?? Money.Zero,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result<Money> ValidateAndCalculateDiscount(Money invoiceAmount, DateTime nowUtc)
    {
        if (!IsActive)
            return Error.Validation("coupon.inactive", "کوپن تخفیف غیرفعال است");

        if (nowUtc < ValidFromUtc || nowUtc > ValidUntilUtc)
            return Error.Validation("coupon.expired", "کوپن تخفیف منقضی شده یا هنوز شروع نشده است");

        if (CurrentUsageCount >= MaxUsages)
            return Error.Validation("coupon.usage_exhausted", "سقف مجاز استفاده از این کوپن تکمیل شده است");

        if (invoiceAmount < MinInvoiceAmount)
            return Error.Validation("coupon.min_amount_not_met", $"حداقل مبلغ فاکتور برای اعمال این کوپن {MinInvoiceAmount.ToTomans():N0} تومان است");

        Money discount;
        if (DiscountType == DiscountType.Percentage)
        {
            var calculatedRials = (long)Math.Round((invoiceAmount.Rials * (Value / 100m)));
            discount = Money.FromRials(calculatedRials);
        }
        else
        {
            discount = Money.FromRials((long)Value);
        }

        if (MaxDiscountAmount.HasValue && discount > MaxDiscountAmount.Value)
        {
            discount = MaxDiscountAmount.Value;
        }

        return discount;
    }

    public void IncrementUsage()
    {
        CurrentUsageCount++;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetActive(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class PaymentTransaction : AggregateRoot<Guid>
{
    public Guid InvoiceId { get; private set; }
    public Money Amount { get; private set; }
    public string GatewayProvider { get; private set; } = "PayPing";
    public string? Authority { get; private set; }
    public string? PaymentCode { get; private set; }
    public string? TrackingCode { get; private set; }
    public string? ReferenceId { get; private set; }
    public string? CardNumberMasked { get; private set; }
    public PaymentStatus Status { get; private set; } = PaymentStatus.Pending;
    public string IdempotencyKey { get; private set; } = string.Empty;
    /// <summary>Phase 4: why the gateway/verification rejected the payment (never card data).</summary>
    public string? FailureReason { get; private set; }
    /// <summary>Phase 4: when the gateway posted its return/callback for this attempt (SizPay), if it did.</summary>
    public DateTime? GatewayCallbackAtUtc { get; private set; }

    private PaymentTransaction() { }

    public static Result<PaymentTransaction> Initiate(
        Guid tenantId,
        Guid invoiceId,
        Money amount,
        string idempotencyKey,
        string gateway = "PayPing",
        string? authority = null,
        string? paymentCode = null)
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
            Authority = authority,
            PaymentCode = paymentCode ?? authority,
            Status = PaymentStatus.Pending,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void SetAuthority(string authority, string? paymentCode = null)
    {
        Authority = authority;
        PaymentCode = paymentCode ?? authority;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    /// <summary>
    /// Settles the attempt after a successful server-to-server gateway verification. Allowed from Pending, Failed or
    /// Cancelled (superseded/expired) because the gateway is authoritative: money it confirms as captured must be
    /// recorded. A Verified attempt is never re-verified (settlement happens once).
    /// </summary>
    public Result Verify(string trackingCode, string? referenceId, string? cardNumberMasked = null)
    {
        if (Status == PaymentStatus.Verified)
            return Error.Conflict("payment.already_processed", "این تراکنش قبلاً تأیید و تسویه شده است");
        Status = PaymentStatus.Verified;
        FailureReason = null;
        TrackingCode = trackingCode;
        ReferenceId = referenceId;
        CardNumberMasked = cardNumberMasked;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    /// <summary>Only a Pending attempt can fail; a settled payment is never downgraded by a late/duplicate callback.</summary>
    public Result MarkFailed(string reason)
    {
        if (Status != PaymentStatus.Pending)
            return Error.Conflict("payment.not_pending", "وضعیت این تراکنش قابل تغییر نیست");
        Status = PaymentStatus.Failed;
        FailureReason = string.IsNullOrWhiteSpace(reason) ? null : (reason.Length > 256 ? reason[..256] : reason);
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    /// <summary>An abandoned attempt (no gateway result within its window) is expired so a new attempt can start.</summary>
    public Result Expire()
    {
        if (Status != PaymentStatus.Pending)
            return Error.Conflict("payment.not_pending", "وضعیت این تراکنش قابل تغییر نیست");
        Status = PaymentStatus.Cancelled;
        FailureReason = "expired";
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public void RecordGatewayCallback(DateTime utcNow)
    {
        GatewayCallbackAtUtc ??= utcNow;
        UpdatedAtUtc = utcNow;
    }
}
