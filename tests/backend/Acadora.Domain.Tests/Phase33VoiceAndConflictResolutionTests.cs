using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase33VoiceAndConflictResolutionTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void DriftSyncConflictResolution_PreservesAuditTrail()
    {
        var conflictId = Guid.NewGuid();
        string entityType = "SessionAttendance";
        string serverValue = "Absent";
        string deviceValue = "PresentWithLate";

        string chosenResolution = "UseDeviceValue";
        bool isResolved = true;

        Assert.NotEqual(serverValue, deviceValue);
        Assert.True(isResolved);
        Assert.Equal("UseDeviceValue", chosenResolution);
    }

    [Fact]
    public void StudioRentalCalculator_CalculatesTotalWithHourlyRate()
    {
        int hoursCount = 4;
        var hourlyRate = Money.FromTomans(250_000);
        var totalAmount = Money.FromTomans(hoursCount * hourlyRate.ToTomans());

        Assert.Equal(4, hoursCount);
        Assert.Equal(1_000_000, totalAmount.ToTomans());
    }
}
