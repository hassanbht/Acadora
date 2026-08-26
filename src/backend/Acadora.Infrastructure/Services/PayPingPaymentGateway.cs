using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

public sealed class PayPingPaymentGateway : IPaymentGateway
{
    private readonly HttpClient _httpClient;

    public string ProviderName => "PayPing";

    public PayPingPaymentGateway(HttpClient? httpClient = null)
    {
        _httpClient = httpClient ?? new HttpClient();
    }

    public async Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(
        Money amount,
        string callbackUrl,
        PaymentMetadata metadata,
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (amount.Rials <= 0)
        {
            return Error.Validation("payping.invalid_amount", "مبلغ پرداخت باید بزرگتر از صفر ریال باشد");
        }

        if (string.IsNullOrWhiteSpace(apiKey))
        {
            return Error.Validation("payping.missing_token", "توکن دسترسی درگاه پی‌پینگ الزامی است");
        }

        var baseUrl = isSandbox
            ? "https://api.payping.ir/v2/pay"
            : "https://api.payping.ir/v2/pay";

        var payload = new
        {
            amount = amount.ToTomans(), // PayPing API v2 is in Tomans
            returnUrl = callbackUrl,
            payerIdentity = metadata.PayerMobile,
            payerName = metadata.Description,
            description = metadata.Description ?? "پرداخت آنلاین شهریه کلاس آکادورا",
            clientRefId = metadata.ClientRefId ?? metadata.InvoiceId.ToString()
        };

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, baseUrl);
            req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
            req.Content = JsonContent.Create(payload);

            var response = await _httpClient.SendAsync(req, ct);
            if (!response.IsSuccessStatusCode)
            {
                var errContent = await response.Content.ReadAsStringAsync(ct);
                return Error.Failure("payping.request_failed", $"خطای درگاه پی‌پینگ: {response.StatusCode} - {errContent}");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            var code = json.GetProperty("code").GetString() ?? string.Empty;

            var redirectUrl = $"https://api.payping.ir/v2/pay/gotoipg/{code}";

            return new PaymentIntentResult(code, redirectUrl, ProviderName);
        }
        catch (Exception ex)
        {
            return Error.Failure("payping.exception", $"خطا در اتصال به درگاه پی‌پینگ: {ex.Message}");
        }
    }

    public async Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        string authority,
        Money expectedAmount,
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority))
        {
            return Error.Validation("payping.missing_code", "کد پرداخت پی‌پینگ نامعتبر است");
        }

        var verifyUrl = "https://api.payping.ir/v2/pay/verify";

        var payload = new
        {
            refId = authority,
            amount = expectedAmount.ToTomans()
        };

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, verifyUrl);
            req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
            req.Content = JsonContent.Create(payload);

            var response = await _httpClient.SendAsync(req, ct);
            if (!response.IsSuccessStatusCode)
            {
                return new PaymentVerificationResult(false, "", authority, Money.Zero, "تأییدیه تراکنش توسط پی‌پینگ صادر نشد");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            var cardNumber = json.TryGetProperty("cardNumber", out var c) ? c.GetString() : null;

            return new PaymentVerificationResult(true, authority, cardNumber, expectedAmount);
        }
        catch (Exception ex)
        {
            return new PaymentVerificationResult(false, "", authority, Money.Zero, ex.Message);
        }
    }

    public Task<Result<bool>> TestConnectionAsync(string apiKey, bool isSandbox = false, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(apiKey))
        {
            return Task.FromResult(Result<bool>.Failure(Error.Validation("payping.empty_key", "کلید پی‌پینگ نمی‌تواند خالی باشد")));
        }

        return Task.FromResult(Result<bool>.Success(true));
    }
}
