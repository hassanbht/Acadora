using Acadora.SharedKernel;
using Acadora.Modules.Finance.Domain.Gateways;

namespace Acadora.Modules.Finance.Domain;

public enum PaymentGatewayProvider
{
    PayPing = 1,
    Sandbox = 2,
    Manual = 3,
    SizPay = 4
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
    public string EncryptedCredentials { get; private set; } = string.Empty;
    public string CredentialHint { get; private set; } = string.Empty;
    public string MerchantDisplayName { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;
    public bool IsSandbox { get; private set; } = false;
    public DateTime? ConnectedAtUtc { get; private set; }
    public DateTime? LastVerifiedAtUtc { get; private set; }
    public string? LastError { get; private set; }

    // Backward-compatibility properties
    public string ApiKeyEncrypted => EncryptedCredentials;
    public string ApiKeyHint => CredentialHint;
    public bool Enabled => IsActive && DeletedAtUtc == null;
    public void Disable() => IsActive = false;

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
            EncryptedCredentials = cleanKey,
            CredentialHint = hint,
            MerchantDisplayName = merchantDisplayName?.Trim() ?? string.Empty,
            IsActive = true,
            IsSandbox = isSandbox,
            ConnectedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public static Result<TenantPaymentConfig> CreatePayPing(
        Guid tenantId,
        string apiKey,
        string merchantDisplayName,
        bool isSandbox,
        IPaymentCredentialProtector protector)
    {
        if (string.IsNullOrWhiteSpace(apiKey))
            return Error.Validation("payment_config.api_key_empty", "کلید درگاه پرداخت (API Key) الزامی است");

        var clean = apiKey.Trim();
        var hint = clean.Length > 4 ? $"••••{clean[^4..]}" : "••••";
        var payload = System.Text.Json.JsonSerializer.Serialize(new { ApiKey = clean });
        var encrypted = protector.Protect(payload);

        return new TenantPaymentConfig
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Provider = PaymentGatewayProvider.PayPing,
            EncryptedCredentials = encrypted,
            CredentialHint = hint,
            MerchantDisplayName = merchantDisplayName?.Trim() ?? string.Empty,
            IsActive = true,
            IsSandbox = isSandbox,
            ConnectedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public static Result<TenantPaymentConfig> CreateSizPay(
        Guid tenantId,
        string merchantId,
        string terminalId,
        string key,
        string iv,
        string? signKey,
        string? baseUrl,
        string merchantDisplayName,
        bool isSandbox,
        IPaymentCredentialProtector protector)
    {
        if (string.IsNullOrWhiteSpace(merchantId))
            return Error.Validation("payment_config.merchant_id_empty", "شناسه پذیرنده سیزپی الزامی است");
        if (string.IsNullOrWhiteSpace(terminalId))
            return Error.Validation("payment_config.terminal_id_empty", "شناسه ترمینال سیزپی الزامی است");
        if (string.IsNullOrWhiteSpace(key))
            return Error.Validation("payment_config.key_empty", "کلید رمزنگاری سیزپی الزامی است");
        if (string.IsNullOrWhiteSpace(iv))
            return Error.Validation("payment_config.iv_empty", "کلید IV سیزپی الزامی است");

        var m = merchantId.Trim();
        var t = terminalId.Trim();
        var k = key.Trim();
        var v = iv.Trim();
        var s = string.IsNullOrWhiteSpace(signKey) ? null : signKey.Trim();
        var b = string.IsNullOrWhiteSpace(baseUrl) ? "https://rt.sizpay.ir" : baseUrl.Trim().TrimEnd('/');

        var hint = t.Length > 4 ? $"••••{t[^4..]}" : $"••••{t}";
        var payload = System.Text.Json.JsonSerializer.Serialize(new
        {
            MerchantId = m,
            TerminalId = t,
            Key = k,
            IV = v,
            SignKey = s,
            BaseUrl = b
        });
        var encrypted = protector.Protect(payload);

        return new TenantPaymentConfig
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Provider = PaymentGatewayProvider.SizPay,
            EncryptedCredentials = encrypted,
            CredentialHint = hint,
            MerchantDisplayName = merchantDisplayName?.Trim() ?? string.Empty,
            IsActive = true,
            IsSandbox = isSandbox,
            ConnectedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public static Result<TenantPaymentConfig> CreateSizPayFromKeyData(
        Guid tenantId,
        string keyData,
        string? signKey,
        string? baseUrl,
        string merchantDisplayName,
        bool isSandbox,
        IPaymentCredentialProtector protector)
    {
        if (string.IsNullOrWhiteSpace(keyData))
            return Error.Validation("payment_config.keydata_empty", "داده‌های کلید سیزپی (KeyData) الزامی است");

        if (!ParseSizPayKeyData(keyData.Trim(), out var merchant, out var terminal, out var key, out var iv))
            return Error.Validation("payment_config.keydata_invalid", "فرمت داده‌های کلید سیزپی نامعتبر است");

        return CreateSizPay(tenantId, merchant!, terminal!, key!, iv!, signKey, baseUrl, merchantDisplayName, isSandbox, protector);
    }

    public static Result<TenantPaymentConfig> CreateSizPayFromKeyData(
        Guid tenantId,
        string keyData,
        string merchantDisplayName,
        bool isSandbox,
        IPaymentCredentialProtector protector) =>
        CreateSizPayFromKeyData(tenantId, keyData, null, null, merchantDisplayName, isSandbox, protector);

    public static bool ParseSizPayKeyData(string keyData, out string? merchant, out string? terminal, out string? key, out string? iv)
    {
        merchant = null;
        terminal = null;
        key = null;
        iv = null;

        if (string.IsNullOrWhiteSpace(keyData) || !keyData.StartsWith("V0", StringComparison.Ordinal))
            return false;

        var parts = new List<string>();
        var i = 2;
        while (i + 3 <= keyData.Length)
        {
            if (!int.TryParse(keyData.AsSpan(i, 3), System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture, out var len) || len <= 0 || i + 3 + len > keyData.Length)
                return false;
            parts.Add(keyData.Substring(i + 3, len));
            i += 3 + len;
        }
        if (i != keyData.Length || parts.Count < 3) return false;

        try
        {
            var ids = System.Text.Encoding.UTF8.GetString(Convert.FromBase64String(parts[0]));
            if (ids.Length > 8 && ids.All(char.IsDigit))
            {
                merchant = ids[..^8];
                terminal = ids[^8..];
            }
        }
        catch (FormatException) { return false; }

        key = parts[1];
        iv = parts[2];
        return merchant != null && terminal != null && key != null && iv != null;
    }

    public string? GetPayPingApiKey(IPaymentCredentialProtector protector)
    {
        if (string.IsNullOrWhiteSpace(EncryptedCredentials)) return null;
        var decrypted = protector.Unprotect(EncryptedCredentials);
        if (string.IsNullOrWhiteSpace(decrypted))
        {
            // Fallback for unencrypted legacy keys
            return EncryptedCredentials;
        }

        try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(decrypted);
            if (doc.RootElement.TryGetProperty("ApiKey", out var prop))
                return prop.GetString();
        }
        catch (System.Text.Json.JsonException)
        {
            return decrypted;
        }
        return decrypted;
    }

    public ResolvedSizPayCredentials? GetSizPayCredentials(IPaymentCredentialProtector protector)
    {
        if (string.IsNullOrWhiteSpace(EncryptedCredentials)) return null;
        var decrypted = protector.Unprotect(EncryptedCredentials);
        if (string.IsNullOrWhiteSpace(decrypted))
        {
            if (ParseSizPayKeyData(EncryptedCredentials, out var mLegacy, out var tLegacy, out var kLegacy, out var vLegacy))
                return new ResolvedSizPayCredentials(mLegacy!, tLegacy!, kLegacy!, vLegacy!, null, "https://rt.sizpay.ir");
            return null;
        }

        try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(decrypted);
            var root = doc.RootElement;
            var m = root.TryGetProperty("MerchantId", out var mp) ? mp.GetString() : null;
            var t = root.TryGetProperty("TerminalId", out var tp) ? tp.GetString() : null;
            var k = root.TryGetProperty("Key", out var kp) ? kp.GetString() : null;
            var v = root.TryGetProperty("IV", out var vp) ? vp.GetString() : null;
            var s = root.TryGetProperty("SignKey", out var sp) ? sp.GetString() : null;
            var b = root.TryGetProperty("BaseUrl", out var bp) ? bp.GetString() : "https://rt.sizpay.ir";

            if (!string.IsNullOrWhiteSpace(m) && !string.IsNullOrWhiteSpace(t) && !string.IsNullOrWhiteSpace(k) && !string.IsNullOrWhiteSpace(v))
                return new ResolvedSizPayCredentials(m, t, k, v, s, string.IsNullOrWhiteSpace(b) ? "https://rt.sizpay.ir" : b);
        }
        catch (System.Text.Json.JsonException)
        {
            if (ParseSizPayKeyData(decrypted, out var mLegacy, out var tLegacy, out var kLegacy, out var vLegacy))
                return new ResolvedSizPayCredentials(mLegacy!, tLegacy!, kLegacy!, vLegacy!, null, "https://rt.sizpay.ir");
        }
        return null;
    }

    public void UpdatePayPingCredentials(string apiKey, string merchantDisplayName, bool isSandbox, IPaymentCredentialProtector protector)
    {
        if (!string.IsNullOrWhiteSpace(apiKey))
        {
            var clean = apiKey.Trim();
            var payload = System.Text.Json.JsonSerializer.Serialize(new { ApiKey = clean });
            EncryptedCredentials = protector.Protect(payload);
            CredentialHint = clean.Length > 4 ? $"••••{clean[^4..]}" : "••••";
        }
        MerchantDisplayName = merchantDisplayName?.Trim() ?? MerchantDisplayName;
        IsSandbox = isSandbox;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void UpdateSizPayCredentials(string merchantId, string terminalId, string key, string iv, string? signKey, string? baseUrl, string merchantDisplayName, bool isSandbox, IPaymentCredentialProtector protector)
    {
        var m = merchantId.Trim();
        var t = terminalId.Trim();
        var k = key.Trim();
        var v = iv.Trim();
        var s = string.IsNullOrWhiteSpace(signKey) ? null : signKey.Trim();
        var b = string.IsNullOrWhiteSpace(baseUrl) ? "https://rt.sizpay.ir" : baseUrl.Trim().TrimEnd('/');

        var payload = System.Text.Json.JsonSerializer.Serialize(new
        {
            MerchantId = m,
            TerminalId = t,
            Key = k,
            IV = v,
            SignKey = s,
            BaseUrl = b
        });
        EncryptedCredentials = protector.Protect(payload);
        CredentialHint = t.Length > 4 ? $"••••{t[^4..]}" : $"••••{t}";
        MerchantDisplayName = merchantDisplayName?.Trim() ?? MerchantDisplayName;
        IsSandbox = isSandbox;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void UpdateCredentials(string newApiKey, string merchantDisplayName, bool isSandbox)
    {
        if (!string.IsNullOrWhiteSpace(newApiKey))
        {
            var clean = newApiKey.Trim();
            EncryptedCredentials = clean;
            CredentialHint = clean.Length > 4 ? $"••••{clean[^4..]}" : "••••";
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
