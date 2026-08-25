using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum TenantStatus
{
    Active = 1,
    Suspended = 2,
    Trial = 3
}

public sealed class Tenant : AggregateRoot<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string DisplayName { get; private set; } = string.Empty;
    public string Slug { get; private set; } = string.Empty;
    public string? LogoUrl { get; private set; }
    public string? ContactPhone { get; private set; }
    public string? ContactEmail { get; private set; }
    public string? Address { get; private set; }
    public TenantStatus Status { get; private set; } = TenantStatus.Active;
    public string SettingsJson { get; private set; } = "{}";

    private TenantSettings? _settings;
    public TenantSettings Settings => _settings ??= TenantSettings.Deserialize(SettingsJson);

    private readonly List<Branch> _branches = new();
    public IReadOnlyCollection<Branch> Branches => _branches.AsReadOnly();

    private Tenant() { }

    public static Result<Tenant> Create(
        string name,
        string slug,
        string? displayName = null,
        string? contactPhone = null,
        string? contactEmail = null,
        string? address = null,
        TenantSettings? initialSettings = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("tenant.name_empty", "نام آموزشگاه الزامی است");
        if (string.IsNullOrWhiteSpace(slug))
            return Error.Validation("tenant.slug_empty", "شناسه یکتا (slug) الزامی است");

        var settings = initialSettings ?? new TenantSettings();

        var tenant = new Tenant
        {
            Id = Guid.NewGuid(),
            Name = name.Trim(),
            DisplayName = string.IsNullOrWhiteSpace(displayName) ? name.Trim() : displayName.Trim(),
            Slug = slug.Trim().ToLowerInvariant(),
            ContactPhone = contactPhone?.Trim(),
            ContactEmail = contactEmail?.Trim().ToLowerInvariant(),
            Address = address?.Trim(),
            Status = TenantStatus.Active,
            SettingsJson = settings.Serialize(),
            _settings = settings,
            CreatedAtUtc = DateTime.UtcNow
        };
        tenant.TenantId = tenant.Id;
        return tenant;
    }

    public Result UpdateProfile(
        string name,
        string displayName,
        string? contactPhone,
        string? contactEmail,
        string? address,
        string? logoUrl)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("tenant.name_empty", "نام آموزشگاه الزامی است");

        Name = name.Trim();
        DisplayName = string.IsNullOrWhiteSpace(displayName) ? name.Trim() : displayName.Trim();
        ContactPhone = contactPhone?.Trim();
        ContactEmail = contactEmail?.Trim().ToLowerInvariant();
        Address = address?.Trim();
        LogoUrl = logoUrl?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result UpdateSettings(TenantSettings settings)
    {
        if (settings == null)
            return Error.Validation("tenant.settings_null", "تنظیمات نمی‌تواند خالی باشد");

        _settings = settings;
        SettingsJson = settings.Serialize();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public Result SetStatus(TenantStatus status)
    {
        Status = status;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public bool IsActive() => Status == TenantStatus.Active;

    public Branch AddBranch(string name, string code, string? address = null, string? phone = null, string? email = null, Guid? managerPersonId = null)
    {
        var branch = new Branch(Id, name, code, address, phone, email, managerPersonId);
        _branches.Add(branch);
        return branch;
    }
}
