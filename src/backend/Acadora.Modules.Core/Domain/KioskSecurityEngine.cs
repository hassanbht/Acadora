using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed record AuthorizedGuardianInfo(
    Guid GuardianPersonId,
    string FullName,
    string Relationship,
    string NationalCode,
    PhoneNumber MobilePhone,
    bool IsAuthorizedForPickup,
    string? Notes = null);

public sealed record KioskScanVerificationResult(
    bool IsValid,
    Guid StudentPersonId,
    string StudentName,
    DateTime ScannedAtUtc,
    string Message,
    List<AuthorizedGuardianInfo>? AuthorizedGuardians = null);

public sealed class KioskSecurityEngine
{
    private readonly HashSet<string> _consumedQrTokens = new();

    public string GenerateDynamicQrToken(Guid tenantId, Guid studentPersonId, string secretKey)
    {
        long timestampStep = DateTimeOffset.UtcNow.ToUnixTimeSeconds() / 30; // 30-second window
        string rawData = $"{tenantId}:{studentPersonId}:{timestampStep}:{secretKey}";
        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(secretKey));
        byte[] hash = hmac.ComputeHash(Encoding.UTF8.GetBytes(rawData));
        return Convert.ToHexString(hash).Substring(0, 16).ToUpperInvariant();
    }

    public KioskScanVerificationResult VerifyQrScan(
        Guid tenantId,
        Guid studentPersonId,
        string token,
        string secretKey,
        string studentName,
        List<AuthorizedGuardianInfo>? guardians = null)
    {
        if (_consumedQrTokens.Contains(token))
        {
            return new KioskScanVerificationResult(
                IsValid: false,
                StudentPersonId: studentPersonId,
                StudentName: studentName,
                ScannedAtUtc: DateTime.UtcNow,
                Message: "کد QR قبلاً اسکن شده و منقضی است (محافظ ضد جعل و اسکرین‌شات)."
            );
        }

        // Verify within current or immediate previous 30s window (clock skew tolerance)
        long currentStep = DateTimeOffset.UtcNow.ToUnixTimeSeconds() / 30;
        bool matched = false;

        for (long step = currentStep - 1; step <= currentStep + 1; step++)
        {
            string rawData = $"{tenantId}:{studentPersonId}:{step}:{secretKey}";
            using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(secretKey));
            byte[] hash = hmac.ComputeHash(Encoding.UTF8.GetBytes(rawData));
            string expectedToken = Convert.ToHexString(hash).Substring(0, 16).ToUpperInvariant();

            if (CryptographicOperations.FixedTimeEquals(
                Encoding.UTF8.GetBytes(token),
                Encoding.UTF8.GetBytes(expectedToken)))
            {
                matched = true;
                break;
            }
        }

        if (!matched)
        {
            return new KioskScanVerificationResult(
                IsValid: false,
                StudentPersonId: studentPersonId,
                StudentName: studentName,
                ScannedAtUtc: DateTime.UtcNow,
                Message: "کد QR نامعتبر یا منقضی شده است."
            );
        }

        _consumedQrTokens.Add(token);

        var activeGuardians = (guardians ?? new List<AuthorizedGuardianInfo>())
            .Where(g => g.IsAuthorizedForPickup)
            .ToList();

        return new KioskScanVerificationResult(
            IsValid: true,
            StudentPersonId: studentPersonId,
            StudentName: studentName,
            ScannedAtUtc: DateTime.UtcNow,
            Message: "احراز هویت هنرجو و تایید کیوسک با موفقیت انجام شد.",
            AuthorizedGuardians: activeGuardians
        );
    }
}
