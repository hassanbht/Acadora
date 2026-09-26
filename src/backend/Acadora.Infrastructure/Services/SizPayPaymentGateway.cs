using System.Globalization;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;

namespace Acadora.Infrastructure.Services;

/// <summary>
/// SizPay (KimiaIPG route service) credentials. Values come only from server configuration
/// (<c>PaymentGateway:SizPay:*</c> via environment variables / dotnet user-secrets) — never from the repo or a client.
/// <para><c>KeyData</c> is the packed key string SizPay issues (<c>V0</c> + repeated <c>[3-digit length][value]</c>
/// segments: base64 of merchant+terminal, AES key, AES IV). Explicit <c>MerchantId</c>/<c>TerminalId</c>/<c>Key</c>/
/// <c>IV</c> override the packed values. <c>SignKey</c> (SizPay "کلید امضاء") is optional: with it every request
/// carries <c>SignData</c> = AES(csv + "," + HMAC-SHA256(csv)); without it the key and IV are sent as UserName/Password
/// with an empty SignData, exactly as SizPay's own sample does for Confirm.</para>
/// </summary>
public sealed class SizPayOptions
{
    public const string Section = "PaymentGateway:SizPay";
    public string BaseUrl { get; set; } = "https://rt.sizpay.ir";
    public string? KeyData { get; set; }
    public string? MerchantId { get; set; }
    public string? TerminalId { get; set; }
    public string? Key { get; set; }
    public string? IV { get; set; }
    public string? SignKey { get; set; }

    public bool IsConfigured => Resolve() is { } r && r.MerchantId.Length > 0 && r.TerminalId.Length > 0 && r.Key.Length > 0 && r.IV.Length > 0;

    public ResolvedSizPayCredentials? Resolve()
    {
        string? merchant = MerchantId, terminal = TerminalId, key = Key, iv = IV;
        if (!string.IsNullOrWhiteSpace(KeyData))
        {
            var parts = ParseKeyData(KeyData.Trim());
            if (parts.Count >= 3)
            {
                if (string.IsNullOrWhiteSpace(merchant) || string.IsNullOrWhiteSpace(terminal))
                {
                    string ids;
                    try { ids = Encoding.UTF8.GetString(Convert.FromBase64String(parts[0])); }
                    catch (FormatException) { ids = string.Empty; }
                    // The first segment carries merchant (15 digits) + terminal (8 digits), e.g. SizPay sample 500118980400008 / 18001507.
                    if (ids.Length > 8 && ids.All(char.IsDigit))
                    {
                        merchant = string.IsNullOrWhiteSpace(merchant) ? ids[..^8] : merchant;
                        terminal = string.IsNullOrWhiteSpace(terminal) ? ids[^8..] : terminal;
                    }
                }
                key = string.IsNullOrWhiteSpace(key) ? parts[1] : key;
                iv = string.IsNullOrWhiteSpace(iv) ? parts[2] : iv;
            }
        }
        if (merchant == null || terminal == null || key == null || iv == null) return null;
        return new ResolvedSizPayCredentials(merchant.Trim(), terminal.Trim(), key.Trim(), iv.Trim(), string.IsNullOrWhiteSpace(SignKey) ? null : SignKey.Trim(), BaseUrl.TrimEnd('/'));
    }

    /// <summary><c>V0</c> followed by <c>[3-digit length][value]</c> segments.</summary>
    public static IReadOnlyList<string> ParseKeyData(string keyData)
    {
        var result = new List<string>();
        if (!keyData.StartsWith("V0", StringComparison.Ordinal)) return result;
        var i = 2;
        while (i + 3 <= keyData.Length)
        {
            if (!int.TryParse(keyData.AsSpan(i, 3), NumberStyles.None, CultureInfo.InvariantCulture, out var len) || len <= 0 || i + 3 + len > keyData.Length)
                return new List<string>();
            result.Add(keyData.Substring(i + 3, len));
            i += 3 + len;
        }
        return i == keyData.Length ? result : new List<string>();
    }
}

