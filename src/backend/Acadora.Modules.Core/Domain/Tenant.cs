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
    public string Slug { get; private set; } = string.Empty;
    public string? LogoUrl { get; private set; }
    public string? ContactPhone { get; private set; }
    public TenantStatus Status { get; private set; } = TenantStatus.Active;
    public string FeatureFlagsJson { get; private set; } = "{}";

    private readonly List<Branch> _branches = new();
    public IReadOnlyCollection<Branch> Branches => _branches.AsReadOnly();

    private Tenant() { }

    public static Result<Tenant> Create(string name, string slug, string? contactPhone = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("tenant.name_empty", "نام آموزشگاه الزامی است");
        if (string.IsNullOrWhiteSpace(slug))
            return Error.Validation("tenant.slug_empty", "شناسه یکتا (slug) الزامی است");

        var tenant = new Tenant
        {
            Id = Guid.NewGuid(),
            Name = name.Trim(),
            Slug = slug.Trim().ToLowerInvariant(),
            ContactPhone = contactPhone,
            Status = TenantStatus.Active,
            CreatedAtUtc = DateTime.UtcNow
        };
        tenant.TenantId = tenant.Id; // Self-referencing tenant root
        return tenant;
    }

    public Branch AddBranch(string name, string code, string? address = null, string? phone = null)
    {
        var branch = new Branch(Id, name, code, address, phone);
        _branches.Add(branch);
        return branch;
    }
}

public sealed class Branch : Entity<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public string? Address { get; private set; }
    public string? Phone { get; private set; }
    public bool IsActive { get; private set; } = true;

    internal Branch() { }

    internal Branch(Guid tenantId, string name, string code, string? address, string? phone)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        Name = name;
        Code = code;
        Address = address;
        Phone = phone;
        IsActive = true;
        CreatedAtUtc = DateTime.UtcNow;
    }
}
