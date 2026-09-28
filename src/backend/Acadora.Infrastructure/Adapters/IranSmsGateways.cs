using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Microsoft.Extensions.Logging;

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

public sealed class KavenegarOptions
{
    public const string Section = "Sms:Kavenegar";
    public string ApiKey { get; set; } = string.Empty;
    public string BaseUrl { get; set; } = "https://api.kavenegar.com";
}

/// <summary>
/// Phase 7: real Kavenegar "verify/lookup" (pattern) adapter. The previous class of this name never called the provider
/// and always answered success. Kavenegar puts the API key in the URL path, so this client's HttpClient logging is
/// switched off in Program.cs and nothing here ever logs the URL, the API key or token values (OTP — AGENTS.md rule 9).
/// </summary>
public sealed class KavenegarSmsGateway : IIranSmsGateway
{
    public const string HttpClientName = "KavenegarSmsGateway";
    private static readonly string[] TokenSlots = ["token", "token2", "token3", "token10", "token20"];

    private readonly HttpClient _http;
    private readonly KavenegarOptions _options;
    private readonly ILogger<KavenegarSmsGateway> _logger;

    public KavenegarSmsGateway(HttpClient http, KavenegarOptions options, ILogger<KavenegarSmsGateway> logger)
    {
        _http = http;
        _options = options;
        _logger = logger;
    }

    public async Task<PatternSmsResult> SendPatternSmsAsync(
        string receptorPhone,
        string patternCode,
        Dictionary<string, string> tokens,
        CancellationToken cancellationToken = default)
    {
        var cleanPhone = PersianTextNormalizer.ToEnglishDigits((receptorPhone ?? string.Empty).Trim());
        if (string.IsNullOrWhiteSpace(cleanPhone) || !cleanPhone.StartsWith("09"))
            return new PatternSmsResult(false, null, "شماره گیرنده نامعتبر است");
        if (string.IsNullOrWhiteSpace(patternCode))
            return new PatternSmsResult(false, null, "کد پترن الزامی است");
        if (string.IsNullOrWhiteSpace(_options.ApiKey))
            return new PatternSmsResult(false, null, "sms.provider_not_configured");

        var form = new List<KeyValuePair<string, string>>
        {
            new("receptor", cleanPhone),
            new("template", patternCode.Trim())
        };
        foreach (var (slot, value) in MapTokens(tokens))
            form.Add(new(slot, value));

        var url = $"{_options.BaseUrl.TrimEnd('/')}/v1/{Uri.EscapeDataString(_options.ApiKey)}/verify/lookup.json";
        try
        {
            using var response = await _http.PostAsync(url, new FormUrlEncodedContent(form), cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            var (status, messageId, cost) = ParseResponse(body);
            if (response.IsSuccessStatusCode && status == 200)
            {
                _logger.LogInformation("SMS pattern {Pattern} accepted by Kavenegar (messageId {MessageId}, receptor {Receptor})",
                    patternCode, messageId, MaskPhone(cleanPhone));
                return new PatternSmsResult(true, messageId, null, cost);
            }

            _logger.LogWarning("SMS pattern {Pattern} rejected by Kavenegar: HTTP {HttpStatus}, provider status {ProviderStatus} (receptor {Receptor})",
                patternCode, (int)response.StatusCode, status, MaskPhone(cleanPhone));
            return new PatternSmsResult(false, null, $"sms.provider_rejected:{status ?? (int)response.StatusCode}");
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        {
            // ex.Message only — the request URL (which carries the API key) is never logged.
            _logger.LogWarning("SMS pattern {Pattern} could not reach Kavenegar: {ErrorType} (receptor {Receptor})",
                patternCode, ex.GetType().Name, MaskPhone(cleanPhone));
            return new PatternSmsResult(false, null, "sms.provider_unavailable");
        }
    }

    /// <summary>Named tokens (token, token2, token3, token10, token20) keep their slot; other keys fill the free slots in order.</summary>
    public static IEnumerable<(string Slot, string Value)> MapTokens(IDictionary<string, string>? tokens)
    {
        if (tokens == null || tokens.Count == 0) yield break;
        var used = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var slot in TokenSlots)
        {
            if (tokens.TryGetValue(slot, out var v) && !string.IsNullOrWhiteSpace(v))
            {
                used.Add(slot);
                yield return (slot, v);
            }
        }
        var free = new Queue<string>(TokenSlots.Where(s => !used.Contains(s)));
        foreach (var (key, value) in tokens)
        {
            if (TokenSlots.Contains(key, StringComparer.OrdinalIgnoreCase) || string.IsNullOrWhiteSpace(value) || free.Count == 0) continue;
            yield return (free.Dequeue(), value);
        }
    }

    private static (int? Status, string? MessageId, int Cost) ParseResponse(string body)
    {
        try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(body);
            var root = doc.RootElement;
            int? status = root.TryGetProperty("return", out var ret) && ret.TryGetProperty("status", out var st) && st.TryGetInt32(out var s) ? s : null;
            string? messageId = null;
            var cost = 0;
            if (root.TryGetProperty("entries", out var entries) && entries.ValueKind == System.Text.Json.JsonValueKind.Array && entries.GetArrayLength() > 0)
            {
                var first = entries[0];
                if (first.TryGetProperty("messageid", out var mid)) messageId = mid.ToString();
                if (first.TryGetProperty("cost", out var c) && c.TryGetDecimal(out var dc)) cost = (int)dc;
            }
            return (status, messageId, cost);
        }
        catch (System.Text.Json.JsonException)
        {
            return (null, null, 0);
        }
    }

    private static string MaskPhone(string phone) => phone.Length >= 7 ? $"{phone[..4]}***{phone[^2..]}" : "***";
}

/// <summary>Development / Testing only (Program.cs refuses it in Production): records messages in memory, sends nothing.</summary>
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
        lock (_sentMessages)
        {
            _sentMessages.Add((cleanPhone, patternCode, tokens));
            // Phase 7: bounded — a long-running staging process must not accumulate every OTP forever.
            if (_sentMessages.Count > 200) _sentMessages.RemoveRange(0, _sentMessages.Count - 200);
        }

        var messageId = $"MOCK-SMS-{Guid.NewGuid():N}"[..16].ToUpperInvariant();
        return Task.FromResult(new PatternSmsResult(true, messageId, null, CostRials: 1200));
    }
}
