using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record InterBranchClearingVoucher(
    Guid VoucherId,
    Guid TenantId,
    Guid SourceBranchId,
    Guid DestinationBranchId,
    Money Amount,
    string SettlementReason,
    string ReferenceCode,
    DateTime SettledAtUtc);

public sealed class MultiBranchClearingSettlementEngine
{
    public Result<InterBranchClearingVoucher> GenerateClearingVoucher(
        Guid tenantId,
        Guid sourceBranchId,
        Guid destinationBranchId,
        Money amount,
        string settlementReason,
        IClock clock)
    {
        if (sourceBranchId == destinationBranchId)
        {
            return Error.Validation("clearing.same_branch", "شعبه مبدأ و مقصد در تسویه بین‌شعب نمی‌توانند یکسان باشند");
        }

        if (amount.Rials <= 0)
        {
            return Error.Validation("clearing.invalid_amount", "مبلغ تسویه بین‌شعب باید بزرگتر از صفر باشد");
        }

        if (string.IsNullOrWhiteSpace(settlementReason))
        {
            return Error.Validation("clearing.reason_empty", "شرح و علت تسویه حساب بین‌شعب الزامی است");
        }

        var refCode = $"CLR-{clock.UtcNow.Year}-{Guid.NewGuid().ToString("N")[..6].ToUpperInvariant()}";

        var voucher = new InterBranchClearingVoucher(
            VoucherId: Guid.NewGuid(),
            TenantId: tenantId,
            SourceBranchId: sourceBranchId,
            DestinationBranchId: destinationBranchId,
            Amount: amount,
            SettlementReason: settlementReason.Trim(),
            ReferenceCode: refCode,
            SettledAtUtc: clock.UtcNow);

        return voucher;
    }
}
