using System.Text.RegularExpressions;

namespace Acadora.Infrastructure.Services;

public static class SecurityHardeningEngine
{
    // Regex patterns for Iranian financial and identity artifacts
    private static readonly Regex CardNumberRegex = new(@"\b(?:\d{4}[ -]?){3}\d{4}\b", RegexOptions.Compiled);
    private static readonly Regex NationalCodeRegex = new(@"(?i)(""(?:nationalCode|national_code|codeMelli|melliCode)""\s*:\s*"")(\d{10})("")", RegexOptions.Compiled);
    private static readonly Regex OtpTokenRegex = new(@"(?i)(""(?:otp|token|password|secret|apiKey|pass)""\s*:\s*"")([^""]+)("")", RegexOptions.Compiled);

    public static string MaskCardNumber(string cardNumber)
    {
        if (string.IsNullOrWhiteSpace(cardNumber)) return string.Empty;
        var clean = cardNumber.Replace(" ", "").Replace("-", "");
        if (clean.Length != 16) return cardNumber;

        // Mask middle digits: 6037-99**-****-1234
        return $"{clean[..4]}-{clean.Substring(4, 2)}**-****-{clean[12..]}";
    }

    public static string MaskNationalCode(string nationalCode)
    {
        if (string.IsNullOrWhiteSpace(nationalCode)) return string.Empty;
        var clean = nationalCode.Trim();
        if (clean.Length != 10) return nationalCode;

        // Mask middle 4 digits: 001****456
        return $"{clean[..3]}****{clean[7..]}";
    }

    public static string SanitizeAuditLogPayload(string rawJson)
    {
        if (string.IsNullOrWhiteSpace(rawJson)) return string.Empty;

        var sanitized = rawJson;

        // 1. Mask 16-digit card numbers
        sanitized = CardNumberRegex.Replace(sanitized, m => MaskCardNumber(m.Value));

        // 2. Mask National Codes in JSON fields
        sanitized = NationalCodeRegex.Replace(sanitized, "$1***REDACTED***$3");

        // 3. Mask Passwords / OTPs / Tokens in JSON fields
        sanitized = OtpTokenRegex.Replace(sanitized, "$1***REDACTED***$3");

        return sanitized;
    }
}
