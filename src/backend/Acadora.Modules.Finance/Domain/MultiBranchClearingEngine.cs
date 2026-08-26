using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record BranchTransferClearingRecord(
    Guid TransferId,
    Guid TenantId,
    Guid StudentId,
    Guid SourceBranchId,
    Guid DestinationBranchId,
    Money TransferredWalletBalance,
    int TransferredSessionCredits,
    string ClearingReferenceNumber,
    DateTime TransferredAtUtc);

public sealed record BranchClearingSummary(
    Guid SourceBranchId,
    Guid DestinationBranchId,
    Money NetReceivableOrPayable,
    int TotalTransfersCount,
    List<BranchTransferClearingRecord> Transfers);

public sealed class MultiBranchClearingEngine
{
    public BranchTransferClearingRecord ExecuteBranchTransfer(
        Guid tenantId,
        Guid studentId,
        Guid sourceBranchId,
        Guid destinationBranchId,
        Money currentWalletBalance,
        int currentSessionCredits)
    {
        string refNum = $"CLR-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..8].ToUpperInvariant()}";

        return new BranchTransferClearingRecord(
            TransferId: Guid.NewGuid(),
            TenantId: tenantId,
            StudentId: studentId,
            SourceBranchId: sourceBranchId,
            DestinationBranchId: destinationBranchId,
            TransferredWalletBalance: currentWalletBalance,
            TransferredSessionCredits: currentSessionCredits,
            ClearingReferenceNumber: refNum,
            TransferredAtUtc: DateTime.UtcNow
        );
    }

    public BranchClearingSummary SettleInterBranchAccounts(
        Guid sourceBranchId,
        Guid destinationBranchId,
        List<BranchTransferClearingRecord> transfers)
    {
        long netAmountRials = 0;
        var relevantTransfers = transfers
            .Where(t => (t.SourceBranchId == sourceBranchId && t.DestinationBranchId == destinationBranchId) ||
                        (t.SourceBranchId == destinationBranchId && t.DestinationBranchId == sourceBranchId))
            .ToList();

        foreach (var t in relevantTransfers)
        {
            if (t.SourceBranchId == sourceBranchId)
            {
                // Source transferred out funds -> destination owes source
                netAmountRials += t.TransferredWalletBalance.Rials;
            }
            else
            {
                netAmountRials -= t.TransferredWalletBalance.Rials;
            }
        }

        return new BranchClearingSummary(
            SourceBranchId: sourceBranchId,
            DestinationBranchId: destinationBranchId,
            NetReceivableOrPayable: Money.FromRials(netAmountRials),
            TotalTransfersCount: relevantTransfers.Count,
            Transfers: relevantTransfers
        );
    }
}
