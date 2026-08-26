using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record CertificateVerificationResult(
    bool IsValid,
    string CertificateCode,
    string StudentFullNameFa,
    string StudentFullNameEn,
    string CourseTitleFa,
    string CourseTitleEn,
    string LevelTitle,
    string GradeOrHonor,
    string TeacherFullName,
    DateTime IssuedAtUtc,
    string JalaliIssueDate,
    string PublicVerificationUrl,
    string? ErrorMessage = null);

public static class CertificateVerificationGateway
{
    public static string GenerateCertificateCode(Guid tenantId, Guid studentId, Guid courseId, int jalaliYear)
    {
        var rawData = $"{tenantId}:{studentId}:{courseId}:{jalaliYear}";
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(rawData));
        var shortHash = Convert.ToHexString(hashBytes)[..8].ToUpperInvariant();

        return $"ACD-CERT-{jalaliYear}-{shortHash}";
    }

    public static CertificateVerificationResult VerifyCertificate(
        string certificateCode,
        string expectedCode,
        string studentFa,
        string studentEn,
        string courseFa,
        string courseEn,
        string level,
        string honor,
        string teacher,
        DateTime issueDateUtc)
    {
        if (string.IsNullOrWhiteSpace(certificateCode))
        {
            return new CertificateVerificationResult(
                IsValid: false,
                CertificateCode: string.Empty,
                StudentFullNameFa: string.Empty,
                StudentFullNameEn: string.Empty,
                CourseTitleFa: string.Empty,
                CourseTitleEn: string.Empty,
                LevelTitle: string.Empty,
                GradeOrHonor: string.Empty,
                TeacherFullName: string.Empty,
                IssuedAtUtc: DateTime.MinValue,
                JalaliIssueDate: string.Empty,
                PublicVerificationUrl: string.Empty,
                ErrorMessage: "کد گواهی‌نامه وارد نشده است"
            );
        }

        var normalizedInput = certificateCode.Trim().ToUpperInvariant();
        var normalizedExpected = expectedCode.Trim().ToUpperInvariant();

        if (normalizedInput != normalizedExpected)
        {
            return new CertificateVerificationResult(
                IsValid: false,
                CertificateCode: certificateCode,
                StudentFullNameFa: string.Empty,
                StudentFullNameEn: string.Empty,
                CourseTitleFa: string.Empty,
                CourseTitleEn: string.Empty,
                LevelTitle: string.Empty,
                GradeOrHonor: string.Empty,
                TeacherFullName: string.Empty,
                IssuedAtUtc: DateTime.MinValue,
                JalaliIssueDate: string.Empty,
                PublicVerificationUrl: string.Empty,
                ErrorMessage: "گواهی‌نامه‌ای با این مشخصات در سامانه آکادمی یافت نشد"
            );
        }

        var jDate = JalaliDate.FromDateTimeUtc(issueDateUtc).ToString();
        var verifyUrl = $"https://acadora.ir/verify/{normalizedExpected}";

        return new CertificateVerificationResult(
            IsValid: true,
            CertificateCode: normalizedExpected,
            StudentFullNameFa: studentFa,
            StudentFullNameEn: studentEn,
            CourseTitleFa: courseFa,
            CourseTitleEn: courseEn,
            LevelTitle: level,
            GradeOrHonor: honor,
            TeacherFullName: teacher,
            IssuedAtUtc: issueDateUtc,
            JalaliIssueDate: jDate,
            PublicVerificationUrl: verifyUrl,
            ErrorMessage: null
        );
    }
}
