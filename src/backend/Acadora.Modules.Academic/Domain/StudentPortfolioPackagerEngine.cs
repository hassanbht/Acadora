using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record ArtworkPortfolioItem(
    Guid ArtworkId,
    string Title,
    string MediumOrCategory,
    DateTime CreatedAtUtc,
    string? TeacherCritique,
    int? StarRating,
    string ImageUrl);

public sealed record StudentPortfolioPackage(
    string PackageId,
    Guid StudentPersonId,
    string StudentFullNameFa,
    string StudentFullNameEn,
    string AcademyName,
    int TotalArtworksCount,
    string VerificationQrUrl,
    string IntegrityHashSha256,
    string HtmlPresentation,
    IReadOnlyList<ArtworkPortfolioItem> Artworks,
    IReadOnlyList<MeritBadge> EarnedBadges);

public static class StudentPortfolioPackagerEngine
{
    public static StudentPortfolioPackage BuildPortfolioPackage(
        Guid studentPersonId,
        string studentFullNameFa,
        string studentFullNameEn,
        string academyName,
        IEnumerable<ArtworkPortfolioItem> artworks,
        IEnumerable<MeritBadge> badges,
        string certificateVerificationCode)
    {
        var artworkList = artworks.OrderByDescending(a => a.CreatedAtUtc).ToList();
        var badgeList = badges.ToList();

        var qrUrl = $"https://acadora.ir/verify/{certificateVerificationCode}";

        var htmlBuilder = new StringBuilder();
        htmlBuilder.AppendLine("<!DOCTYPE html><html lang=\"fa\" dir=\"rtl\"><head><meta charset=\"UTF-8\"><title>پورتفولیوی هنری آکادورا</title>");
        htmlBuilder.AppendLine("<style>body{font-family:Tahoma,sans-serif;margin:20px;background:#f8f9fa;color:#333;}.card{background:#fff;border-radius:12px;padding:20px;margin-bottom:15px;box-shadow:0 2px 8px rgba(0,0,0,0.08);}.badge{display:inline-block;padding:6px 12px;background:#e3f2fd;color:#1565c0;border-radius:20px;margin:4px;font-size:12px;}</style></head><body>");

        htmlBuilder.AppendLine($"<div class=\"card\"><h1>آلبوم آثار هنری: {studentFullNameFa} ({studentFullNameEn})</h1>");
        htmlBuilder.AppendLine($"<p>آکادمی: <strong>{academyName}</strong> | تاریخ صدور: {JalaliDate.FromDateTimeUtc(DateTime.UtcNow)}</p>");
        htmlBuilder.AppendLine($"<p>لینک استعلام اصالت: <a href=\"{qrUrl}\">{certificateVerificationCode}</a></p></div>");

        // Badges Section
        if (badgeList.Count > 0)
        {
            htmlBuilder.AppendLine("<div class=\"card\"><h3>نشان‌های شایستگی و افتخار</h3>");
            foreach (var b in badgeList)
            {
                htmlBuilder.AppendLine($"<span class=\"badge\">🏆 {b.TitleFa} (+{b.XpValue} XP)</span>");
            }
            htmlBuilder.AppendLine("</div>");
        }

        // Artworks Section
        htmlBuilder.AppendLine("<div class=\"card\"><h3>آثار و پروژه‌های هنری</h3>");
        foreach (var art in artworkList)
        {
            htmlBuilder.AppendLine("<div style=\"border-bottom:1px solid #eee;padding:10px 0;\">");
            htmlBuilder.AppendLine($"<h4>{art.Title} ({art.MediumOrCategory})</h4>");
            if (!string.IsNullOrWhiteSpace(art.TeacherCritique))
            {
                htmlBuilder.AppendLine($"<p><em>بازخورد استاد: {art.TeacherCritique}</em> (امتیاز: {art.StarRating ?? 5}/5)</p>");
            }
            htmlBuilder.AppendLine("</div>");
        }
        htmlBuilder.AppendLine("</div></body></html>");

        var html = htmlBuilder.ToString();
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(html));
        var integrityHash = Convert.ToHexString(hashBytes).ToLowerInvariant();

        var packageId = $"PORT-{DateTime.UtcNow:yyyyMMdd}-{studentPersonId.ToString("N")[..6]}";

        return new StudentPortfolioPackage(
            PackageId: packageId,
            StudentPersonId: studentPersonId,
            StudentFullNameFa: studentFullNameFa,
            StudentFullNameEn: studentFullNameEn,
            AcademyName: academyName,
            TotalArtworksCount: artworkList.Count,
            VerificationQrUrl: qrUrl,
            IntegrityHashSha256: integrityHash,
            HtmlPresentation: html,
            Artworks: artworkList.AsReadOnly(),
            EarnedBadges: badgeList.AsReadOnly()
        );
    }
}
