using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain.Gateways;

public sealed record PaymentIntentResult(
    string Authority,
    string RedirectUrl,
    string GatewayProvider,
    string? PaymentCode = null);

public sealed record PaymentVerificationResult(
    bool IsSuccess,
    string TrackingCode,
    string? ReferenceId,
    Money PaidAmount,
    string? ErrorMessage = null,
    string? CardNumberMasked = null);

public sealed record PaymentMetadata(
    Guid InvoiceId,
    Guid StudentPersonId,
    string? PayerMobile = null,
    string? Description = null,
    string? ClientRefId = null);

public sealed record ResolvedSizPayCredentials(
    string MerchantId,
    string TerminalId,
    string Key,
    string IV,
    string? SignKey = null,
    string BaseUrl = "https://rt.sizpay.ir");


public interface IPaymentGateway
{
    string ProviderName { get; }
    
    Task<Result<PaymentIntentResult>> CreatePaymentIntentAsync(
        Money amount,
        string callbackUrl,
        PaymentMetadata metadata,
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default);

    Task<Result<PaymentVerificationResult>> VerifyPaymentAsync(
        string authority,
        Money expectedAmount,
        string apiKey,
        string? refId = null,
        bool isSandbox = false,
        CancellationToken ct = default);

    Task<Result<bool>> TestConnectionAsync(
        string apiKey,
        bool isSandbox = false,
        CancellationToken ct = default);
}
