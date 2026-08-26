using Acadora.SharedKernel.IranLocale;

namespace Acadora.Modules.Core.Domain;

public sealed class StudentAccessNotificationDispatcher
{
    public string BuildAccessNotificationMessage(
        string studentName,
        AccessEventType eventType,
        string? pickupPersonName,
        DateTime timestampUtc)
    {
        var localTime = timestampUtc.AddHours(3.5);
        var timeStr = PersianTextNormalizer.ToPersianDigits(localTime.ToString("HH:mm"));
        var normStudent = PersianTextNormalizer.Normalize(studentName);

        if (eventType == AccessEventType.CheckIn)
        {
            return $"والدین گرامی، هنرجو {normStudent} در ساعت {timeStr} وارد آکادمی شد.";
        }

        var pickupStr = string.IsNullOrWhiteSpace(pickupPersonName)
            ? "شخص مجاز"
            : PersianTextNormalizer.Normalize(pickupPersonName);

        return $"والدین گرامی، هنرجو {normStudent} در ساعت {timeStr} توسط {pickupStr} تحویل گرفته شد و از آکادمی خارج گردید.";
    }
}
