using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class NotificationEngine
{
    // Iran Quiet Hours: 22:00 to 08:00 (10 PM to 8 AM local time)
    public static bool IsQuietHours(DateTime utcTime)
    {
        // Iran Standard Time is UTC + 03:30
        var iranTime = utcTime.AddHours(3).AddMinutes(30);
        var hour = iranTime.Hour;
        return hour >= 22 || hour < 8;
    }

    public static int CalculateSmsParts(string text)
    {
        if (string.IsNullOrEmpty(text))
            return 1;

        // Check if text contains non-ASCII characters (e.g. Persian/Arabic/Unicode)
        bool isUnicode = text.Any(c => c > 127);

        if (isUnicode)
        {
            if (text.Length <= 70) return 1;
            return (int)Math.Ceiling((double)text.Length / 67.0);
        }
        else
        {
            if (text.Length <= 160) return 1;
            return (int)Math.Ceiling((double)text.Length / 153.0);
        }
    }

    public static string InterpolateTemplate(string templateContent, IReadOnlyDictionary<string, string> parameters)
    {
        if (string.IsNullOrEmpty(templateContent))
            return string.Empty;

        var result = templateContent;
        foreach (var (key, value) in parameters)
        {
            // Replace {Key} or {key}
            result = Regex.Replace(result, $"\\{{{key}\\}}", value ?? string.Empty, RegexOptions.IgnoreCase);
        }
        return result;
    }

    public Result<NotificationMessage> PrepareMessage(
        Guid tenantId,
        Guid recipientPersonId,
        string recipientPhone,
        NotificationTemplate template,
        IReadOnlyDictionary<string, string> parameters,
        DateTime nowUtc,
        TenantSmsWallet? wallet = null,
        NotificationPriority priority = NotificationPriority.Normal,
        bool forceSms = false)
    {
        var title = InterpolateTemplate(template.TitleFa, parameters);
        var body = InterpolateTemplate(template.BodyTemplateFa, parameters);

        var channel = forceSms ? NotificationChannel.Sms : template.PreferredChannel;

        // If preferred is Push/InApp and fallback enabled, we check channel
        int smsParts = 0;
        Money cost = Money.Zero;

        if (channel == NotificationChannel.Sms)
        {
            smsParts = CalculateSmsParts(body);
            cost = wallet != null ? wallet.UnitPricePerSmsPart * smsParts : Money.FromRials(1200 * smsParts);

            // Deduct from wallet if wallet provided
            if (wallet != null)
            {
                var deductionResult = wallet.DeductForSms(smsParts, recipientPhone);
                if (deductionResult.IsFailure)
                    return deductionResult.Error;
            }
        }

        var message = NotificationMessage.Create(
            tenantId,
            recipientPersonId,
            channel,
            title,
            body,
            priority,
            template.Key,
            smsParts,
            cost);

        // Quiet hours check for SMS: if non-critical SMS sent during quiet hours, defer
        if (channel == NotificationChannel.Sms && priority != NotificationPriority.Critical && IsQuietHours(nowUtc))
        {
            message.DeferForQuietHours();
        }
        else
        {
            message.MarkSent();
        }

        return message;
    }
}
