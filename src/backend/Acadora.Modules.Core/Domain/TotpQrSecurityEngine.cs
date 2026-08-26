using System.Security.Cryptography;
using System.Text;

namespace Acadora.Modules.Core.Domain;

public sealed record DynamicQrTokenResult(
    string Token,
    int SecondsRemaining,
    long StepIndex,
    DateTime ExpiresAtUtc);

public sealed class TotpQrSecurityEngine
{
    public const int DefaultTimeStepSeconds = 30;

    public DynamicQrTokenResult GenerateDynamicToken(
        Guid studentId,
        string secretKey,
        DateTime? utcNow = null,
        int stepSeconds = DefaultTimeStepSeconds)
    {
        var now = utcNow ?? DateTime.UtcNow;
        var unixTime = (long)(now - DateTime.UnixEpoch).TotalSeconds;
        var stepIndex = unixTime / stepSeconds;
        var secondsRemaining = (int)(stepSeconds - (unixTime % stepSeconds));
        var expiresAt = now.AddSeconds(secondsRemaining);

        var token = ComputeTokenForStep(studentId, secretKey, stepIndex);

        return new DynamicQrTokenResult(token, secondsRemaining, stepIndex, expiresAt);
    }

    public bool ValidateDynamicToken(
        Guid studentId,
        string token,
        string secretKey,
        DateTime? utcNow = null,
        int stepSeconds = DefaultTimeStepSeconds,
        int toleranceSteps = 1)
    {
        if (string.IsNullOrWhiteSpace(token))
            return false;

        var now = utcNow ?? DateTime.UtcNow;
        var unixTime = (long)(now - DateTime.UnixEpoch).TotalSeconds;
        var currentStep = unixTime / stepSeconds;

        for (long step = currentStep - toleranceSteps; step <= currentStep + toleranceSteps; step++)
        {
            var expected = ComputeTokenForStep(studentId, secretKey, step);
            if (string.Equals(expected, token.Trim(), StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }

        return false;
    }

    private static string ComputeTokenForStep(Guid studentId, string secretKey, long stepIndex)
    {
        var rawData = $"{studentId:N}:{stepIndex}";
        var keyBytes = Encoding.UTF8.GetBytes(secretKey);
        var dataBytes = Encoding.UTF8.GetBytes(rawData);

        using var hmac = new HMACSHA256(keyBytes);
        var hash = hmac.ComputeHash(dataBytes);

        // Take last 4 bytes to generate an 8-digit numeric token
        var offset = hash[^1] & 0x0F;
        var binaryCode = ((hash[offset] & 0x7F) << 24)
                       | ((hash[offset + 1] & 0xFF) << 16)
                       | ((hash[offset + 2] & 0xFF) << 8)
                       | (hash[offset + 3] & 0xFF);

        var otp = binaryCode % 100000000;
        return otp.ToString("D8");
    }
}
