using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum SkillProgressionTier
{
    Novice = 1,       // نوآموز (۰ - ۱۹۹ XP)
    Explorer = 2,     // کاوشگر (۲۰۰ - ۴۹۹ XP)
    Creator = 3,      // آفریننده / هنرمند خلاق (۵۰۰ - ۹۹۹ XP)
    MasterProdigy = 4 // نابغه کوچک / استاد برجسته (۱۰۰۰+ XP)
}

public sealed record MeritBadge(
    string BadgeCode,
    string TitleFa,
    string DescriptionFa,
    string IconName,
    int XpValue,
    DateTime UnlockedAtUtc);

public sealed record GamificationProfile(
    Guid StudentPersonId,
    int TotalXp,
    SkillProgressionTier CurrentTier,
    string TierTitleFa,
    int NextTierRequiredXp,
    int ProgressPercentToNextTier,
    IReadOnlyList<MeritBadge> UnlockedBadges);

public static class StudentGamificationEngine
{
    public static SkillProgressionTier GetTierForXp(int xp) => xp switch
    {
        >= 1000 => SkillProgressionTier.MasterProdigy,
        >= 500 => SkillProgressionTier.Creator,
        >= 200 => SkillProgressionTier.Explorer,
        _ => SkillProgressionTier.Novice
    };

    public static string GetTierTitleFa(SkillProgressionTier tier) => tier switch
    {
        SkillProgressionTier.Novice => "نوآموز پرتلاش",
        SkillProgressionTier.Explorer => "کاوشگر خلاق",
        SkillProgressionTier.Creator => "هنرمند آفریننده",
        SkillProgressionTier.MasterProdigy => "نابغه آکادورا",
        _ => "هنرجو"
    };

    public static GamificationProfile EvaluateGamificationStatus(
        Guid studentPersonId,
        int attendedSessionsCount,
        int consecutiveAttendanceStreak,
        int submittedArtworksCount,
        bool hasTopPlacementScore)
    {
        int xp = 0;
        var badges = new List<MeritBadge>();

        // 1. Session attendance XP (15 XP per session)
        xp += attendedSessionsCount * 15;

        // 2. Artwork submission XP (50 XP per artwork)
        xp += submittedArtworksCount * 50;

        // 3. Placement test excellence bonus
        if (hasTopPlacementScore)
        {
            xp += 100;
            badges.Add(new MeritBadge(
                BadgeCode: "BADGE_PLACEMENT_STAR",
                TitleFa: "ستاره تعیین سطح",
                DescriptionFa: "کسب نمره درخشان در آزمون ارزیابی و تعیین سطح اولیه",
                IconName: "star_award",
                XpValue: 100,
                UnlockedAtUtc: DateTime.UtcNow
            ));
        }

        // 4. Attendance Streak Badges
        if (consecutiveAttendanceStreak >= 5)
        {
            badges.Add(new MeritBadge(
                BadgeCode: "BADGE_ATTENDANCE_STREAK_5",
                TitleFa: "نشان استمرار ۵ جلسه",
                DescriptionFa: "حضور منظم و بدون غیبت در ۵ جلسه آموزشی متوالی",
                IconName: "flame_streak",
                XpValue: 50,
                UnlockedAtUtc: DateTime.UtcNow
            ));
        }

        if (consecutiveAttendanceStreak >= 10)
        {
            badges.Add(new MeritBadge(
                BadgeCode: "BADGE_ATTENDANCE_STREAK_10",
                TitleFa: "قهرمان نظم کلاسی",
                DescriptionFa: "۱۰ جلسه حضور پیاپی و منظم در کلاس‌های ترم",
                IconName: "shield_gold",
                XpValue: 100,
                UnlockedAtUtc: DateTime.UtcNow
            ));
        }

        // 5. Artwork Portfolio Badge
        if (submittedArtworksCount >= 1)
        {
            badges.Add(new MeritBadge(
                BadgeCode: "BADGE_FIRST_ARTWORK",
                TitleFa: "اولین اثر هنری",
                DescriptionFa: "خلق و انتشار اولین پروژه در گالری پورتفولیو آکادورا",
                IconName: "palette_art",
                XpValue: 50,
                UnlockedAtUtc: DateTime.UtcNow
            ));
        }

        if (submittedArtworksCount >= 5)
        {
            badges.Add(new MeritBadge(
                BadgeCode: "BADGE_GALLERY_PRO",
                TitleFa: "گالری‌دار حرفه‌ای",
                DescriptionFa: "تولید و تکمیل ۵ اثر فاخر در آلبوم دیجیتال",
                IconName: "trophy_cup",
                XpValue: 150,
                UnlockedAtUtc: DateTime.UtcNow
            ));
        }

        var tier = GetTierForXp(xp);
        var tierTitle = GetTierTitleFa(tier);

        int nextTierXp = tier switch
        {
            SkillProgressionTier.Novice => 200,
            SkillProgressionTier.Explorer => 500,
            SkillProgressionTier.Creator => 1000,
            _ => 1000
        };

        int progressPercent = tier == SkillProgressionTier.MasterProdigy
            ? 100
            : (int)Math.Clamp(((double)xp / nextTierXp) * 100, 0, 100);

        return new GamificationProfile(
            StudentPersonId: studentPersonId,
            TotalXp: xp,
            CurrentTier: tier,
            TierTitleFa: tierTitle,
            NextTierRequiredXp: nextTierXp,
            ProgressPercentToNextTier: progressPercent,
            UnlockedBadges: badges.AsReadOnly()
        );
    }
}
