using System.Globalization;

namespace Acadora.SharedKernel.IranLocale;

public static class JalaliCalendarHelper
{
    private static readonly PersianCalendar Pc = new();

    public static bool IsLeapYear(int jalaliYear)
    {
        return Pc.IsLeapYear(jalaliYear);
    }

    public static int GetDaysInMonth(int jalaliYear, int jalaliMonth)
    {
        if (jalaliMonth < 1 || jalaliMonth > 12)
            throw new ArgumentOutOfRangeException(nameof(jalaliMonth), "ماه جلالی باید بین ۱ تا ۱۲ باشد");

        if (jalaliMonth <= 6)
            return 31;
        if (jalaliMonth <= 11)
            return 30;

        return IsLeapYear(jalaliYear) ? 30 : 29;
    }

    public static (DateTime StartUtc, DateTime EndUtc) GetMonthDateRangeUtc(int jalaliYear, int jalaliMonth)
    {
        var daysInMonth = GetDaysInMonth(jalaliYear, jalaliMonth);

        // Iran local time is UTC+3:30 (offset = 3 hours, 30 minutes)
        // Jalali start of month: YYYY/MM/01 00:00:00 local time
        var startLocal = Pc.ToDateTime(jalaliYear, jalaliMonth, 1, 0, 0, 0, 0);
        var startUtc = DateTime.SpecifyKind(startLocal.AddHours(-3.5), DateTimeKind.Utc);

        // Jalali end of month: YYYY/MM/{daysInMonth} 23:59:59.999 local time
        var endLocal = Pc.ToDateTime(jalaliYear, jalaliMonth, daysInMonth, 23, 59, 59, 999);
        var endUtc = DateTime.SpecifyKind(endLocal.AddHours(-3.5), DateTimeKind.Utc);

        return (startUtc, endUtc);
    }

    public static (int Year, int Month, int Day) ToJalali(DateTime utcDateTime)
    {
        // Convert UTC to Iran Local Time (+3:30)
        var iranLocal = utcDateTime.AddHours(3.5);
        return (Pc.GetYear(iranLocal), Pc.GetMonth(iranLocal), Pc.GetDayOfMonth(iranLocal));
    }

    public static string FormatToJalali(DateTime utcDateTime, string separator = "/")
    {
        var (y, m, d) = ToJalali(utcDateTime);
        return $"{y:D4}{separator}{m:D2}{separator}{d:D2}";
    }
}
