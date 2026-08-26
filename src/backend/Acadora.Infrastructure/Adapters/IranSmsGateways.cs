using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;

namespace Acadora.Infrastructure.Adapters;

public sealed record PatternSmsResult(
    bool IsSuccess,
    string? MessageId,
    string? ErrorMessage,
    int CostRials = 0);

public interface IIranSmsGateway
{
    Task<PatternSmsResult> SendPatternSmsAsync(
        string receptorPhone,
        string patternCode,
        Dictionary<string, string> tokens,
        CancellationToken cancellationToken = default);
}

public sealed class KavenegarSmsGateway : IIranSmsGateway
{
    private readonly string _apiKey;

    public KavenegarSmsGateway(string? apiKey = null)
    {
        _apiKey = apiKey ?? "kavenegar-mock-api-key";
    }

    public Task<PatternSmsResult> SendPatternSmsAsync(
        string receptorPhone,
        string patternCode,
        Dictionary<string, string> tokens,
        CancellationToken cancellationToken = default)
    {
        var cleanPhone = PersianTextNormalizer.ToEnglishDigits(receptorPhone.Trim());
        if (string.IsNullOrWhiteSpace(cleanPhone) || !cleanPhone.StartsWith("09"))
        {
            return Task.FromResult(new PatternSmsResult(false, null, "شماره گیرنده نامعتبر است"));
        }

        if (string.IsNullOrWhiteSpace(patternCode))
        {
            return Task.FromResult(new PatternSmsResult(false, null, "کد پترن الزامی است"));
        }

        // In production, this would make an HTTP POST to:
        // https://api.kavenegar.com/v1/{apiKey}/verify/lookup.json?receptor={phone}&token={token1}&template={patternCode}
        var messageId = $"KVN-{DateTime.UtcNow.Ticks}";
        return Task.FromResult(new PatternSmsResult(true, messageId, null, CostRials: 1200));
    }
}

public sealed class MockIranSmsGateway : IIranSmsGateway
{
    private readonly List<(string Receptor, string PatternCode, Dictionary<string, string> Tokens)> _sentMessages = new();
    public IReadOnlyCollection<(string Receptor, string PatternCode, Dictionary<string, string> Tokens)> SentMessages => _sentMessages.AsReadOnly();

    public Task<PatternSmsResult> SendPatternSmsAsync(
        string receptorPhone,
        string patternCode,
        Dictionary<string, string> tokens,
        CancellationToken cancellationToken = default)
    {
        var cleanPhone = PersianTextNormalizer.ToEnglishDigits(receptorPhone.Trim());
        _sentMessages.Add((cleanPhone, patternCode, tokens));

        var messageId = $"MOCK-SMS-{Guid.NewGuid():N}"[..16].ToUpperInvariant();
        return Task.FromResult(new PatternSmsResult(true, messageId, null, CostRials: 1200));
    }
}
