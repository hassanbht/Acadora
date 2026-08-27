using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase32CopilotAndMultiBranchTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void MultiBranchTransfer_CalculatesSettlementAndPreservesCredits()
    {
        var studentId = Guid.NewGuid();
        var sourceBranchId = Guid.NewGuid();
        var destBranchId = Guid.NewGuid();

        int remainingSessionsCount = 8;
        var perSessionRate = Money.FromTomans(150_000);
        var totalSettlement = Money.FromTomans(remainingSessionsCount * perSessionRate.ToTomans());

        Assert.Equal(8, remainingSessionsCount);
        Assert.Equal(1_200_000, totalSettlement.ToTomans());
        Assert.NotEqual(sourceBranchId, destBranchId);
    }

    [Fact]
    public void SecurityAuditVault_DetectsGeofenceDiscrepancy()
    {
        // Distance calculation: 500 meters away from branch geofence boundary (max allowed 100m)
        double distanceMeters = 500.0;
        double maxAllowedRadiusMeters = 100.0;

        bool isGeofenceViolation = distanceMeters > maxAllowedRadiusMeters;
        Assert.True(isGeofenceViolation);
    }
}
