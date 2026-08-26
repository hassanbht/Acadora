using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase17AccessControlAndKioskTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void TotpQrSecurityEngine_GeneratesAndValidatesDynamicTokenAccurately()
    {
        // Arrange
        var engine = new TotpQrSecurityEngine();
        var studentId = Guid.NewGuid();
        var secretKey = "student-totp-secret-key-123";
        var fixedTime = new DateTime(2026, 8, 26, 10, 0, 15, DateTimeKind.Utc);

        // Act
        var tokenResult = engine.GenerateDynamicToken(studentId, secretKey, fixedTime);

        // Assert
        Assert.NotNull(tokenResult.Token);
        Assert.Equal(8, tokenResult.Token.Length);
        Assert.Equal(15, tokenResult.SecondsRemaining); // 30 - 15 = 15

        // Validate immediately
        var isValid = engine.ValidateDynamicToken(studentId, tokenResult.Token, secretKey, fixedTime);
        Assert.True(isValid);

        // Validate with slight 10-second drift (same or adjacent window)
        var isDriftValid = engine.ValidateDynamicToken(studentId, tokenResult.Token, secretKey, fixedTime.AddSeconds(10));
        Assert.True(isDriftValid);
    }

    [Fact]
    public void TotpQrSecurityEngine_RejectsExpiredOrTamperedToken()
    {
        // Arrange
        var engine = new TotpQrSecurityEngine();
        var studentId = Guid.NewGuid();
        var secretKey = "student-totp-secret-key-456";
        var time = DateTime.UtcNow;

        var tokenResult = engine.GenerateDynamicToken(studentId, secretKey, time);

        // Act & Assert 1: Tampered token
        var isTamperedValid = engine.ValidateDynamicToken(studentId, "99999999", secretKey, time);
        Assert.False(isTamperedValid);

        // Act & Assert 2: Different student ID
        var isDifferentStudentValid = engine.ValidateDynamicToken(Guid.NewGuid(), tokenResult.Token, secretKey, time);
        Assert.False(isDifferentStudentValid);

        // Act & Assert 3: Expired token (5 minutes later)
        var isExpiredValid = engine.ValidateDynamicToken(studentId, tokenResult.Token, secretKey, time.AddMinutes(5));
        Assert.False(isExpiredValid);
    }

    [Fact]
    public void StudentAccessNotificationDispatcher_BuildsParentAlertWithPickupPerson()
    {
        // Arrange
        var dispatcher = new StudentAccessNotificationDispatcher();
        var testTimeUtc = new DateTime(2026, 8, 26, 11, 30, 0, DateTimeKind.Utc); // 15:00 Iran Local

        // 1. CheckIn alert
        var checkInMsg = dispatcher.BuildAccessNotificationMessage(
            "آراد بهتویی",
            AccessEventType.CheckIn,
            pickupPersonName: null,
            testTimeUtc);

        Assert.Contains("آراد بهتویی", checkInMsg);
        Assert.Contains("وارد آکادمی شد", checkInMsg);

        // 2. CheckOut alert with authorized pickup person
        var checkOutMsg = dispatcher.BuildAccessNotificationMessage(
            "سارا راد",
            AccessEventType.CheckOut,
            pickupPersonName: "مادر (مریم حسینی)",
            testTimeUtc);

        Assert.Contains("سارا راد", checkOutMsg);
        Assert.Contains("مادر (مریم حسینی)", checkOutMsg);
        Assert.Contains("خارج گردید", checkOutMsg);
    }

    [Fact]
    public void StaffWorkHourCalculator_CalculatesWorkHoursDelayAndOvertimeAccurately()
    {
        // Arrange
        var calculator = new StaffWorkHourCalculator();

        // Shift is 08:00 to 16:00 Iran time (UTC is 04:30 to 12:30)
        // Staff clocks in at 08:30 Iran local (05:00 UTC) -> 30 mins delay
        // Staff clocks out at 17:15 Iran local (13:45 UTC) -> 75 mins overtime
        var clockInUtc = new DateTime(2026, 8, 26, 5, 0, 0, DateTimeKind.Utc);
        var clockOutUtc = new DateTime(2026, 8, 26, 13, 45, 0, DateTimeKind.Utc);

        // Act
        var summary = calculator.CalculateWorkShift(
            clockInUtc,
            clockOutUtc,
            shiftStartLocal: new TimeSpan(8, 0, 0),
            shiftEndLocal: new TimeSpan(16, 0, 0),
            gracePeriodMinutes: 15);

        // Assert
        Assert.Equal(525, summary.TotalMinutes); // 8 hours 45 mins = 525 mins
        Assert.Equal(8.75, summary.TotalHours);
        Assert.Equal(30, summary.DelayMinutes);   // 08:30 - 08:00 = 30 mins
        Assert.Equal(75, summary.OvertimeMinutes); // 17:15 - 16:00 = 75 mins
    }

    [Fact]
    public void KioskDevice_ManagesTrustState()
    {
        // Arrange
        var kiosk = KioskDevice.Create(
            _tenantId,
            "tablet-entrance-01",
            "تبلت کیوسک ورودی اصلی",
            Guid.NewGuid(),
            "fingerprint-sha256-abc");

        // Assert initial
        Assert.True(kiosk.IsTrusted);
        Assert.Equal("tablet-entrance-01", kiosk.DeviceIdentifier);

        // Act: revoke trust
        kiosk.SetTrusted(false);
        Assert.False(kiosk.IsTrusted);
    }
}
