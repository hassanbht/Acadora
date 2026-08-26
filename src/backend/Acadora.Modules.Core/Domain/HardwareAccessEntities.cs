using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class NfcCardBinding : AggregateRoot<Guid>
{
    private static readonly Regex HexUidRegex = new(@"^[0-9A-Fa-f]{8,16}$", RegexOptions.Compiled);

    public Guid PersonId { get; private set; }
    public string CardHexUid { get; private set; } = string.Empty;
    public string CardLabel { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;
    public DateTime AssignedAtUtc { get; private set; }

    private NfcCardBinding() { }

    public static Result<NfcCardBinding> Create(
        Guid tenantId,
        Guid personId,
        string cardHexUid,
        string cardLabel)
    {
        var cleanUid = cardHexUid.Trim().Replace(":", string.Empty).Replace("-", string.Empty).ToUpperInvariant();
        if (!HexUidRegex.IsMatch(cleanUid))
        {
            return Error.Validation("nfc.invalid_uid", "شناسه سخت‌افزاری کارت (UID) باید ۸ تا ۱۶ کاراکتر هگزادسیمال باشد");
        }

        return new NfcCardBinding
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            CardHexUid = cleanUid,
            CardLabel = cardLabel.Trim(),
            IsActive = true,
            AssignedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void Deactivate()
    {
        IsActive = false;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed record NfcScanResult(
    bool IsAuthorized,
    Guid? PersonId,
    string? CardHexUid,
    string Message);

public sealed class NfcHardwareGateway
{
    public NfcScanResult ProcessCardScan(string rawHexUid, IEnumerable<NfcCardBinding> registeredCards)
    {
        var cleanUid = rawHexUid.Trim().Replace(":", string.Empty).Replace("-", string.Empty).ToUpperInvariant();

        var matched = registeredCards
            .FirstOrDefault(c => c.IsActive && string.Equals(c.CardHexUid, cleanUid, StringComparison.OrdinalIgnoreCase));

        if (matched == null)
        {
            return new NfcScanResult(false, null, cleanUid, "کارت شناسایی در سیستم تعریف نشده یا غیرفعال است");
        }

        return new NfcScanResult(true, matched.PersonId, cleanUid, "احراز هویت کارت با موفقیت انجام شد");
    }
}
