namespace Acadora.Modules.Core.Domain;

public sealed record RateLimitCheckResult(
    bool IsAllowed,
    int AttemptsCount,
    int RemainingAttempts,
    int LockoutSecondsRemaining);

public sealed class RateLimitingEngine
{
    private readonly Dictionary<string, List<DateTime>> _attemptsMap = new();
    private readonly object _lock = new();

    public RateLimitCheckResult CheckAndRecordAttempt(
        string clientKey,
        int maxAttemptsPerWindow = 5,
        int windowSeconds = 60)
    {
        lock (_lock)
        {
            var now = DateTime.UtcNow;
            var windowStart = now.AddSeconds(-windowSeconds);

            if (!_attemptsMap.TryGetValue(clientKey, out var attempts))
            {
                attempts = new List<DateTime>();
                _attemptsMap[clientKey] = attempts;
            }

            // Remove expired attempts outside the sliding window
            attempts.RemoveAll(t => t < windowStart);

            if (attempts.Count >= maxAttemptsPerWindow)
            {
                var oldest = attempts.Min();
                var remainingLockout = (int)Math.Ceiling((oldest.AddSeconds(windowSeconds) - now).TotalSeconds);
                if (remainingLockout < 1) remainingLockout = 1;

                return new RateLimitCheckResult(
                    IsAllowed: false,
                    AttemptsCount: attempts.Count,
                    RemainingAttempts: 0,
                    LockoutSecondsRemaining: remainingLockout);
            }

            attempts.Add(now);

            return new RateLimitCheckResult(
                IsAllowed: true,
                AttemptsCount: attempts.Count,
                RemainingAttempts: maxAttemptsPerWindow - attempts.Count,
                LockoutSecondsRemaining: 0);
        }
    }

    /// <summary>True when <paramref name="clientKey"/> already has <paramref name="maxAttemptsPerWindow"/> attempts in the window (records nothing).</summary>
    public bool IsBlocked(string clientKey, int maxAttemptsPerWindow, int windowSeconds)
    {
        lock (_lock)
        {
            if (!_attemptsMap.TryGetValue(clientKey, out var attempts)) return false;
            var windowStart = DateTime.UtcNow.AddSeconds(-windowSeconds);
            return attempts.Count(t => t >= windowStart) >= maxAttemptsPerWindow;
        }
    }

    public void Reset(string clientKey)
    {
        lock (_lock)
        {
            _attemptsMap.Remove(clientKey);
        }
    }
}
