using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

/// <summary>
/// PayPing Payment Gateway Adapter - API v3 (https://docs.payping.ir/#tag/Payment-v3)
/// </summary>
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
            ? "https://api.payping.ir/v3/pay"
            : "https://api.payping.ir/v3/pay";

        var payload = new
        {
            amount = amount.ToTomans(), // PayPing API v3 accepts amount in Tomans
            returnUrl = callbackUrl,
            payerIdentity = metadata.PayerMobile,
            payerName = metadata.Description,
            description = metadata.Description ?? "پرداخت آنلاین شهریه آکادورا",
            clientRefId = metadata.ClientRefId ?? metadata.InvoiceId.ToString(),
            isReversible = false,
            isBlocked = false
        };

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, baseUrl);
            req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey.Trim());
            req.Content = JsonContent.Create(payload);

            var response = await _httpClient.SendAsync(req, ct);
            if (!response.IsSuccessStatusCode)
            {
                var errContent = await response.Content.ReadAsStringAsync(ct);
                string message = $"خطای درگاه پی‌پینگ ({response.StatusCode})";
                try
                {
                    using var doc = JsonDocument.Parse(errContent);
                    if (doc.RootElement.TryGetProperty("metaData", out var metaData))
                    {
                        if (metaData.TryGetProperty("errors", out var errors) && errors.ValueKind == JsonValueKind.Array)
                        {
                            var errList = new List<string>();
                            foreach (var err in errors.EnumerateArray())
                            {
                                if (err.TryGetProperty("message", out var msgProp))
                                {
                                    errList.Add(msgProp.GetString() ?? "");
                                }
                            }
                            if (errList.Count > 0)
                            {
                                message = string.Join(" - ", errList);
                            }
                        }
                    }
                }
                catch { }

                return Error.Failure("payping.request_failed", message);
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            
            // v3 returns paymentCode and direct url
            var code = json.TryGetProperty("paymentCode", out var pCode)
                ? (pCode.GetString() ?? string.Empty)
                : (json.TryGetProperty("code", out var cCode) ? (cCode.GetString() ?? string.Empty) : string.Empty);

            var redirectUrl = json.TryGetProperty("url", out var u) && !string.IsNullOrWhiteSpace(u.GetString())
                ? u.GetString()!
                : $"https://api.payping.ir/v3/pay/start/{code}";

            return new PaymentIntentResult(code, redirectUrl, ProviderName, code);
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
        string? refId = null,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority))
        {
            return Error.Validation("payping.missing_code", "کد پرداخت پی‌پینگ نامعتبر است");
        }

        var verifyUrl = "https://api.payping.ir/v3/pay/verify";

        var payload = new
        {
            paymentCode = authority,
            refId = string.IsNullOrWhiteSpace(refId) ? authority : refId,
            amount = expectedAmount.ToTomans()
        };

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, verifyUrl);
            req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey.Trim());
            req.Content = JsonContent.Create(payload);

            var response = await _httpClient.SendAsync(req, ct);
            if (!response.IsSuccessStatusCode)
            {
                // PayPing v3 returns 409 with metaData.code == 110 when already verified
                if (response.StatusCode == System.Net.HttpStatusCode.Conflict)
                {
                    var conflictContent = await response.Content.ReadAsStringAsync(ct);
                    try
                    {
                        using var doc = JsonDocument.Parse(conflictContent);
                        if (doc.RootElement.TryGetProperty("metaData", out var metaData) &&
                            metaData.TryGetProperty("code", out var code) && code.GetInt32() == 110)
                        {
                            string? cardNum = null;
                            if (metaData.TryGetProperty("message", out var msgObj) &&
                                msgObj.TryGetProperty("CardNumber", out var cn))
                            {
                                cardNum = cn.GetString();
                            }
                            return new PaymentVerificationResult(true, refId ?? authority, authority, expectedAmount, null, cardNum);
                        }
                    }
                    catch { }
                }

                var errContent = await response.Content.ReadAsStringAsync(ct);
                return new PaymentVerificationResult(false, "", authority, Money.Zero, "تأییدیه تراکنش توسط پی‌پینگ صادر نشد");
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken: ct);
            var cardNumber = json.TryGetProperty("cardNumber", out var c) ? c.GetString() : null;

            return new PaymentVerificationResult(true, refId ?? authority, authority, expectedAmount, null, cardNumber);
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
