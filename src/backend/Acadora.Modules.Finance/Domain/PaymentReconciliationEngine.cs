using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record PaymentGatewayCallbackPayload(
    string RefId,
    string ClientRefId,
    long AmountRials,
    string CardNumber,
    string CardHashPan,
    string GatewayProvider = "PayPing");

public sealed record PaymentVerificationResult(
    bool IsSuccess,
    string Status,
    string TrackingCode,
    Money VerifiedAmount,
    string Message);

public sealed record UnidentifiedPaymentEntry(
    Guid Id,
    string RefId,
    Money Amount,
    DateTime OccurredAtUtc,
    string PayerCardMasked,
    string DiscrepancyReason);

public sealed record DailyReconciliationReport(
    DateTime ReconciliationDateUtc,
    int TotalGatewayTransactions,
    int TotalSettledTransactions,
    Money TotalSettledAmount,
    Money TotalDiscrepancyAmount,
    List<UnidentifiedPaymentEntry> UnidentifiedEntries);

public sealed class PaymentReconciliationEngine
{
    public PaymentVerificationResult VerifyTransaction(
        PaymentTransaction transaction,
        PaymentGatewayCallbackPayload callback)
    {
        if (transaction.Status == PaymentStatus.Verified)
        {
            // Idempotent return (Invariant #8)
            return new PaymentVerificationResult(
                IsSuccess: true,
                Status: "AlreadyVerified",
                TrackingCode: transaction.TrackingCode ?? callback.RefId,
                VerifiedAmount: transaction.Amount,
                Message: "تراکنش قبلاً با موفقیت تایید و تسویه شده است."
            );
        }

        if (transaction.Amount.Rials != callback.AmountRials)
        {
            return new PaymentVerificationResult(
                IsSuccess: false,
                Status: "AmountMismatch",
                TrackingCode: callback.RefId,
                VerifiedAmount: Money.FromRials(callback.AmountRials),
                Message: $"مبلغ پرداخت‌شده ({callback.AmountRials:N0} ریال) با مبلغ فاکتور ({transaction.Amount.Rials:N0} ریال) مغایرت دارد."
            );
        }

        // Simulate Gateway Verify Call
        return new PaymentVerificationResult(
            IsSuccess: true,
            Status: "Verified",
            TrackingCode: callback.RefId,
            VerifiedAmount: transaction.Amount,
            Message: "تراکنش با موفقیت در شاپرک تایید و رسید دیجیتال صادر شد."
        );
    }

    public DailyReconciliationReport ReconcileDaily(
        DateTime dateUtc,
        List<PaymentTransaction> systemTransactions,
        List<PaymentGatewayCallbackPayload> gatewaySettlementFeed)
    {
        var unidentified = new List<UnidentifiedPaymentEntry>();
        long totalSettledRials = 0;
        long totalDiscrepancyRials = 0;

        var systemTransByRef = systemTransactions
            .Where(t => !string.IsNullOrEmpty(t.ReferenceId))
            .ToDictionary(t => t.ReferenceId!);

        foreach (var feedItem in gatewaySettlementFeed)
        {
            if (systemTransByRef.TryGetValue(feedItem.RefId, out var matchedTx))
            {
                if (matchedTx.Amount.Rials == feedItem.AmountRials)
                {
                    totalSettledRials += feedItem.AmountRials;
                }
                else
                {
                    totalDiscrepancyRials += Math.Abs(matchedTx.Amount.Rials - feedItem.AmountRials);
                    unidentified.Add(new UnidentifiedPaymentEntry(
                        Guid.NewGuid(),
                        feedItem.RefId,
                        Money.FromRials(feedItem.AmountRials),
                        DateTime.UtcNow,
                        feedItem.CardNumber,
                        "مغایرت مبلغ بین فاکتور سیستم و گزارش بانک"
                    ));
                }
            }
            else
            {
                totalDiscrepancyRials += feedItem.AmountRials;
                unidentified.Add(new UnidentifiedPaymentEntry(
                    Guid.NewGuid(),
                    feedItem.RefId,
                    Money.FromRials(feedItem.AmountRials),
                    DateTime.UtcNow,
                    feedItem.CardNumber,
                    "تراکنش درگاه بانکی بدون فاکتور متناظر در سیستم"
                ));
            }
        }

        return new DailyReconciliationReport(
            ReconciliationDateUtc: dateUtc,
            TotalGatewayTransactions: gatewaySettlementFeed.Count,
            TotalSettledTransactions: gatewaySettlementFeed.Count - unidentified.Count,
            TotalSettledAmount: Money.FromRials(totalSettledRials),
            TotalDiscrepancyAmount: Money.FromRials(totalDiscrepancyRials),
            UnidentifiedEntries: unidentified
        );
    }
}
