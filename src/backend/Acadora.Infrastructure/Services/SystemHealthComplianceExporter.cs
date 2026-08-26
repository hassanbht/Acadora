using System.Text;

namespace Acadora.Infrastructure.Services;

public static class SystemHealthComplianceExporter
{
    public static string ExportMarkdownCertificate(ProductionReadinessScorecard scorecard)
    {
        var sb = new StringBuilder();
        sb.AppendLine("# گواهی رسمی انطباق معماری و آمادگی پروداکشن — سامانه جامع آکادورا (Academy OS)");
        sb.AppendLine();
        sb.AppendLine($"> **تاریخ ارزیابی:** {scorecard.EvaluatedAtUtc:yyyy-MM-dd HH:mm:ss} UTC");
        sb.AppendLine($"> **درصد انطباق کلی:** {scorecard.CompliancePercentage}%");
        sb.AppendLine($"> **وضعیت تأیید پروداکشن:** {(scorecard.IsCertifiedForProduction ? "✅ تأیید شده (Certified)" : "❌ رد شده (Failed)")}");
        sb.AppendLine();
        sb.AppendLine("---");
        sb.AppendLine();
        sb.AppendLine("## نتایج بررسی قوانین ده‌گانه شکست‌ناپذیر");
        sb.AppendLine();
        sb.AppendLine("| شماره | عنوان قانون | وضعیت | سطح اهمیت | شواهد انطباق |");
        sb.AppendLine("|:---:|---|:---:|:---:|---|");

        foreach (var item in scorecard.InvariantResults)
        {
            var statusIcon = item.IsCompliant ? "✅ پاس شده" : "❌ نامنطبق";
            sb.AppendLine($"| {item.RuleNumber} | {item.RuleTitle} | {statusIcon} | `{item.Severity}` | {item.Evidence} |");
        }

        sb.AppendLine();
        sb.AppendLine("---");
        sb.AppendLine("این گواهی بر اساس تست‌های خودکار یکپارچگی، تحلیل استاتیک کد و ممیزی دیتابیس صادر شده است.");

        return sb.ToString();
    }
}
