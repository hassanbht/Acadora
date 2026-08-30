using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain.Gateways;

public sealed class PayPingSandboxGateway : IPaymentGateway
{
    public string ProviderName => "PayPingSandbox";

    public Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(
        Money amount,
        string callbackUrl,
        PaymentMetadata metadata,
        string apiKey,
        bool isSandbox = true,
        CancellationToken ct = default)
    {
        if (amount.Rials <= 0)
            return Task.FromResult(Result<PaymentIntentResult>.Failure(Error.Validation("sandbox.invalid_amount", "مبلغ پرداخت نامعتبر است")));

        var authority = $"SANDBOX-AUTH-{Guid.NewGuid():N}";
        var redirectUrl = $"https://sandbox.acadora.ir/pay/simulate/{authority}";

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
        bool isSandbox = true,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(authority))
            return Task.FromResult(Result<PaymentVerificationResult>.Failure(Error.Validation("sandbox.authority_empty", "شناسه تراکنش الزامی است")));

        var tracking = $"SB-TRK-{Guid.NewGuid():N}"[..16].ToUpperInvariant();
        var referenceId = !string.IsNullOrWhiteSpace(refId) ? refId : $"SB-REF-{Guid.NewGuid():N}"[..16].ToUpperInvariant();

        return Task.FromResult(Result<PaymentVerificationResult>.Success(new PaymentVerificationResult(
            IsSuccess: true,
            TrackingCode: tracking,
            ReferenceId: referenceId,
            PaidAmount: expectedAmount)));
    }

    public Task<Result<bool>> TestConnectionAsync(
        string apiKey,
        bool isSandbox = true,
        CancellationToken ct = default)
    {
        return Task.FromResult(Result<bool>.Success(true));
    }
}
