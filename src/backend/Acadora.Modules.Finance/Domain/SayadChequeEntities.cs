using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum ChequeStatus
{
    Received = 1,       // دریافت شده
    InCollection = 2,   // در جریان وصول / واگذار شده به بانک
    Cleared = 3,        // وصول شده
    Bounced = 4,        // برگشت خورده
    Returned = 5        // عودت داده شده به صادرکننده
}

public sealed class SayadCheque : AggregateRoot<Guid>
{
    private static readonly Regex SayadIdRegex = new(@"^\d{16}$", RegexOptions.Compiled);

    public Guid? InvoiceId { get; private set; }
    public Guid PayerPersonId { get; private set; }
    public string SayadId16Digits { get; private set; } = string.Empty;
    public string BankName { get; private set; } = string.Empty;
    public string? BranchName { get; private set; }
    public Money Amount { get; private set; }
    public DateOnly DueDate { get; private set; }
    public ChequeStatus Status { get; private set; } = ChequeStatus.Received;
    public string? ImageStoragePath { get; private set; }
    public DateTime? ClearedAtUtc { get; private set; }
    public DateTime? BouncedAtUtc { get; private set; }
    public string? BounceReason { get; private set; }

    private SayadCheque() { }

    public static Result<SayadCheque> Create(
        Guid tenantId,
        Guid payerPersonId,
        string sayadId16Digits,
        string bankName,
        Money amount,
        DateOnly dueDate,
        Guid? invoiceId = null,
        string? branchName = null,
        string? imageStoragePath = null)
    {
        var cleanSayad = sayadId16Digits.Trim().Replace("-", string.Empty).Replace(" ", string.Empty);
        if (!SayadIdRegex.IsMatch(cleanSayad))
        {
            return Error.Validation("cheque.invalid_sayad_id", "شناسه صیاد باید دقیقاً ۱۶ رقم عددی باشد");
        }

        if (amount.Rials <= 0)
        {
            return Error.Validation("cheque.invalid_amount", "مبلغ چک باید بیشتر از صفر باشد");
        }

        return new SayadCheque
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            InvoiceId = invoiceId,
            PayerPersonId = payerPersonId,
            SayadId16Digits = cleanSayad,
            BankName = bankName.Trim(),
            BranchName = branchName?.Trim(),
            Amount = amount,
            DueDate = dueDate,
            Status = ChequeStatus.Received,
            ImageStoragePath = imageStoragePath?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result MarkInCollection()
    {
        if (Status != ChequeStatus.Received)
        {
            return Error.Validation("cheque.invalid_transition", "فقط چک‌های دریافت‌شده امکان واگذاری به بانک را دارند");
        }

        Status = ChequeStatus.InCollection;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result MarkCleared()
    {
        if (Status != ChequeStatus.Received && Status != ChequeStatus.InCollection)
        {
            return Error.Validation("cheque.invalid_transition", "چک در وضعیت فعلی امکان وصول ندارد");
        }

        Status = ChequeStatus.Cleared;
        ClearedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result MarkBounced(string reason)
    {
        if (Status == ChequeStatus.Cleared || Status == ChequeStatus.Returned)
        {
            return Error.Validation("cheque.invalid_transition", "چک وصول شده یا عودت داده شده امکان برگشت ندارد");
        }

        Status = ChequeStatus.Bounced;
        BouncedAtUtc = DateTime.UtcNow;
        BounceReason = reason.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result MarkReturned(string reason)
    {
        if (Status == ChequeStatus.Cleared)
        {
            return Error.Validation("cheque.invalid_transition", "چک وصول شده امکان عودت ندارد");
        }

        Status = ChequeStatus.Returned;
        BounceReason = reason.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}
