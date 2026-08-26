using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Adapters;
using Acadora.SharedKernel;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.Services;

public sealed class KavenegarSmsAdapter : ISmsProvider
{
    private readonly HttpClient _httpClient;
    private readonly string _apiKey;
    private readonly ILogger<KavenegarSmsAdapter>? _logger;

    public KavenegarSmsAdapter(string apiKey, HttpClient? httpClient = null, ILogger<KavenegarSmsAdapter>? logger = null)
    {
        _apiKey = apiKey;
        _httpClient = httpClient ?? new HttpClient();
        _logger = logger;
    }

    public async Task<Result> SendPatternSmsAsync(
        PhoneNumber recipient,
        string patternCode,
        IDictionary<string, string> parameters,
        CancellationToken ct = default)
    {
        if (recipient == null || string.IsNullOrWhiteSpace(recipient.Value))
        {
            return Error.Validation("sms.invalid_recipient", "شماره گیرنده پیامک معتبر نیست");
        }

        if (string.IsNullOrWhiteSpace(patternCode))
        {
            return Error.Validation("sms.invalid_pattern", "کد الگوی پیامک الزامی است");
        }

        if (string.IsNullOrWhiteSpace(_apiKey))
        {
            return Error.Validation("sms.missing_api_key", "کلید دسترسی سرویس کاوه‌نگار تنظیم نشده است");
        }

        // Kavenegar Lookup standard parameters: token, token2, token3
        var token = parameters.TryGetValue("token", out var t1) ? t1 : parameters.Values.FirstOrDefault() ?? string.Empty;
        var token2 = parameters.TryGetValue("token2", out var t2) ? t2 : parameters.Values.Skip(1).FirstOrDefault();
        var token3 = parameters.TryGetValue("token3", out var t3) ? t3 : parameters.Values.Skip(2).FirstOrDefault();

        var queryParams = new List<string>
        {
            $"receptor={Uri.EscapeDataString(recipient.Value)}",
            $"template={Uri.EscapeDataString(patternCode)}",
            $"token={Uri.EscapeDataString(token)}"
        };

        if (!string.IsNullOrWhiteSpace(token2))
        {
            queryParams.Add($"token2={Uri.EscapeDataString(token2)}");
        }

        if (!string.IsNullOrWhiteSpace(token3))
        {
            queryParams.Add($"token3={Uri.EscapeDataString(token3)}");
        }

        var requestUrl = $"https://api.kavenegar.com/v1/{_apiKey}/verify/lookup.json?{string.Join("&", queryParams)}";

        try
        {
            // Sanitized logging: Invariant #9: Never log OTP or tokens
            _logger?.LogInformation("Dispatching Kavenegar Lookup SMS to pattern {PatternCode}", patternCode);

            var response = await _httpClient.GetAsync(requestUrl, ct);
            if (!response.IsSuccessStatusCode)
            {
                return Error.Failure("sms.kavenegar_http_error", $"خطای سرور کاوه‌نگار: {response.StatusCode}");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            if (json.TryGetProperty("return", out var returnObj))
            {
                var status = returnObj.GetProperty("status").GetInt32();
                if (status == 200)
                {
                    return Result.Success();
                }

                var msg = returnObj.GetProperty("message").GetString();
                return Error.Failure("sms.kavenegar_rejected", $"کاوه‌نگار درخواست را با کد {status} رد کرد: {msg}");
            }

            return Result.Success();
        }
        catch (Exception ex)
        {
            _logger?.LogError(ex, "Failed to send SMS via Kavenegar.");
            return Error.Failure("sms.kavenegar_exception", $"خطا در اتصال به سرویس پیامک: {ex.Message}");
        }
    }
}
