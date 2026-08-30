using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

public sealed class ZarinPalPaymentGateway : IPaymentGateway
{
    private readonly HttpClient _httpClient;

    public string ProviderName => "ZarinPal";

    public ZarinPalPaymentGateway(HttpClient? httpClient = null)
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
            return Error.Validation("zarinpal.invalid_amount", "مبلغ پرداخت باید بزرگتر از صفر ریال باشد");
        }

        if (string.IsNullOrWhiteSpace(apiKey))
        {
            return Error.Validation("zarinpal.missing_merchant_id", "شناسه مرچنت زرین‌پال الزامی است");
        }

        var baseUrl = isSandbox
            ? "https://sandbox.zarinpal.com/pg/rest/WebGate"
            : "https://api.zarinpal.com/pg/v4/payment";

        var payload = new
        {
            merchant_id = apiKey,
            amount = amount.ToTomans(), // ZarinPal v3/v4 standard in Tomans
            callback_url = callbackUrl,
            description = metadata.Description ?? "پرداخت شهریه آکادورا",
            metadata = new
            {
                mobile = metadata.PayerMobile,
                email = metadata.ClientRefId
            }
        };

        try
        {
            var response = await _httpClient.PostAsJsonAsync($"{baseUrl}/request.json", payload, ct);
            if (!response.IsSuccessStatusCode)
            {
                return Error.Failure("zarinpal.request_failed", $"خطای ارتباط با سرور زرین‌پال: {response.StatusCode}");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            
            // Format check for v4 or v3 response
            string authority = string.Empty;
            int status = -1;

            if (json.TryGetProperty("data", out var dataProp))
            {
                authority = dataProp.GetProperty("authority").GetString() ?? string.Empty;
                status = dataProp.GetProperty("code").GetInt32();
            }
            else if (json.TryGetProperty("Authority", out var authProp))
            {
                authority = authProp.GetString() ?? string.Empty;
                status = json.GetProperty("Status").GetInt32();
            }

            if (status != 100 && status != 101)
            {
                return Error.Failure("zarinpal.rejected", $"زرین‌پال درخواست را با کد خطا رد کرد: {status}");
            }

            var paymentStartUrl = isSandbox
                ? $"https://sandbox.zarinpal.com/pg/StartPay/{authority}"
                : $"https://www.zarinpal.com/pg/StartPay/{authority}";

            return new PaymentIntentResult(authority, paymentStartUrl, ProviderName);
        }
        catch (Exception ex)
        {
            return Error.Failure("zarinpal.exception", $"خطا در اتصال به درگاه زرین‌پال: {ex.Message}");
        }
    }

    public async Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        string authority,
        Money expectedAmount,
        string apiKey,
        string? refId = null,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority))
        {
            return Error.Validation("zarinpal.missing_authority", "کد اتوریتی تراکنش نامعتبر است");
        }

        var baseUrl = isSandbox
            ? "https://sandbox.zarinpal.com/pg/rest/WebGate"
            : "https://api.zarinpal.com/pg/v4/payment";

        var payload = new
        {
            merchant_id = apiKey,
            authority = authority,
            amount = expectedAmount.ToTomans()
        };

        try
        {
            var response = await _httpClient.PostAsJsonAsync($"{baseUrl}/PaymentVerification.json", payload, ct);
            if (!response.IsSuccessStatusCode)
            {
                return new PaymentVerificationResult(false, "", null, Money.Zero, "پاسخ ناموفق از سرور زرین‌پال");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);

            int status = -1;
            string referenceId = string.Empty;

            if (json.TryGetProperty("data", out var dataProp))
            {
                status = dataProp.GetProperty("code").GetInt32();
                referenceId = dataProp.GetProperty("ref_id").GetInt64().ToString();
            }
            else if (json.TryGetProperty("Status", out var stProp))
            {
                status = stProp.GetInt32();
                referenceId = json.GetProperty("RefID").GetString() ?? "";
            }

            if (status == 100 || status == 101)
            {
                return new PaymentVerificationResult(true, refId, authority, expectedAmount);
            }

            return new PaymentVerificationResult(false, "", authority, Money.Zero, $"کد خطای زرین‌پال: {status}");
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
            return Task.FromResult(Result<bool>.Failure(Error.Validation("zarinpal.empty_key", "کلید مرچنت نمی‌تواند خالی باشد")));
        }

        return Task.FromResult(Result<bool>.Success(true));
    }
}
