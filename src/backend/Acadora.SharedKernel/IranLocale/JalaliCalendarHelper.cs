namespace Acadora.SharedKernel.IranLocale;

// اصلاح بحرانی: این کلاس یک پیاده‌سازی موازی و تکراری PersianCalendar داشت، دقیقاً همان چیزی که
// docs/08-IRAN-CONTEXT.md صریحاً منع کرده ("یک نقطه تبدیل" = SharedKernel/JalaliDate.cs).
// الان فقط wrapper نازک روی JalaliDate است تا امضای عمومی برای فراخوان‌های موجود حفظ شود.
public static class JalaliCalendarHelper
{
    public static bool IsLeapYear(int jalaliYear) => JalaliDate.IsLeapYear(jalaliYear);

    public static int GetDaysInMonth(int jalaliYear, int jalaliMonth) => JalaliDate.GetDaysInMonth(jalaliYear, jalaliMonth);

    public static (DateTime StartUtc, DateTime EndUtc) GetMonthDateRangeUtc(int jalaliYear, int jalaliMonth) =>
        JalaliDate.GetMonthDateRangeUtc(jalaliYear, jalaliMonth);

    public static (int Year, int Month, int Day) ToJalali(DateTime utcDateTime)
    {
        var d = JalaliDate.FromDateTimeUtc(utcDateTime);
        return (d.Year, d.Month, d.Day);
    }

    public static string FormatToJalali(DateTime utcDateTime, string separator = "/")
    {
        var d = JalaliDate.FromDateTimeUtc(utcDateTime);
        return $"{d.Year:D4}{separator}{d.Month:D2}{separator}{d.Day:D2}";
    }
}
