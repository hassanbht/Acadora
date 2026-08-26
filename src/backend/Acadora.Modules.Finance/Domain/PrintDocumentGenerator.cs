using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record PaymentReceiptPrintModel(
    string AcademyName,
    string AcademyPhone,
    string InvoiceNumber,
    string StudentFullName,
    string CourseTitle,
    Money AmountPaid,
    string PaymentMethod,
    string TrackingCode,
    DateTime PaidAtUtc);

public sealed record MonthlyAttendancePrintRow(
    int RowNumber,
    string StudentName,
    string StudentNumber,
    int PresentDays,
    int AbsentDays,
    int LateMinutesTotal);

public sealed record MonthlyAttendancePrintModel(
    string AcademyName,
    string ClassTitle,
    string TeacherName,
    string JalaliMonthYear,
    List<MonthlyAttendancePrintRow> Students);

public static class PrintDocumentGenerator
{
    public static string GeneratePaymentReceiptHtml(PaymentReceiptPrintModel model)
    {
        var jalaliDate = JalaliDate.FromDateTimeUtc(model.PaidAtUtc);

        var sb = new StringBuilder();
        sb.AppendLine("<!DOCTYPE html>");
        sb.AppendLine("<html lang=\"fa\" dir=\"rtl\">");
        sb.AppendLine("<head>");
        sb.AppendLine("<meta charset=\"utf-8\">");
        sb.AppendLine("<title>رسید پرداخت رسمی</title>");
        sb.AppendLine("<style>");
        sb.AppendLine("body { font-family: 'Vazirmatn', Tahoma, sans-serif; direction: rtl; padding: 24px; color: #1e293b; }");
        sb.AppendLine(".receipt-card { border: 2px solid #0f766e; border-radius: 12px; padding: 24px; max-width: 600px; margin: 0 auto; background: #ffffff; }");
        sb.AppendLine(".header { text-align: center; border-bottom: 2px dashed #cbd5e1; padding-bottom: 16px; margin-bottom: 16px; }");
        sb.AppendLine(".row { display: flex; justify-content: space-between; margin-bottom: 10px; font-size: 14px; }");
        sb.AppendLine(".label { color: #64748b; font-weight: bold; }");
        sb.AppendLine(".amount { font-size: 18px; font-weight: 900; color: #0f766e; }");
        sb.AppendLine(".footer { text-align: center; margin-top: 24px; font-size: 12px; color: #94a3b8; }");
        sb.AppendLine("</style>");
        sb.AppendLine("</head>");
        sb.AppendLine("<body>");
        sb.AppendLine("<div class=\"receipt-card\">");
        sb.AppendLine($"<div class=\"header\"><h2>{model.AcademyName}</h2><p>رسید دریافت الکترونیکی شهریه</p></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">شماره فاکتور:</span><span>{model.InvoiceNumber}</span></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">نام هنرجو:</span><span>{model.StudentFullName}</span></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">عنوان دوره:</span><span>{model.CourseTitle}</span></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">تاریخ پرداخت:</span><span>{jalaliDate}</span></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">کد رهگیری:</span><span>{model.TrackingCode}</span></div>");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">روش پرداخت:</span><span>{model.PaymentMethod}</span></div>");
        sb.AppendLine("<hr style=\"border: none; border-top: 1px solid #e2e8f0; margin: 16px 0;\">");
        sb.AppendLine($"<div class=\"row\"><span class=\"label\">مبلغ نهایی پرداخت‌شده:</span><span class=\"amount\">{model.AmountPaid.ToTomans().ToString("N0", System.Globalization.CultureInfo.InvariantCulture)} تومان</span></div>");
        sb.AppendLine($"<div class=\"footer\"><p>تلفن آموزشگاه: {model.AcademyPhone} | این سند دارای اعتبار رسمی اداری است.</p></div>");
        sb.AppendLine("</div>");
        sb.AppendLine("</body>");
        sb.AppendLine("</html>");

        return sb.ToString();
    }

    public static string GenerateMonthlyAttendanceSheetHtml(MonthlyAttendancePrintModel model)
    {
        var sb = new StringBuilder();
        sb.AppendLine("<!DOCTYPE html>");
        sb.AppendLine("<html lang=\"fa\" dir=\"rtl\">");
        sb.AppendLine("<head>");
        sb.AppendLine("<meta charset=\"utf-8\">");
        sb.AppendLine("<title>لیست حضور و غیاب ماهانه</title>");
        sb.AppendLine("<style>");
        sb.AppendLine("body { font-family: 'Vazirmatn', Tahoma, sans-serif; direction: rtl; padding: 20px; font-size: 13px; }");
        sb.AppendLine("table { width: 100%; border-collapse: collapse; margin-top: 16px; }");
        sb.AppendLine("th, td { border: 1px solid #94a3b8; padding: 8px; text-align: center; }");
        sb.AppendLine("th { background-color: #f1f5f9; }");
        sb.AppendLine(".header-box { display: flex; justify-content: space-between; border-bottom: 2px solid #0f766e; padding-bottom: 12px; }");
        sb.AppendLine(".sign-box { display: flex; justify-content: space-around; margin-top: 40px; }");
        sb.AppendLine("</style>");
        sb.AppendLine("</head>");
        sb.AppendLine("<body>");
        sb.AppendLine("<div class=\"header-box\">");
        sb.AppendLine($"<div><h3>{model.AcademyName}</h3><p>کلاس: {model.ClassTitle}</p></div>");
        sb.AppendLine($"<div><p>مدرس: {model.TeacherName}</p><p>دوره/ماه: {model.JalaliMonthYear}</p></div>");
        sb.AppendLine("</div>");

        sb.AppendLine("<table>");
        sb.AppendLine("<thead><tr><th>ردیف</th><th>نام هنرجو</th><th>شماره پرونده</th><th>حاضر</th><th>غایب</th><th>مجموع تأخیر (دقیقه)</th><th>امضای مربی</th></tr></thead>");
        sb.AppendLine("<tbody>");
        foreach (var s in model.Students)
        {
            sb.AppendLine($"<tr><td>{s.RowNumber}</td><td>{s.StudentName}</td><td>{s.StudentNumber}</td><td>{s.PresentDays}</td><td>{s.AbsentDays}</td><td>{s.LateMinutesTotal}</td><td></td></tr>");
        }
        sb.AppendLine("</tbody></table>");

        sb.AppendLine("<div class=\"sign-box\">");
        sb.AppendLine("<div>امضا و تأیید مدرس</div>");
        sb.AppendLine("<div>مهر و تأیید مدیریت آموزشگاه</div>");
        sb.AppendLine("</div>");

        sb.AppendLine("</body></html>");

        return sb.ToString();
    }
}