/// <summary>
/// SizPay IPG adapter (REST: <c>/api/Payment/GetToken</c>, browser POST to <c>/Route/Payment</c>, server-to-server
/// <c>/api/Payment/Confirm</c>). The amount is always in rials and always comes from the server-side payment attempt;
/// a payment counts only when Confirm returns ResCod 0 with the expected amount and OrderID (our attempt id).
/// </summary>
public sealed class SizPayPaymentGateway : IPaymentGateway
{
    public const string Provider = "SizPay";
    private readonly HttpClient _http;
    private readonly SizPayOptions _options;
    // SizPay's model binder expects the exact PascalCase names of its sample (MerchantID, TerminalID, …).
    private static readonly JsonSerializerOptions Wire = new() { PropertyNamingPolicy = null };

    public SizPayPaymentGateway(HttpClient http, SizPayOptions options)
    {
        _http = http;
        _options = options;
    }

    public string ProviderName => Provider;
    public bool IsConfigured => _options.IsConfigured;
    public string PaymentRouteUrl => (_options.Resolve()?.BaseUrl ?? _options.BaseUrl.TrimEnd('/')) + "/Route/Payment";
    public static string GetRouteUrl(ResolvedSizPayCredentials c) => c.BaseUrl.TrimEnd('/') + "/Route/Payment";
    public ResolvedSizPayCredentials? Credentials => _options.Resolve();

    public Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(Money amount, string callbackUrl, PaymentMetadata metadata, string apiKey, bool isSandbox = false, CancellationToken ct = default)
    {
        var c = _options.Resolve();
        if (c == null) return Task.FromResult<Result<PaymentIntentResult>>(Error.Failure("payment.gateway_not_configured", "درگاه سیزپی پیکربندی نشده است"));
        return CreatePaymentIntentAsync(amount, callbackUrl, metadata, c, ct);
    }

    public async Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(Money amount, string callbackUrl, PaymentMetadata metadata, ResolvedSizPayCredentials c, CancellationToken ct = default)
    {
        if (amount.Rials <= 0) return Error.Validation("sizpay.invalid_amount", "مبلغ پرداخت باید بیشتر از صفر باشد");
        if (c == null) return Error.Failure("payment.gateway_not_configured", "درگاه سیزپی پیکربندی نشده است");
        var orderId = metadata.ClientRefId ?? metadata.InvoiceId.ToString();
        var docDate = JalaliDate.FromDateTimeUtc(DateTime.UtcNow).ToString().Replace('-', '/');
        var extraInf = metadata.InvoiceId.ToString("N");
        const string invoiceNo = "";

        var csv = string.Join(",", c.MerchantId, c.TerminalId, amount.Rials.ToString(CultureInfo.InvariantCulture), docDate, orderId, callbackUrl, extraInf, invoiceNo);
        var sign = SignData(c, csv);
        if (sign.IsFailure) return sign.Error;

        var request = new GetTokenRequest
        {
            MerchantID = c.MerchantId,
            TerminalID = c.TerminalId,
            Amount = amount.Rials,
            DocDate = docDate,
            OrderID = orderId,
            ReturnURL = callbackUrl,
            ExtraInf = extraInf,
            InvoiceNo = invoiceNo,
            AppExtraInf = new AppExtraInfo
            {
                PayerMobile = metadata.PayerMobile ?? string.Empty,
                Descr = metadata.Description ?? string.Empty,
                PayTitle = metadata.Description ?? string.Empty
            },
            SignData = sign.Value,
            UserName = c.SignKey == null ? c.Key : string.Empty,
            Password = c.SignKey == null ? c.IV : string.Empty
        };
        try
        {
            using var response = await _http.PostAsJsonAsync(c.BaseUrl + "/api/Payment/GetToken", request, Wire, ct);
            if (!response.IsSuccessStatusCode)
                return Error.Failure("sizpay.request_failed", $"خطا در اتصال به درگاه سیزپی ({(int)response.StatusCode})");
            var body = await response.Content.ReadFromJsonAsync<TokenResponse>(cancellationToken: ct);
            if (body == null || body.ResCod != 0 || string.IsNullOrWhiteSpace(body.Token))
                return Error.Failure("sizpay.token_rejected", body?.Message ?? "درگاه سیزپی توکن پرداخت صادر نکرد");
            return new PaymentIntentResult(body.Token, GetRouteUrl(c), Provider, body.Token);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            return Error.Failure("sizpay.unreachable", "درگاه سیزپی در دسترس نیست");
        }
    }

