using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase24MessagingAndGamificationTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void CommunicationSafetyShield_FiltersPhoneNumbersAndSanitizes()
    {
        // Arrange
        var shield = new CommunicationSafetyShield();
        var rawMessage = "سلام استاد، لطفا با شماره من 09121112233 تماس بگیرید یا به سایت https://t.me/chat مراجعه فرمایید";
        var daytime = new TimeOnly(14, 0); // 2:00 PM (Within working hours)

        // Act
        var result = shield.InspectAndSanitize(rawMessage, daytime, new TimeOnly(8, 0), new TimeOnly(20, 0));

        // Assert
        Assert.False(result.IsClean);
        Assert.DoesNotContain("09121112233", result.SanitizedContent);
        Assert.DoesNotContain("https://t.me/chat", result.SanitizedContent);
        Assert.Contains("[شماره تماس فیلتر شد]", result.SanitizedContent);
        Assert.Contains("[لینک خارجی فیلتر شد]", result.SanitizedContent);
        Assert.False(result.IsOutsideWorkingHours);
    }

    [Fact]
    public void CommunicationSafetyShield_EnforcesWorkingHoursQuietWindow()
    {
        // Arrange
        var shield = new CommunicationSafetyShield();
        var rawMessage = "سلام استاد، تکالیف جلسه بعد چیست؟";
        var nightTime = new TimeOnly(23, 30); // 11:30 PM (Outside working hours)

        // Act
        var result = shield.InspectAndSanitize(rawMessage, nightTime, new TimeOnly(8, 0), new TimeOnly(20, 0));

        // Assert
        Assert.True(result.IsClean); // No sensitive data
        Assert.True(result.IsOutsideWorkingHours);
        Assert.Contains("ساعات استراحت", result.WarningMessage);
    }

    [Fact]
    public void InterBranchClearingHouse_CalculatesRevenueSplitAndGeneratesSettlement()
    {
        // Arrange
        var clearingHouse = new InterBranchClearingHouse();
        var sourceBranchId = Guid.NewGuid();
        var hostBranchId = Guid.NewGuid();
        var totalTuition = Money.FromTomans(1_000_000); // 10,000,000 Rials

        // Act: 70% Host, 30% Source
        var settlement = clearingHouse.SettleRevenue(_tenantId, sourceBranchId, hostBranchId, totalTuition, hostBranchSharePercent: 0.70m);

        // Assert
        Assert.Equal(10_000_000L, settlement.TotalCollectedAmount.Rials);
        Assert.Equal(7_000_000L, settlement.HostBranchShare.Rials);
        Assert.Equal(700_000L, settlement.HostBranchShare.ToTomans());
        Assert.Equal(3_000_000L, settlement.SourceBranchShare.Rials);
        Assert.Equal(300_000L, settlement.SourceBranchShare.ToTomans());
        Assert.True(settlement.IsSettled);
    }

    [Fact]
    public void StudentGamificationProfile_AwardsPointsAndRedeemsRewards()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var profile = StudentGamificationProfile.Create(_tenantId, studentId);
        var rewardItem = RewardStoreItem.Create(_tenantId, "دفترچه طراحی آکادورا", costInPoints: 300, availableStock: 5);

        // Act 1: Award 500 Points and TopArtist Badge
        profile.AwardPoints(500, "تحویل سر وقت تمرین نقاشی دیجیتال");
        profile.AwardBadge(BadgeType.TopArtist, "هنرمند برتر ماه");

        Assert.Equal(500, profile.TotalEarnedPoints);
        Assert.Equal(500, profile.CurrentAvailablePoints);
        Assert.Single(profile.Badges);

        // Act 2: Redeem Reward of 300 points
        var redeem1 = profile.RedeemReward(rewardItem);
        Assert.True(redeem1.IsSuccess);
        Assert.Equal(200, profile.CurrentAvailablePoints);
        Assert.Equal(4, rewardItem.AvailableStock);

        // Act 3: Try to redeem again with insufficient points (200 < 300)
        var redeem2 = profile.RedeemReward(rewardItem);
        Assert.True(redeem2.IsFailure);
        Assert.Equal("gamification.insufficient_points", redeem2.Error.Code);
        Assert.Equal(200, profile.CurrentAvailablePoints);
    }
}
