namespace Acadora.SharedKernel;

public interface IClock
{
    DateTime UtcNow { get; }
}

public sealed class SystemClock : IClock
{
    public DateTime UtcNow => DateTime.UtcNow;
}

public interface ITenantContext
{
    Guid TenantId { get; }
    Guid? BranchId { get; }
    Guid? UserId { get; }
    string? Username { get; }
    IReadOnlySet<string> Roles { get; }
    IReadOnlySet<string> Permissions { get; }
    IReadOnlySet<Guid> AllowedBranchIds { get; }
    bool HasPermission(string permission);
    bool CanAccessBranch(Guid branchId);
}

public class TenantContext : ITenantContext
{
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }
    public Guid? UserId { get; set; }
    public string? Username { get; set; }
    public IReadOnlySet<string> Roles { get; set; } = new HashSet<string>();
    public IReadOnlySet<string> Permissions { get; set; } = new HashSet<string>();
    public IReadOnlySet<Guid> AllowedBranchIds { get; set; } = new HashSet<Guid>();

    public bool HasPermission(string permission)
    {
        // Owner or wildcard has all permissions
        if (Roles.Contains("AcademyOwner") || Permissions.Contains("*") || Permissions.Contains(permission))
            return true;

        return false;
    }

    public bool CanAccessBranch(Guid branchId)
    {
        if (AllowedBranchIds.Count == 0 || Roles.Contains("AcademyOwner") || Roles.Contains("AcademyManager"))
            return true; // Unrestricted / Global

        return AllowedBranchIds.Contains(branchId);
    }
}
