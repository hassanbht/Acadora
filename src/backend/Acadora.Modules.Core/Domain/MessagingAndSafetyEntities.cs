using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class InAppChatMessage : AggregateRoot<Guid>
{
    public Guid SenderUserId { get; private set; }
    public Guid RecipientUserId { get; private set; }
    public string OriginalContent { get; private set; } = string.Empty;
    public string SanitizedContent { get; private set; } = string.Empty;
    public bool IsDelivered { get; private set; } = true;
    public bool IsDelayedForWorkingHours { get; private set; } = false;
    public DateTime SentAtUtc { get; private set; }

    private InAppChatMessage() { }

    public static InAppChatMessage Create(
        Guid tenantId,
        Guid senderUserId,
        Guid recipientUserId,
        string originalContent,
        string sanitizedContent,
        bool isDelayedForWorkingHours)
    {
        return new InAppChatMessage
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            SenderUserId = senderUserId,
            RecipientUserId = recipientUserId,
            OriginalContent = originalContent.Trim(),
            SanitizedContent = sanitizedContent.Trim(),
            IsDelivered = !isDelayedForWorkingHours,
            IsDelayedForWorkingHours = isDelayedForWorkingHours,
            SentAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed record MessageSafetyCheckResult(
    bool IsClean,
    string SanitizedContent,
    bool IsOutsideWorkingHours,
    string? WarningMessage);

public sealed class CommunicationSafetyShield
{
    // Regex matches 11-digit Iranian mobile numbers starting with 09 or +989
    private static readonly Regex PhoneRegex = new(@"(?:0|\+98)?9\d{9}", RegexOptions.Compiled);
    // Regex matches external URLs
    private static readonly Regex UrlRegex = new(@"https?:\/\/[^\s]+", RegexOptions.Compiled | RegexOptions.IgnoreCase);

    public MessageSafetyCheckResult InspectAndSanitize(
        string messageContent,
        TimeOnly messageTimeLocal,
        TimeOnly workingHoursStart,
        TimeOnly workingHoursEnd)
    {
        var sanitized = messageContent;
        var hasSensitiveData = false;

        // 1. Mask phone numbers
        if (PhoneRegex.IsMatch(sanitized))
        {
            sanitized = PhoneRegex.Replace(sanitized, "[شماره تماس فیلتر شد]");
            hasSensitiveData = true;
        }

        // 2. Mask external URLs
        if (UrlRegex.IsMatch(sanitized))
        {
            sanitized = UrlRegex.Replace(sanitized, "[لینک خارجی فیلتر شد]");
            hasSensitiveData = true;
        }

        // 3. Check working hours policy (e.g. 08:00 to 20:00)
        var isOutsideWorkingHours = messageTimeLocal < workingHoursStart || messageTimeLocal > workingHoursEnd;

        string? warning = null;
        if (hasSensitiveData && isOutsideWorkingHours)
        {
            warning = "پیام حاوی اطلاعات حساس پالایش شد و به دلیل ارسال در ساعات غیرکاری، فردا صبح ارسال خواهد شد.";
        }
        else if (hasSensitiveData)
        {
            warning = "جهت حفظ حریم خصوصی، شماره تماس یا لینک خارجی از پیام حذف گردید.";
        }
        else if (isOutsideWorkingHours)
        {
            warning = "پیام در ساعات استراحت استاد ثبت شد و ساعت ۸:۰۰ صبح فردا تحویل داده می‌شود.";
        }

        return new MessageSafetyCheckResult(!hasSensitiveData, sanitized, isOutsideWorkingHours, warning);
    }
}
