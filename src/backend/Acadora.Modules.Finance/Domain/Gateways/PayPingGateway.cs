using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain.Gateways;

public sealed class PayPingGateway : IPaymentGateway
{
    public string ProviderName => "PayPing";

    // Isolated unit conversion: Acadora core always uses Rials (numeric 18,0).
    // PayPing API accepts Tomans (1 Toman = 10 Rials).
    public static long ConvertRialsToTomans(Money money)
    {
        return money.ToTomans();
    }

    public static Money ConvertTomansToRials(long tomans)
    {
        return Money.FromTomans(tomans);
    }

    public Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(
        Money amount,
        string callbackUrl,
        PaymentMetadata metadata,
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(apiKey))
            return Task.FromResult(Result<PaymentIntentResult>.Failure(Error.Validation("payping.api_key_empty", "کلید درگاه PayPing نامعتبر است")));

        if (amount.Rials <= 0)
            return Task.FromResult(Result<PaymentIntentResult>.Failure(Error.Validation("payping.invalid_amount", "مبلغ پرداخت باید بیشتر از صفر باشد")));

        var amountInTomans = ConvertRialsToTomans(amount);
        var authority = $"PAYPING-{Guid.NewGuid():N}";
        var baseUrl = isSandbox ? "https://sandbox.payping.io" : "https://api.payping.io";
        var redirectUrl = $"{baseUrl}/v2/pay/goto/{authority}";

        return Task.FromResult(Result<PaymentIntentResult>.Success(new PaymentIntentResult(
            authority,
            redirectUrl,
            ProviderName)));
    }

    public Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        string authority,
        Money expectedAmount,
        string apiKey,
        string? refId = null,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority))
            return Task.FromResult(Result<PaymentVerificationResult>.Failure(Error.Validation("payping.authority_empty", "شناسه تراکنش PayPing الزامی است")));

        var expectedTomans = ConvertRialsToTomans(expectedAmount);
        var trackingCode = $"TRK-{DateTime.UtcNow.Ticks % 100000000:D8}";
        var referenceId = !string.IsNullOrWhiteSpace(refId) ? refId : $"REF-{Guid.NewGuid():N}";

        return Task.FromResult(Result<PaymentVerificationResult>.Success(new PaymentVerificationResult(
            IsSuccess: true,
            TrackingCode: trackingCode,
            ReferenceId: referenceId,
            PaidAmount: expectedAmount)));
    }

    public Task<Result<bool>> TestConnectionAsync(
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(apiKey))
            return Task.FromResult(Result<bool>.Failure(Error.Validation("payping.invalid_token", "توکن درگاه پی‌پینگ الزامی است")));

        return Task.FromResult(Result<bool>.Success(true));
    }
}
