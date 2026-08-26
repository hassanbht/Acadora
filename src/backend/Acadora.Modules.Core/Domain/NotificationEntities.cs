using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum NotificationChannel
{
    InApp = 1,
    Push = 2,
    Sms = 3
}

public enum NotificationPriority
{
    Normal = 1,
    High = 2,
    Critical = 3
}

public enum NotificationStatus
{
    Queued = 1,
    Sent = 2,
    Delivered = 3,
    Failed = 4,
    Read = 5,
    DeferredForQuietHours = 6
}

public enum SmsWalletTransactionType
{
    Charge = 1,
    Deduction = 2,
    Adjustment = 3
}

public sealed class NotificationTemplate : AggregateRoot<Guid>
{
    public string Key { get; private set; } = string.Empty;
    public string TitleFa { get; private set; } = string.Empty;
    public string TitleEn { get; private set; } = string.Empty;
    public string BodyTemplateFa { get; private set; } = string.Empty;
    public string? BodyTemplateEn { get; private set; }
    public NotificationChannel PreferredChannel { get; private set; } = NotificationChannel.Push;
    public bool AllowSmsFallback { get; private set; } = true;
    public bool IsSystem { get; private set; } = true;
    public bool IsActive { get; private set; } = true;

    private NotificationTemplate() { }

