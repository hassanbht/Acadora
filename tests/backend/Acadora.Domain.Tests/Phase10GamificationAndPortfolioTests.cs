using Acadora.Modules.Academic.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase10GamificationAndPortfolioTests
{
    [Fact]
    public void GamificationEngine_CalculatesXpAndUnlocksBadgesProperly()
    {
        var studentId = Guid.NewGuid();

        // High achiever student: 10 sessions streak, 5 artworks, top placement
        var profile = StudentGamificationEngine.EvaluateGamificationStatus(
            studentPersonId: studentId,
            attendedSessionsCount: 10,
            consecutiveAttendanceStreak: 10,
            submittedArtworksCount: 5,
            hasTopPlacementScore: true
        );

        // Expected XP: (10 * 15) + (5 * 50) + 100 = 150 + 250 + 100 = 500 XP
        Assert.Equal(500, profile.TotalXp);
        Assert.Equal(SkillProgressionTier.Creator, profile.CurrentTier);
        Assert.Equal("هنرمند آفریننده", profile.TierTitleFa);

        // Badges: PLACEMENT_STAR, ATTENDANCE_STREAK_5, ATTENDANCE_STREAK_10, FIRST_ARTWORK, GALLERY_PRO
        Assert.Equal(5, profile.UnlockedBadges.Count);
        Assert.Contains(profile.UnlockedBadges, b => b.BadgeCode == "BADGE_ATTENDANCE_STREAK_10");
        Assert.Contains(profile.UnlockedBadges, b => b.BadgeCode == "BADGE_GALLERY_PRO");
        Assert.Contains(profile.UnlockedBadges, b => b.BadgeCode == "BADGE_PLACEMENT_STAR");
    }

    [Fact]
    public void PortfolioPackager_GeneratesBilingualPortfolioWithValidSha256()
    {
        var studentId = Guid.NewGuid();
        var artworks = new List<ArtworkPortfolioItem>
        {
            new(Guid.NewGuid(), "کاراکتر انیمیشن دیو و ماه", "طراحی دیجیتال", DateTime.UtcNow, "ترکیب رنگ و پرسپکتیو عالی", 5, "https://storage.acadora.ir/art1.png"),
            new(Guid.NewGuid(), "منظره آبرنگ پاییزی", "آبرنگ سنتی", DateTime.UtcNow.AddDays(-10), "قلم‌گیری بسیار روان", 4, "https://storage.acadora.ir/art2.png")
        };

        var badges = new List<MeritBadge>
        {
            new("BADGE_CREATOR", "نشان هنرمند خلاق", "تکمیل آثار", "star", 50, DateTime.UtcNow)
        };

        var certCode = "ACD-CERT-1405-A1B2C3D4";

        var package = StudentPortfolioPackagerEngine.BuildPortfolioPackage(
            studentPersonId: studentId,
            studentFullNameFa: "آوا کاظمی",
            studentFullNameEn: "Ava Kazemi",
            academyName: "آکادمی هنر و پویانمایی آکادورا",
            artworks: artworks,
            badges: badges,
            certificateVerificationCode: certCode
        );

        Assert.Equal(2, package.TotalArtworksCount);
        Assert.Equal(1, package.EarnedBadges.Count);
        Assert.Equal("آوا کاظمی", package.StudentFullNameFa);
        Assert.NotNull(package.IntegrityHashSha256);
        Assert.Equal(64, package.IntegrityHashSha256.Length);
        Assert.Contains("Ava Kazemi", package.HtmlPresentation);
        Assert.Contains(certCode, package.HtmlPresentation);
        Assert.Contains("کاراکتر انیمیشن دیو و ماه", package.HtmlPresentation);
    }
}
