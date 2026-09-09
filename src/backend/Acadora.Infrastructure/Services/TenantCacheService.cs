using System.Collections.Concurrent;
using Acadora.SharedKernel;
using Microsoft.Extensions.Caching.Memory;

namespace Acadora.Infrastructure.Services;

public sealed class TenantCacheService : ITenantCacheService
{
    private readonly IMemoryCache _memoryCache;
    private readonly ITenantContext _tenantContext;
    private static readonly ConcurrentDictionary<string, SemaphoreSlim> _locks = new();
    private static readonly ConcurrentDictionary<string, ConcurrentDictionary<string, byte>> _tenantKeyRegistry = new();

    public TenantCacheService(IMemoryCache memoryCache, ITenantContext tenantContext)
    {
        _memoryCache = memoryCache;
        _tenantContext = tenantContext;
    }

    private string BuildTenantScopedKey(string key)
    {
        var tid = _tenantContext.TenantId != Guid.Empty
            ? _tenantContext.TenantId.ToString("N")
            : "global";
        return $"tenant:{tid}:{key.Trim().ToLowerInvariant()}";
    }

    private void RegisterKey(string rawKey)
    {
        var tid = _tenantContext.TenantId != Guid.Empty
            ? _tenantContext.TenantId.ToString("N")
            : "global";

        var tenantKeys = _tenantKeyRegistry.GetOrAdd(tid, _ => new ConcurrentDictionary<string, byte>());
        tenantKeys.TryAdd(rawKey.Trim().ToLowerInvariant(), 0);
    }

    private void UnregisterKey(string rawKey)
    {
        var tid = _tenantContext.TenantId != Guid.Empty
            ? _tenantContext.TenantId.ToString("N")
            : "global";

        if (_tenantKeyRegistry.TryGetValue(tid, out var tenantKeys))
        {
            tenantKeys.TryRemove(rawKey.Trim().ToLowerInvariant(), out _);
        }
    }

    public async Task<T> GetOrCreateAsync<T>(
        string key,
        Func<Task<T>> factory,
        TimeSpan? absoluteExpiration = null,
        TimeSpan? slidingExpiration = null,
        CancellationToken cancellationToken = default)
    {
        var scopedKey = BuildTenantScopedKey(key);

        if (_memoryCache.TryGetValue(scopedKey, out T? cachedValue) && cachedValue is not null)
        {
            return cachedValue;
        }

        var lockObj = _locks.GetOrAdd(scopedKey, _ => new SemaphoreSlim(1, 1));
        await lockObj.WaitAsync(cancellationToken);
        try
        {
            // بررسی مجدد بعد از عبور از قفل (Double-Check Pattern)
            if (_memoryCache.TryGetValue(scopedKey, out T? recheckedValue) && recheckedValue is not null)
            {
                return recheckedValue;
            }

            var freshValue = await factory();

            if (freshValue is not null)
            {
                Set(key, freshValue, absoluteExpiration, slidingExpiration);
            }

            return freshValue;
        }
        finally
        {
            lockObj.Release();
            // اگر قفل دیگری منتظر نیست، جهت آزادسازی رم پاک شود
            if (lockObj.CurrentCount == 1)
            {
                _locks.TryRemove(scopedKey, out _);
            }
        }
    }

    public bool TryGetValue<T>(string key, out T? value)
    {
        var scopedKey = BuildTenantScopedKey(key);
        return _memoryCache.TryGetValue(scopedKey, out value);
    }

    public void Set<T>(
        string key,
        T value,
        TimeSpan? absoluteExpiration = null,
        TimeSpan? slidingExpiration = null)
    {
        if (value is null) return;

        var scopedKey = BuildTenantScopedKey(key);
        var options = new MemoryCacheEntryOptions();

        if (absoluteExpiration.HasValue)
        {
            options.SetAbsoluteExpiration(absoluteExpiration.Value);
        }
        else
        {
            // پیش‌فرض انقضای قطعی: ۳۰ دقیقه
            options.SetAbsoluteExpiration(TimeSpan.FromMinutes(30));
        }

        if (slidingExpiration.HasValue)
        {
            options.SetSlidingExpiration(slidingExpiration.Value);
        }

        _memoryCache.Set(scopedKey, value, options);
        RegisterKey(key);
    }

    public void Remove(string key)
    {
        var scopedKey = BuildTenantScopedKey(key);
        _memoryCache.Remove(scopedKey);
        UnregisterKey(key);
    }

    public Task RemoveAsync(string key)
    {
        Remove(key);
        return Task.CompletedTask;
    }

    public void RemoveByPrefix(string prefix)
    {
        var tid = _tenantContext.TenantId != Guid.Empty
            ? _tenantContext.TenantId.ToString("N")
            : "global";

        if (!_tenantKeyRegistry.TryGetValue(tid, out var tenantKeys))
        {
            return;
        }

        var normalizedPrefix = prefix.Trim().ToLowerInvariant();
        var matchingKeys = tenantKeys.Keys
            .Where(k => k.StartsWith(normalizedPrefix, StringComparison.OrdinalIgnoreCase))
            .ToList();

        foreach (var rawKey in matchingKeys)
        {
            var scopedKey = $"tenant:{tid}:{rawKey}";
            _memoryCache.Remove(scopedKey);
            tenantKeys.TryRemove(rawKey, out _);
        }
    }

    public Task RemoveByPrefixAsync(string prefix)
    {
        RemoveByPrefix(prefix);
        return Task.CompletedTask;
    }
}

