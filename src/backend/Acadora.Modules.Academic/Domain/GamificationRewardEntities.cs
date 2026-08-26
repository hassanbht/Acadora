using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum BadgeType
{
    PerfectAttendance = 1,  // انضباط برتر و بدون غیبت
    TopArtist = 2,          // هنرمند خلاق ماه
    HomeworkMaster = 3,     // استاد تمرین و پروژه‌ها
    TermChampion = 4        // قهرمان ترم و رتبه اول کلاس
}

public sealed class BadgeAward : Entity<Guid>
{
    public BadgeType Badge { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public DateTime AwardedAtUtc { get; private set; }

    internal BadgeAward() { }

    public static BadgeAward Create(Guid tenantId, BadgeType badge, string title)
    {
        return new BadgeAward
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Badge = badge,
            Title = title.Trim(),
            AwardedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class RewardStoreItem : AggregateRoot<Guid>
{
    public string Title { get; private set; } = string.Empty;
    public int CostInPoints { get; private set; }
    public int AvailableStock { get; private set; }
    public bool IsActive { get; private set; } = true;

    private RewardStoreItem() { }

    public static RewardStoreItem Create(
        Guid tenantId,
        string title,
        int costInPoints,
        int availableStock)
    {
        return new RewardStoreItem
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            CostInPoints = costInPoints,
            AvailableStock = availableStock,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public bool TryDecrementStock()
    {
        if (AvailableStock <= 0)
            return false;

        AvailableStock--;
        UpdatedAtUtc = DateTime.UtcNow;
        return true;
    }
}

public sealed class StudentGamificationProfile : AggregateRoot<Guid>
{
    private readonly List<BadgeAward> _badges = new();

    public Guid StudentPersonId { get; private set; }
    public int TotalEarnedPoints { get; private set; } = 0;
    public int CurrentAvailablePoints { get; private set; } = 0;

    public IReadOnlyCollection<BadgeAward> Badges => _badges.AsReadOnly();

    private StudentGamificationProfile() { }

    public static StudentGamificationProfile Create(Guid tenantId, Guid studentPersonId)
    {
        return new StudentGamificationProfile
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            TotalEarnedPoints = 0,
            CurrentAvailablePoints = 0,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void AwardPoints(int points, string reason)
    {
        if (points <= 0) return;

        TotalEarnedPoints += points;
        CurrentAvailablePoints += points;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void AwardBadge(BadgeType badge, string title)
    {
        var award = BadgeAward.Create(TenantId, badge, title);
        _badges.Add(award);
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public Result RedeemReward(RewardStoreItem item)
    {
        if (CurrentAvailablePoints < item.CostInPoints)
        {
            return Error.Validation("gamification.insufficient_points", "امتیازهای کسب‌شده هنرجو برای دریافت این جایزه کافی نیست");
        }

        if (!item.TryDecrementStock())
        {
            return Error.Validation("gamification.out_of_stock", "موجودی این جایزه در فروشگاه به اتمام رسیده است");
        }

        CurrentAvailablePoints -= item.CostInPoints;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
