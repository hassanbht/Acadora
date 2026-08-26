using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed class InterBranchSettlement : AggregateRoot<Guid>
{
    public Guid SourceBranchId { get; private set; }
    public Guid HostBranchId { get; private set; }
    public Money TotalCollectedAmount { get; private set; } = Money.Zero;
    public Money SourceBranchShare { get; private set; } = Money.Zero;
    public Money HostBranchShare { get; private set; } = Money.Zero;
    public decimal HostSharePercentage { get; private set; }
    public bool IsSettled { get; private set; } = false;
    public DateTime? SettledAtUtc { get; private set; }

    private InterBranchSettlement() { }

    public static InterBranchSettlement Create(
        Guid tenantId,
        Guid sourceBranchId,
        Guid hostBranchId,
        Money totalCollectedAmount,
        Money sourceBranchShare,
        Money hostBranchShare,
        decimal hostSharePercentage)
    {
        return new InterBranchSettlement
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            SourceBranchId = sourceBranchId,
            HostBranchId = hostBranchId,
            TotalCollectedAmount = totalCollectedAmount,
            SourceBranchShare = sourceBranchShare,
            HostBranchShare = hostBranchShare,
            HostSharePercentage = hostSharePercentage,
            IsSettled = true,
            SettledAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class InterBranchClearingHouse
{
    public InterBranchSettlement SettleRevenue(
        Guid tenantId,
        Guid sourceBranchId,
        Guid hostBranchId,
        Money totalRevenue,
        decimal hostBranchSharePercent = 0.70m)
    {
        var hostRials = (long)Math.Round(totalRevenue.Rials * hostBranchSharePercent, 0);
        var hostShare = Money.FromRials(hostRials);

        var sourceRials = totalRevenue.Rials - hostShare.Rials;
        var sourceShare = Money.FromRials(Math.Max(sourceRials, 0));

        return InterBranchSettlement.Create(
            tenantId,
            sourceBranchId,
            hostBranchId,
            totalRevenue,
            sourceShare,
            hostShare,
            hostBranchSharePercent);
    }
}
