using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum PaymentGatewayProvider
{
    PayPing = 1,
    Sandbox = 2,
    Manual = 3
}

public enum ManualPaymentMethod
{
    Cash = 1,
    CardToCard = 2,
    POS = 3,
    BankTransfer = 4
}

public enum ManualReceiptStatus
{
    PendingApproval = 1,
    Approved = 2,
    Rejected = 3
}

public enum ExpenseCategory
{
    Rent = 1,
    Salary = 2,
    Utilities = 3,
    Materials = 4,
    Equipment = 5,
    Maintenance = 6,
    Marketing = 7,
    Other = 8
}

public enum ExpenseStatus
{
    Draft = 1,
    Approved = 2,
    Paid = 3,
    Cancelled = 4
}

public enum RefundStatus
{
    Pending = 1,
    Completed = 2,
    Cancelled = 3
}

public sealed class TenantPaymentConfig : AggregateRoot<Guid>
{
    public PaymentGatewayProvider Provider { get; private set; } = PaymentGatewayProvider.PayPing;
    public string ApiKeyEncrypted { get; private set; } = string.Empty;
    public string ApiKeyHint { get; private set; } = string.Empty;
    public string MerchantDisplayName { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;
    public bool IsSandbox { get; private set; } = false;
    public DateTime? ConnectedAtUtc { get; private set; }
    public DateTime? LastVerifiedAtUtc { get; private set; }
    public string? LastError { get; private set; }

    private TenantPaymentConfig() { }

    public static Result<TenantPaymentConfig> Create(
        Guid tenantId,
        PaymentGatewayProvider provider,
        string apiKey,
        string merchantDisplayName,
        bool isSandbox = false)
    {
        if (string.IsNullOrWhiteSpace(apiKey))
            return Error.Validation("payment_config.api_key_empty", "کلید درگاه پرداخت (API Key) الزامی است");

        var cleanKey = apiKey.Trim();
        var hint = cleanKey.Length > 4 ? $"••••{cleanKey[^4..]}" : "••••";

        return new TenantPaymentConfig
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Provider = provider,
            ApiKeyEncrypted = cleanKey, // In production, encrypted with KMS/DataProtection
            ApiKeyHint = hint,
            MerchantDisplayName = merchantDisplayName?.Trim() ?? string.Empty,
            IsActive = true,
            IsSandbox = isSandbox,
            ConnectedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateCredentials(string newApiKey, string merchantDisplayName, bool isSandbox)
    {
        if (!string.IsNullOrWhiteSpace(newApiKey))
        {
            var clean = newApiKey.Trim();
            ApiKeyEncrypted = clean;
            ApiKeyHint = clean.Length > 4 ? $"••••{clean[^4..]}" : "••••";
        }
        MerchantDisplayName = merchantDisplayName?.Trim() ?? MerchantDisplayName;
        IsSandbox = isSandbox;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetActive(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkVerified(DateTime verifiedAtUtc)
    {
        LastVerifiedAtUtc = verifiedAtUtc;
        LastError = null;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkFailed(string error)
    {
        LastError = error;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class ManualPaymentReceipt : AggregateRoot<Guid>
{
    public Guid InvoiceId { get; private set; }
    public Guid BillingAccountId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public Money Amount { get; private set; } = Money.Zero;
    public ManualPaymentMethod Method { get; private set; }
    public string TrackingNumber { get; private set; } = string.Empty;
    public string? CardLast4Digits { get; private set; }
    public DateTime PaidAtUtc { get; private set; }
    public string? ReceiptAttachmentPath { get; private set; }
    public string? Notes { get; private set; }
    public ManualReceiptStatus Status { get; private set; } = ManualReceiptStatus.PendingApproval;
    public Guid? ReviewedByStaffPersonId { get; private set; }
    public DateTime? ReviewedAtUtc { get; private set; }
    public string? RejectionReason { get; private set; }

    private ManualPaymentReceipt() { }

    public static Result<ManualPaymentReceipt> Submit(
        Guid tenantId,
        Guid invoiceId,
        Guid billingAccountId,
        Guid studentPersonId,
        Money amount,
        ManualPaymentMethod method,
        string trackingNumber,
        DateTime paidAtUtc,
        string? cardLast4Digits = null,
        string? receiptAttachmentPath = null,
        string? notes = null)
    {
        if (amount.Rials <= 0)
            return Error.Validation("receipt.invalid_amount", "مبلغ رسید پرداختی باید بیشتر از صفر باشد");
        if (string.IsNullOrWhiteSpace(trackingNumber))
            return Error.Validation("receipt.tracking_empty", "شماره پیگیری یا ارجاع رسید الزامی است");

        return new ManualPaymentReceipt
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            InvoiceId = invoiceId,
            BillingAccountId = billingAccountId,
            StudentPersonId = studentPersonId,
            Amount = amount,
            Method = method,
            TrackingNumber = trackingNumber.Trim(),
            CardLast4Digits = cardLast4Digits?.Trim(),
            PaidAtUtc = paidAtUtc,
            ReceiptAttachmentPath = receiptAttachmentPath?.Trim(),
            Notes = notes?.Trim(),
            Status = ManualReceiptStatus.PendingApproval,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Approve(Guid staffPersonId, DateTime approvedAtUtc)
    {
        if (Status != ManualReceiptStatus.PendingApproval)
            return Error.Conflict("receipt.not_pending", "این رسید در وضعیت بررسی قرار ندارد");

        Status = ManualReceiptStatus.Approved;
        ReviewedByStaffPersonId = staffPersonId;
        ReviewedAtUtc = approvedAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result Reject(Guid staffPersonId, string reason, DateTime rejectedAtUtc)
    {
        if (Status != ManualReceiptStatus.PendingApproval)
            return Error.Conflict("receipt.not_pending", "این رسید در وضعیت بررسی قرار ندارد");
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("receipt.rejection_reason_empty", "دلیل عدم تأیید رسید الزامی است");

        Status = ManualReceiptStatus.Rejected;
        ReviewedByStaffPersonId = staffPersonId;
        RejectionReason = reason.Trim();
        ReviewedAtUtc = rejectedAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed class Expense : AggregateRoot<Guid>
{
    public Guid? BranchId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public ExpenseCategory Category { get; private set; }
    public Money Amount { get; private set; } = Money.Zero;
    public DateTime ExpenseDateUtc { get; private set; }
    public string? ReceiptAttachmentPath { get; private set; }
    public Guid CreatedByPersonId { get; private set; }
    public ExpenseStatus Status { get; private set; } = ExpenseStatus.Draft;

    private Expense() { }

    public static Result<Expense> Create(
        Guid tenantId,
        string title,
        ExpenseCategory category,
        Money amount,
        DateTime expenseDateUtc,
        Guid createdByPersonId,
        Guid? branchId = null,
        string? description = null,
        string? receiptAttachmentPath = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("expense.title_empty", "عنوان هزینه الزامی است");
        if (amount.Rials <= 0)
            return Error.Validation("expense.invalid_amount", "مبلغ هزینه باید بیشتر از صفر باشد");

        return new Expense
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            BranchId = branchId,
            Title = title.Trim(),
            Category = category,
            Amount = amount,
            ExpenseDateUtc = expenseDateUtc,
            CreatedByPersonId = createdByPersonId,
            Description = description?.Trim(),
            ReceiptAttachmentPath = receiptAttachmentPath?.Trim(),
            Status = ExpenseStatus.Approved,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void MarkPaid()
    {
        Status = ExpenseStatus.Paid;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Cancel()
    {
        Status = ExpenseStatus.Cancelled;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class RefundRecord : AggregateRoot<Guid>
{
    public Guid InvoiceId { get; private set; }
    public Guid BillingAccountId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public Money Amount { get; private set; } = Money.Zero;
    public string Reason { get; private set; } = string.Empty;
    public Guid CorrelationId { get; private set; }
    public Guid ApprovedByStaffPersonId { get; private set; }
    public RefundStatus Status { get; private set; } = RefundStatus.Completed;
    /// <summary>Phase 4: the captured payment being refunded (optional; when set, the refund is capped by that payment).</summary>
    public Guid? PaymentTransactionId { get; private set; }
    /// <summary>Phase 4: Idempotency-Key of the refund command (unique per tenant) and the hash of its body.</summary>
    public string? IdempotencyKey { get; private set; }
    public string? RequestHash { get; private set; }
    /// <summary>Phase 4: the authenticated user who executed the refund (from the token, never the request body).</summary>
    public Guid? CreatedByUserId { get; private set; }

    private RefundRecord() { }

    public static Result<RefundRecord> Create(
        Guid tenantId,
        Guid invoiceId,
        Guid billingAccountId,
        Guid studentPersonId,
        Money amount,
        string reason,
        Guid approvedByStaffPersonId,
        Guid correlationId,
        Guid? paymentTransactionId = null,
        string? idempotencyKey = null,
        string? requestHash = null,
        Guid? createdByUserId = null)
    {
        if (amount.Rials <= 0)
            return Error.Validation("refund.invalid_amount", "مبلغ استرداد باید بیشتر از صفر باشد");
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("refund.reason_empty", "علت استرداد وجه الزامی است");

        return new RefundRecord
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            InvoiceId = invoiceId,
            BillingAccountId = billingAccountId,
            StudentPersonId = studentPersonId,
            Amount = amount,
            Reason = reason.Trim(),
            CorrelationId = correlationId,
            ApprovedByStaffPersonId = approvedByStaffPersonId,
            Status = RefundStatus.Completed,
            PaymentTransactionId = paymentTransactionId,
            IdempotencyKey = idempotencyKey?.Trim(),
            RequestHash = requestHash,
            CreatedByUserId = createdByUserId,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