    public static Result<NotificationTemplate> Create(
        Guid tenantId,
        string key,
        string titleFa,
        string titleEn,
        string bodyTemplateFa,
        string? bodyTemplateEn = null,
        NotificationChannel preferredChannel = NotificationChannel.Push,
        bool allowSmsFallback = true,
        bool isSystem = false)
    {
        if (string.IsNullOrWhiteSpace(key))
            return Error.Validation("notification_template.key_empty", "کلید شناسه قالب پیام الزامی است");
        if (string.IsNullOrWhiteSpace(titleFa))
            return Error.Validation("notification_template.title_fa_empty", "عنوان فارسی قالب الزامی است");
        if (string.IsNullOrWhiteSpace(bodyTemplateFa))
            return Error.Validation("notification_template.body_empty", "متن قالب پیام الزامی است");

        return new NotificationTemplate
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Key = key.Trim().ToLowerInvariant(),
            TitleFa = titleFa.Trim(),
            TitleEn = titleEn?.Trim() ?? string.Empty,
            BodyTemplateFa = bodyTemplateFa.Trim(),
            BodyTemplateEn = bodyTemplateEn?.Trim(),
            PreferredChannel = preferredChannel,
            AllowSmsFallback = allowSmsFallback,
            IsSystem = isSystem,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void Update(string titleFa, string titleEn, string bodyTemplateFa, string? bodyTemplateEn, NotificationChannel preferredChannel, bool allowSmsFallback)
    {
        TitleFa = titleFa.Trim();
        TitleEn = titleEn.Trim();
        BodyTemplateFa = bodyTemplateFa.Trim();
        BodyTemplateEn = bodyTemplateEn?.Trim();
        PreferredChannel = preferredChannel;
        AllowSmsFallback = allowSmsFallback;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class NotificationMessage : AggregateRoot<Guid>
{
    public Guid RecipientPersonId { get; private set; }
    public string? TemplateKey { get; private set; }
    public NotificationChannel ChannelUsed { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Body { get; private set; } = string.Empty;
    public NotificationPriority Priority { get; private set; } = NotificationPriority.Normal;
    public NotificationStatus Status { get; private set; } = NotificationStatus.Queued;
    public DateTime? SentAtUtc { get; private set; }
    public DateTime? ReadAtUtc { get; private set; }
    public string? ExternalTrackingId { get; private set; }
    public string? ErrorMessage { get; private set; }
    public int SmsPartsCount { get; private set; } = 0;
    public Money Cost { get; private set; } = Money.Zero;

    private NotificationMessage() { }

    public static NotificationMessage Create(
        Guid tenantId,
        Guid recipientPersonId,
        NotificationChannel channel,
        string title,
        string body,
        NotificationPriority priority = NotificationPriority.Normal,
        string? templateKey = null,
        int smsPartsCount = 0,
        Money? cost = null)
    {
        return new NotificationMessage
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            RecipientPersonId = recipientPersonId,
            TemplateKey = templateKey,
            ChannelUsed = channel,
            Title = title.Trim(),
            Body = body.Trim(),
            Priority = priority,
            Status = NotificationStatus.Queued,
            SmsPartsCount = smsPartsCount,
            Cost = cost ?? Money.Zero,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void MarkSent(string? trackingId = null)
    {
        Status = NotificationStatus.Sent;
        SentAtUtc = DateTime.UtcNow;
        ExternalTrackingId = trackingId;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkDelivered()
    {
        Status = NotificationStatus.Delivered;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkRead(DateTime readAtUtc)
    {
        Status = NotificationStatus.Read;
        ReadAtUtc = readAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkFailed(string error)
    {
        Status = NotificationStatus.Failed;
        ErrorMessage = error;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void DeferForQuietHours()
    {
        Status = NotificationStatus.DeferredForQuietHours;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class TenantSmsWallet : AggregateRoot<Guid>
{
    public Money Balance { get; private set; } = Money.Zero;
    public int TotalSmsSentCount { get; private set; } = 0;
    public Money UnitPricePerSmsPart { get; private set; } = Money.FromRials(1200); // 120 Tomans / part

    private readonly List<SmsWalletTransaction> _transactions = new();
    public IReadOnlyCollection<SmsWalletTransaction> Transactions => _transactions.AsReadOnly();

    private TenantSmsWallet() { }

    public static TenantSmsWallet Create(Guid tenantId, Money? initialCharge = null, Money? unitPrice = null)
    {
        var wallet = new TenantSmsWallet
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Balance = Money.Zero,
            UnitPricePerSmsPart = unitPrice ?? Money.FromRials(1200),
            CreatedAtUtc = DateTime.UtcNow
        };

        if (initialCharge.HasValue && initialCharge.Value.Rials > 0)
        {
            wallet.Credit(initialCharge.Value, "شارژ اولیه کیف پول پیامک");
        }

        return wallet;
    }

    public SmsWalletTransaction Credit(Money amount, string description, string? referenceId = null)
    {
        Balance += amount;
        var tx = new SmsWalletTransaction(TenantId, Id, SmsWalletTransactionType.Charge, amount, Balance, description, referenceId);
        _transactions.Add(tx);
        UpdatedAtUtc = DateTime.UtcNow;
        return tx;
    }

    public Result<SmsWalletTransaction> DeductForSms(int smsPartsCount, string recipientPhone)
    {
        var cost = UnitPricePerSmsPart * smsPartsCount;
        if (Balance < cost)
            return Error.Conflict("sms_wallet.insufficient_balance", $"اعتبار کیف پول پیامک کافی نیست (موجودی: {Balance.ToTomans():N0} تومان، هزینه: {cost.ToTomans():N0} تومان)");

        Balance -= cost;
        TotalSmsSentCount += smsPartsCount;
        var description = $"ارسال پیامک ({smsPartsCount} پارت) به {recipientPhone}";
        var tx = new SmsWalletTransaction(TenantId, Id, SmsWalletTransactionType.Deduction, cost, Balance, description);
        _transactions.Add(tx);
        UpdatedAtUtc = DateTime.UtcNow;
        return tx;
    }
}

public sealed class SmsWalletTransaction : Entity<Guid>
{
    public Guid WalletId { get; private set; }
    public SmsWalletTransactionType Type { get; private set; }
    public Money Amount { get; private set; }
    public Money BalanceAfter { get; private set; }
    public string Description { get; private set; } = string.Empty;
    public string? ReferenceId { get; private set; }

    internal SmsWalletTransaction() { }

    internal SmsWalletTransaction(
        Guid tenantId,
        Guid walletId,
        SmsWalletTransactionType type,
        Money amount,
        Money balanceAfter,
        string description,
        string? referenceId = null)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        WalletId = walletId;
        Type = type;
        Amount = amount;
        BalanceAfter = balanceAfter;
        Description = description;
        ReferenceId = referenceId;
        CreatedAtUtc = DateTime.UtcNow;
    }
}
