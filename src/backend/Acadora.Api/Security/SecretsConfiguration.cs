using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;

namespace Acadora.Api.Security;

/// <summary>
/// Phase 0 (SEC-02): هیچ Secret نباید در ریپو باشد. مقادیر فقط از Configuration (متغیر محیطی،
/// dotnet user-secrets یا Secret Store) خوانده می‌شوند. فقط در محیط‌های Development/Testing یک مقدار
/// محلی غیرقابل‌استفاده در پروداکشن جایگزین می‌شود؛ در هر محیط دیگری نبودِ Secret باعث توقف Startup می‌شود.
/// </summary>
public static class SecretsConfiguration
{
    public const int MinimumSecretLength = 32;

    public static bool IsLocalEnvironment(IHostEnvironment env) =>
        env.IsDevelopment() || env.IsEnvironment("Testing") || env.IsEnvironment("RlsIntegrationTesting");

    public static string RequireSecret(IConfiguration configuration, IHostEnvironment env, string key)
    {
        var value = configuration[key];
        if (!string.IsNullOrWhiteSpace(value))
        {
            if (value.Length < MinimumSecretLength)
            {
                throw new InvalidOperationException(
                    $"Configuration secret '{key}' must be at least {MinimumSecretLength} characters.");
            }
            return value;
        }

        if (IsLocalEnvironment(env))
        {
            // مقدار ثابت فقط برای اجرای محلی و تست‌ها؛ در هیچ محیط دیگری پذیرفته نمی‌شود.
            return $"local-development-only::{key}::not-a-production-secret";
        }

        throw new InvalidOperationException(
            $"Required secret '{key}' is not configured. Set it via environment variable " +
            $"'{key.Replace(":", "__")}' or a secret store.");
    }

    public static string RequireConnectionString(IConfiguration configuration, IHostEnvironment env, string name)
    {
        var value = configuration.GetConnectionString(name);
        if (!string.IsNullOrWhiteSpace(value))
        {
            return value;
        }

        if (IsLocalEnvironment(env))
        {
            return "Host=localhost;Port=5432;Database=acadora_db;Username=postgres;Include Error Detail=true;";
        }

        throw new InvalidOperationException(
            $"Connection string '{name}' is not configured. Set it via environment variable 'ConnectionStrings__{name}'.");
    }
}

/// <summary>کلید امضا و issuer/audience توکن دسترسی؛ صدور و اعتبارسنجی هر دو از همین مقدار استفاده می‌کنند.</summary>
public sealed record JwtSigningSettings(byte[] KeyBytes, string Issuer, string Audience);
