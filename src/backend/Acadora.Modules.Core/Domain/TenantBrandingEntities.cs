using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class TenantBrandingConfig : AggregateRoot<Guid>
{
    private static readonly Regex HexColorRegex = new(@"^#(?:[0-9a-fA-F]{3}){1,2}$", RegexOptions.Compiled);

    public string PrimaryColorHex { get; private set; } = "#4F46E5";
    public string SecondaryColorHex { get; private set; } = "#10B981";
    public string? LogoUrl { get; private set; }
    public string? FaviconUrl { get; private set; }
    public string? CustomDomain { get; private set; }
    public string? CustomSmsSenderNumber { get; private set; }

    private TenantBrandingConfig() { }

    public static Result<TenantBrandingConfig> Create(
        Guid tenantId,
        string primaryColorHex = "#4F46E5",
        string secondaryColorHex = "#10B981",
        string? logoUrl = null,
        string? faviconUrl = null,
        string? customDomain = null,
        string? customSmsSenderNumber = null)
    {
        if (!HexColorRegex.IsMatch(primaryColorHex))
        {
            return Error.Validation("branding.invalid_primary_color", "کد رنگ اصلی باید یک فرمت معتبر هگزادسیمال باشد (مثال: #4F46E5)");
        }

        if (!HexColorRegex.IsMatch(secondaryColorHex))
        {
            return Error.Validation("branding.invalid_secondary_color", "کد رنگ ثانویه باید یک فرمت معتبر هگزادسیمال باشد");
        }

        return new TenantBrandingConfig
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PrimaryColorHex = primaryColorHex.Trim(),
            SecondaryColorHex = secondaryColorHex.Trim(),
            LogoUrl = logoUrl?.Trim(),
            FaviconUrl = faviconUrl?.Trim(),
            CustomDomain = customDomain?.Trim().ToLowerInvariant(),
            CustomSmsSenderNumber = customSmsSenderNumber?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
