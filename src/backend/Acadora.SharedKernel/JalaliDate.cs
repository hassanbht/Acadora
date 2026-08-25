using System.Globalization;

namespace Acadora.SharedKernel;

public sealed record JalaliDate(int Year, int Month, int Day)
{
    private static readonly PersianCalendar Pc = new();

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

    public DateTime ToDateTimeUtc(int hour = 0, int minute = 0, int second = 0)
    {
        var iranDateTime = Pc.ToDateTime(Year, Month, Day, hour, minute, second, 0);
        return iranDateTime.AddMinutes(-210);
    }

    public override string ToString() => $"{Year:0000}/{Month:00}/{Day:00}";

    public string ToPersianFormattedString()
    {
        var monthNames = new[]
        {
            "", "فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
            "مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
        };
        var monthName = Month is >= 1 and <= 12 ? monthNames[Month] : "";
        return $"{Day} {monthName} {Year}";
    }
}
