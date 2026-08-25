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
    IReadOnlySet<string> Capabilities { get; }
    bool HasCapability(string capability);
}

public class TenantContext : ITenantContext
{
    public Guid TenantId { get; set; }
    public Guid? BranchId { get; set; }
    public Guid? UserId { get; set; }
    public IReadOnlySet<string> Capabilities { get; set; } = new HashSet<string>();

    public bool HasCapability(string capability) => Capabilities.Contains(capability);
}
