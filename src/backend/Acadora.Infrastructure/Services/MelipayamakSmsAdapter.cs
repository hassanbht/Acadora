using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Adapters;
using Acadora.SharedKernel;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.Services;

public sealed class MelipayamakSmsAdapter : ISmsProvider
{
    private readonly HttpClient _httpClient;
    private readonly string _username;
    private readonly string _password;
    private readonly ILogger<MelipayamakSmsAdapter>? _logger;

    public MelipayamakSmsAdapter(string username, string password, HttpClient? httpClient = null, ILogger<MelipayamakSmsAdapter>? logger = null)
    {
        _username = username;
        _password = password;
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

        if (string.IsNullOrWhiteSpace(patternCode) || !int.TryParse(patternCode, out var bodyId))
        {
            return Error.Validation("sms.invalid_body_id", "شناسه الگوی ملی‌پیامک باید عددی باشد");
        }

        if (string.IsNullOrWhiteSpace(_username) || string.IsNullOrWhiteSpace(_password))
        {
            return Error.Validation("sms.missing_credentials", "نام کاربری یا کلمه عبور ملی‌پیامک تنظیم نشده است");
        }

        var textValues = string.Join(";", parameters.Values);

        var payload = new
        {
            username = _username,
            password = _password,
            text = textValues,
            to = recipient.Value,
            bodyId = bodyId
        };

        try
        {
            // Sanitized logging: Invariant #9: Never log OTP or tokens
            _logger?.LogInformation("Dispatching MeliPayamak BaseService SMS with BodyId {BodyId}", bodyId);

            var response = await _httpClient.PostAsJsonAsync("https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber", payload, ct);
            if (!response.IsSuccessStatusCode)
            {
                return Error.Failure("sms.melipayamak_http_error", $"خطای سرور ملی‌پیامک: {response.StatusCode}");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            if (json.TryGetProperty("Value", out var valProp))
            {
                var valStr = valProp.GetString() ?? string.Empty;
                // Positive long number indicates success in Melipayamak
                if (long.TryParse(valStr, out var recId) && recId > 100)
                {
                    return Result.Success();
                }

                return Error.Failure("sms.melipayamak_rejected", $"ملی‌پیامک خطای ارسال بازگرداند: {valStr}");
            }

            return Result.Success();
        }
        catch (Exception ex)
        {
            _logger?.LogError(ex, "Failed to send SMS via Melipayamak.");
            return Error.Failure("sms.melipayamak_exception", $"خطا در ارسال پیامک ملی‌پیامک: {ex.Message}");
        }
    }
}
