using System.Security.Cryptography;
using System.Text;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record SyndicatedArtExhibitionEntry(
    Guid ArtworkId,
    Guid TenantId,
    Guid StudentId,
    string StudentDisplayName,
    string ArtTitle,
    string ArtMedium,
    string ExhibitionCategory,
    string VerificationHash,
    string CertificateUrl,
    DateTime SyndicatedAtUtc);

public static class NationalArtTalentDiscoveryGateway
{
    public static Result<SyndicatedArtExhibitionEntry> CurateForNationalExhibition(
        Guid tenantId,
        Guid studentId,
        string studentFullName,
        MediaConsentScope mediaConsent,
        Guid artworkId,
        string artTitle,
        string artMedium,
        string exhibitionCategory,
        IClock clock)
    {
        // Strict Privacy Check (Children safety & media consent)
        if (mediaConsent is MediaConsentScope.None or MediaConsentScope.InternalOnly)
        {
            return Error.Validation(
                "talent.consent_denied",
                "به دلیل عدم ثبت رضایت‌نامه انتشار عمومی والد، امکان انتشار این اثر در نمایشگاه سراسری وجود ندارد.");
        }

        if (string.IsNullOrWhiteSpace(artTitle))
        {
            return Error.Validation("talent.title_empty", "عنوان اثر هنری الزامی است");
        }

        var payload = $"{tenantId}:{studentId}:{artworkId}:{artTitle}:{clock.UtcNow:O}";
        var hash = ComputeSha256(payload);
        var certUrl = $"https://acadora.ir/festival/verify/{hash[..12]}";

        var sanitizedDisplayName = mediaConsent == MediaConsentScope.SocialMedia
            ? $"{studentFullName.Split(' ').FirstOrDefault()} (هنرجوی خلاق)"
            : studentFullName;

        return new SyndicatedArtExhibitionEntry(
            ArtworkId: artworkId,
            TenantId: tenantId,
            StudentId: studentId,
            StudentDisplayName: sanitizedDisplayName,
            ArtTitle: artTitle.Trim(),
            ArtMedium: artMedium.Trim(),
            ExhibitionCategory: exhibitionCategory.Trim(),
            VerificationHash: hash,
            CertificateUrl: certUrl,
            SyndicatedAtUtc: clock.UtcNow);
    }

    private static string ComputeSha256(string content)
    {
        using var sha256 = SHA256.Create();
        var bytes = Encoding.UTF8.GetBytes(content);
        var hash = sha256.ComputeHash(bytes);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }
}
