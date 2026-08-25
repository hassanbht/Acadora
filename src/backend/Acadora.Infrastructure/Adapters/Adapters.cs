using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Adapters;

public interface IPaymentGateway
{
    Task<Result<PaymentInitiationResult>> InitiatePaymentAsync(
        Guid tenantId,
        Money amount,
        string returnUrl,
        string clientRefId,
        CancellationToken ct = default);

    Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        Guid tenantId,
        Money expectedAmount,
        string refId,
        CancellationToken ct = default);
}

public sealed record PaymentInitiationResult(string PaymentCode, string RedirectUrl);
public sealed record PaymentVerificationResult(bool IsSuccess, string TrackingCode, string? CardNumberMasked);

public sealed class PayPingSandboxPaymentGateway : IPaymentGateway
{
    public Task<Result<PaymentInitiationResult>> InitiatePaymentAsync(
        Guid tenantId,
        Money amount,
        string returnUrl,
        string clientRefId,
        CancellationToken ct = default)
    {
        // PayPing sandbox mock flow
        var code = "SANDBOX-" + Guid.NewGuid().ToString("N")[..10];
        var redirect = $"https://sandbox.payping.ir/v2/pay/gotoipg/{code}";
        return Task.FromResult<Result<PaymentInitiationResult>>(new PaymentInitiationResult(code, redirect));
    }

    public Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        Guid tenantId,
        Money expectedAmount,
        string refId,
        CancellationToken ct = default)
    {
        var tracking = "TRK-" + DateTime.UtcNow.Ticks.ToString()[^8..];
        return Task.FromResult<Result<PaymentVerificationResult>>(new PaymentVerificationResult(true, tracking, "6037-99**-****-1234"));
    }
}

public interface ISmsProvider
{
    Task<Result> SendPatternSmsAsync(PhoneNumber recipient, string patternCode, IDictionary<string, string> parameters, CancellationToken ct = default);
}

public sealed class SandboxSmsProvider : ISmsProvider
{
    public Task<Result> SendPatternSmsAsync(PhoneNumber recipient, string patternCode, IDictionary<string, string> parameters, CancellationToken ct = default)
    {
        // In sandbox / test mode: logs SMS pattern invocation without sending actual SMS or leaking secrets
        return Task.FromResult(Result.Success());
    }
}
