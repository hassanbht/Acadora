using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum JalaliSeason
{
    Spring = 1, // بهار (فروردین، اردیبهشت، خرداد)
    Summer = 2, // تابستان (تیر، مرداد، شهریور)
    Autumn = 3, // پاییز (مهر، آبان، آذر)
    Winter = 4  // زمستان (دی، بهمن، اسفند)
}

public sealed record SeasonalFinancialItem(
    Guid InvoiceId,
    string InvoiceNumber,
    string BuyerFullName,
    string? BuyerNationalCode,
    Money GrossAmount,
    Money DiscountAmount,
    Money VatAmount,
    Money NetAmount,
    DateTime CreatedAtUtc,
    JalaliDate JalaliDate);

public sealed record JalaliSeasonalTaxReport(
    int JalaliYear,
    JalaliSeason Season,
    string SeasonNameFa,
    int TotalInvoicesCount,
    Money TotalGrossSales,
    Money TotalDiscounts,
    Money TotalVatCollected,
    Money TotalNetSales,
    IReadOnlyList<SeasonalFinancialItem> Items);

public static class JalaliFinancialReportEngine
{
    public static JalaliSeason GetSeason(int jalaliMonth) => jalaliMonth switch
    {
        1 or 2 or 3 => JalaliSeason.Spring,
        4 or 5 or 6 => JalaliSeason.Summer,
        7 or 8 or 9 => JalaliSeason.Autumn,
        10 or 11 or 12 => JalaliSeason.Winter,
        _ => throw new ArgumentOutOfRangeException(nameof(jalaliMonth), "ماه جلالی باید بین ۱ تا ۱۲ باشد")
    };

    public static string GetSeasonNameFa(JalaliSeason season) => season switch
    {
        JalaliSeason.Spring => "بهار",
        JalaliSeason.Summer => "تابستان",
        JalaliSeason.Autumn => "پاییز",
        JalaliSeason.Winter => "زمستان",
        _ => "نامشخص"
    };

    public static JalaliSeasonalTaxReport GenerateQuarterlyReport(
        int targetJalaliYear,
        JalaliSeason targetSeason,
        IEnumerable<Invoice> invoices,
        decimal vatRate = 0.10m) // نرخ رسمی مالیات بر ارزش افزوده (۱۰٪)
    {
        var filteredItems = new List<SeasonalFinancialItem>();

        foreach (var inv in invoices)
        {
            var jDate = JalaliDate.FromDateTimeUtc(inv.CreatedAtUtc);
            var season = GetSeason(jDate.Month);

            if (jDate.Year == targetJalaliYear && season == targetSeason)
            {
                var net = inv.TotalAmount;
                var discount = inv.DiscountAmount;
                var gross = net + discount;

                // محاسبه مالیات بر ارزش افزوده
                var vatRials = (long)(net.Rials * vatRate);
                var vat = Money.FromRials(vatRials);

                filteredItems.Add(new SeasonalFinancialItem(
                    inv.Id,
                    inv.InvoiceNumber,
                    "هنرجوی آکادورا",
                    null,
                    gross,
                    discount,
                    vat,
                    net + vat,
                    inv.CreatedAtUtc,
                    jDate
                ));
            }
        }

        var totalGross = Money.FromRials(filteredItems.Sum(i => i.GrossAmount.Rials));
        var totalDiscounts = Money.FromRials(filteredItems.Sum(i => i.DiscountAmount.Rials));
        var totalVat = Money.FromRials(filteredItems.Sum(i => i.VatAmount.Rials));
        var totalNet = Money.FromRials(filteredItems.Sum(i => i.NetAmount.Rials));

        return new JalaliSeasonalTaxReport(
            targetJalaliYear,
            targetSeason,
            GetSeasonNameFa(targetSeason),
            filteredItems.Count,
            totalGross,
            totalDiscounts,
            totalVat,
            totalNet,
            filteredItems.AsReadOnly()
        );
    }
}