    /// <summary>
    /// Server-to-server Confirm. <paramref name="refId"/> must be the attempt's OrderID; a mismatching order or amount
    /// is treated as a failed verification (never as a successful payment).
    /// </summary>
    public Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(string authority, Money expectedAmount, string apiKey, string? refId = null, bool isSandbox = false, CancellationToken ct = default)
    {
        var c = _options.Resolve();
        if (c == null) return Task.FromResult<Result<PaymentVerificationResult>>(Error.Failure("payment.gateway_not_configured", "درگاه سیزپی پیکربندی نشده است"));
        return VerifyPaymentAsync(authority, expectedAmount, c, refId, ct);
    }

    public async Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(string authority, Money expectedAmount, ResolvedSizPayCredentials? c, string? refId = null, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority)) return Error.Validation("sizpay.missing_token", "توکن پرداخت سیزپی نامعتبر است");
        // Phase 6: no silent fallback to the server-wide options — the caller resolves the tenant's own credentials.
        var resolved = c;
        if (resolved == null) return Error.Failure("payment.gateway_not_configured", "درگاه سیزپی پیکربندی نشده است");
        var sign = SignData(resolved, string.Join(",", resolved.MerchantId, resolved.TerminalId, authority));
        if (sign.IsFailure) return sign.Error;
        var request = new ConfirmRequest
        {
            MerchantID = resolved.MerchantId,
            TerminalID = resolved.TerminalId,
            Token = authority,
            SignData = sign.Value,
            UserName = resolved.SignKey == null ? resolved.Key : string.Empty,
            Password = resolved.SignKey == null ? resolved.IV : string.Empty
        };
        try
        {
            using var response = await _http.PostAsJsonAsync(resolved.BaseUrl + "/api/Payment/Confirm", request, Wire, ct);
            if (!response.IsSuccessStatusCode)
                return new PaymentVerificationResult(false, string.Empty, null, Money.Zero, $"sizpay_http_{(int)response.StatusCode}");
            var body = await response.Content.ReadFromJsonAsync<ConfirmResponse>(cancellationToken: ct);
            if (body == null || body.ResCod != 0)
                return new PaymentVerificationResult(false, string.Empty, null, Money.Zero, $"sizpay_rescod_{body?.ResCod}");
            if (body.Amount != expectedAmount.Rials)
                return new PaymentVerificationResult(false, string.Empty, null, Money.Zero, "sizpay_amount_mismatch");
            if (refId != null && !string.Equals(body.OrderID, refId, StringComparison.OrdinalIgnoreCase))
                return new PaymentVerificationResult(false, string.Empty, null, Money.Zero, "sizpay_order_mismatch");
            return new PaymentVerificationResult(true, body.TraceNo ?? body.TransNo ?? string.Empty,
                body.RefNo == 0 ? body.TransNo : body.RefNo.ToString(CultureInfo.InvariantCulture), expectedAmount, null, MaskCard(body.CardNo));
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            // Unreachable ≠ failed: the caller keeps the attempt Pending and retries (the callback or a later verify).
            return Error.Failure("sizpay.unreachable", "درگاه سیزپی در دسترس نیست");
        }
    }

    public Task<Result<bool>> TestConnectionAsync(string apiKey, bool isSandbox = false, CancellationToken ct = default) =>
        TestConnectionAsync(_options.Resolve(), ct);

    public Task<Result<bool>> TestConnectionAsync(ResolvedSizPayCredentials? c, CancellationToken ct = default) =>
        Task.FromResult(c != null && !string.IsNullOrWhiteSpace(c.MerchantId) && !string.IsNullOrWhiteSpace(c.TerminalId) && !string.IsNullOrWhiteSpace(c.Key) && !string.IsNullOrWhiteSpace(c.IV)
            ? Result<bool>.Success(true)
            : Result<bool>.Failure(Error.Failure("payment.gateway_not_configured", "درگاه سیزپی پیکربندی نشده است")));

    /// <summary>SignData = AES-256-CBC(PKCS7)(csv + "," + base64(HMAC-SHA256(signKey, csv))); empty without a sign key.</summary>
    public static Result<string> SignData(ResolvedSizPayCredentials c, string csv)
    {
        if (c.SignKey == null) return string.Empty;
        try
        {
            var mac = Convert.ToBase64String(HMACSHA256.HashData(Encoding.UTF8.GetBytes(c.SignKey), Encoding.UTF8.GetBytes(csv)));
            using var aes = Aes.Create();
            aes.Key = Convert.FromBase64String(c.Key);
            var iv = Convert.FromBase64String(c.IV);
            if (iv.Length != 16)
                return Error.Failure("sizpay.iv_unsupported", "طول IV سیزپی پشتیبانی نمی‌شود (فقط بلوک ۱۲۸ بیتی)");
            aes.IV = iv;
            aes.Mode = CipherMode.CBC;
            aes.Padding = PaddingMode.PKCS7;
            var plain = Encoding.UTF8.GetBytes(csv + "," + mac);
            return Convert.ToBase64String(aes.EncryptCbc(plain, iv, PaddingMode.PKCS7));
        }
        catch (FormatException)
        {
            return Error.Failure("sizpay.key_invalid", "کلیدهای درگاه سیزپی نامعتبر است");
        }
        catch (CryptographicException)
        {
            return Error.Failure("sizpay.key_invalid", "کلیدهای درگاه سیزپی نامعتبر است");
        }
    }

    private static string? MaskCard(string? card)
    {
        if (string.IsNullOrWhiteSpace(card)) return null;
        var digits = new string(card.Where(char.IsDigit).ToArray());
        return digits.Length >= 10 ? $"{digits[..6]}******{digits[^4..]}" : "****";
    }

    private sealed class AppExtraInfo
    {
        public string PayerNm { get; set; } = string.Empty;
        public string PayerMobile { get; set; } = string.Empty;
        public string PayerEmail { get; set; } = string.Empty;
        public string PayerIP { get; set; } = string.Empty;
        public string Descr { get; set; } = string.Empty;
        public string PayTitle { get; set; } = string.Empty;
        public string PayerNCode { get; set; } = string.Empty;
        public long PayTitleID { get; set; }
    }

    private sealed class GetTokenRequest
    {
        public string MerchantID { get; set; } = string.Empty;
        public string TerminalID { get; set; } = string.Empty;
        public long Amount { get; set; }
        public string DocDate { get; set; } = string.Empty;
        public string OrderID { get; set; } = string.Empty;
        public string ReturnURL { get; set; } = string.Empty;
        public string ExtraInf { get; set; } = string.Empty;
        public string InvoiceNo { get; set; } = string.Empty;
        public AppExtraInfo AppExtraInf { get; set; } = new();
        public string SignData { get; set; } = string.Empty;
        public string UserName { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
    }

    private sealed class ConfirmRequest
    {
        public string MerchantID { get; set; } = string.Empty;
        public string TerminalID { get; set; } = string.Empty;
        public string Token { get; set; } = string.Empty;
        public string SignData { get; set; } = string.Empty;
        public string UserName { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
    }

    private sealed class TokenResponse
    {
        public int ResCod { get; set; }
        public string? Message { get; set; }
        public string? Token { get; set; }
    }

    private sealed class ConfirmResponse
    {
        public int ResCod { get; set; }
        public string? Message { get; set; }
        public long Amount { get; set; }
        public string? CardNo { get; set; }
        public string? TransNo { get; set; }
        public long RefNo { get; set; }
        public string? TraceNo { get; set; }
        public string? OrderID { get; set; }
        [JsonExtensionData] public Dictionary<string, JsonElement>? Extra { get; set; }
    }
}
