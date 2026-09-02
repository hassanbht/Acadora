using System.Globalization;
using Acadora.SharedKernel.IranLocale;

namespace Acadora.SharedKernel;

// نقطه واحد تبدیل تقویم میلادی/شمسی برای بک‌اند (طبق docs/08-IRAN-CONTEXT.md).
// هر منطق دیگری که PersianCalendar را مستقیم صدا بزند تکراری و ممنوع است.
public sealed record JalaliDate(int Year, int Month, int Day)
{
    private static readonly PersianCalendar Pc = new();
    private static readonly string[] MonthNames =
    {
        "", "فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
        "مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
    };

    public static JalaliDate FromDateTimeUtc(DateTime utcDateTime)
    {
        // Iran Standard Time (UTC + 3:30)
        var iranTime = utcDateTime.ToUniversalTime().AddMinutes(210);
        return new JalaliDate(
            Pc.GetYear(iranTime),
            Pc.GetMonth(iranTime),
            Pc.GetDayOfMonth(iranTime)
        );
    }

    public static bool IsLeapYear(int year) => Pc.IsLeapYear(year);

    public static int GetDaysInMonth(int year, int month)
    {
        if (month < 1 || month > 12)
            throw new ArgumentOutOfRangeException(nameof(month), "ماه شمسی باید بین ۱ تا ۱۲ باشد");

        if (month <= 6) return 31;
        if (month <= 11) return 30;
        return IsLeapYear(year) ? 30 : 29;
    }

    public static (DateTime StartUtc, DateTime EndUtc) GetMonthDateRangeUtc(int year, int month)
    {
        var daysInMonth = GetDaysInMonth(year, month);
        var startUtc = new JalaliDate(year, month, 1).ToDateTimeUtc();
        var endUtc = new JalaliDate(year, month, daysInMonth).ToDateTimeUtc(23, 59, 59).AddMilliseconds(999);
        return (startUtc, endUtc);
    }

    /// <summary>پارس رشته تاریخ شمسی (جهت "میلادی به شمسی و برعکس") — جداکننده / یا -، اعداد فارسی/عربی هم پذیرفته می‌شود.</summary>
    public static bool TryParse(string? text, out JalaliDate? result)
    {
        result = null;
        if (string.IsNullOrWhiteSpace(text))
            return false;

        var normalized = PersianTextNormalizer.ToEnglishDigits(text).Trim();
        var parts = normalized.Split(['/', '-'], StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length != 3)
            return false;

        if (!int.TryParse(parts[0], out var year) || !int.TryParse(parts[1], out var month) || !int.TryParse(parts[2], out var day))
            return false;

        if (year < 1 || month < 1 || month > 12)
            return false;

        int daysInMonth;
        try { daysInMonth = GetDaysInMonth(year, month); }
        catch (ArgumentOutOfRangeException) { return false; }

        if (day < 1 || day > daysInMonth)
            return false;

        result = new JalaliDate(year, month, day);
        return true;
    }

    public static JalaliDate Parse(string text)
    {
        if (!TryParse(text, out var result))
            throw new FormatException($"تاریخ شمسی نامعتبر است: {text}");
        return result!;
    }

    public DateTime ToDateTimeUtc(int hour = 0, int minute = 0, int second = 0)
    {
        var iranDateTime = Pc.ToDateTime(Year, Month, Day, hour, minute, second, 0);
        return DateTime.SpecifyKind(iranDateTime.AddMinutes(-210), DateTimeKind.Utc);
    }

    public override string ToString() => $"{Year:0000}/{Month:00}/{Day:00}";

    public string ToPersianFormattedString()
    {
        var monthName = Month is >= 1 and <= 12 ? MonthNames[Month] : "";
        return $"{Day} {monthName} {Year}";
    }

    /// <summary>همان فرمت YYYY/MM/DD ولی با اعداد فارسی — برای نمایش مستقیم به کاربر طبق قاعده locale.</summary>
    public string ToPersianDigitsString(string separator = "/") =>
        PersianTextNormalizer.ToPersianDigits(ToString().Replace("/", separator));
}
