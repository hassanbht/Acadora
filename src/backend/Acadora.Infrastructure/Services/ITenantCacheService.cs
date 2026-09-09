using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

/// <summary>
/// سرویس کشینگ امن چندمستأجری (Multi-Tenant Cache).
/// تمامی کلیدها به‌صورت خودکار با شناسه Tenant فعلی ایزوله و محافظت می‌شوند.
/// </summary>
public interface ITenantCacheService
{
    /// <summary>
    /// واکشی از کش یا تولید و ذخیره در صورت نبود داده (همراه با قفل Concurrency جهت جلوگیری از Cache Stampede).
    /// </summary>
    Task<T> GetOrCreateAsync<T>(
        string key,
        Func<Task<T>> factory,
        TimeSpan? absoluteExpiration = null,
        TimeSpan? slidingExpiration = null,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// دریافت مقدار کش در صورت وجود
    /// </summary>
    bool TryGetValue<T>(string key, out T? value);

    /// <summary>
    /// ذخیره مستقیم در کش
    /// </summary>
    void Set<T>(
        string key,
        T value,
        TimeSpan? absoluteExpiration = null,
        TimeSpan? slidingExpiration = null);

    /// <summary>
    /// حذف یک کلید مشخص از کش برای Tenant فعلی
    /// </summary>
    void Remove(string key);

    /// <summary>
    /// حذف غیرهمگام یک کلید مشخص از کش برای Tenant فعلی
    /// </summary>
    Task RemoveAsync(string key);

    /// <summary>
    /// ابطال دسته‌جمعی کلیدهایی که با یک پیشوند مشخص آغاز می‌شوند (مثلاً تمام کاتالوگ دوره‌های این Tenant)
    /// </summary>
    void RemoveByPrefix(string prefix);

    /// <summary>
    /// ابطال غیرهمگام دسته‌جمعی کلیدهایی با پیشوند مشخص
    /// </summary>
    Task RemoveByPrefixAsync(string prefix);
}

