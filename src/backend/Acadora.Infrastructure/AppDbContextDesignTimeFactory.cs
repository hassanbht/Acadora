using Acadora.Infrastructure.Persistence;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace Acadora.Infrastructure;

/// <summary>
/// DesignTime Factory برای ساخت AppDbContext در زمان migration
/// بدون نیاز به startup project واقعی.
/// این کلاس فقط در زمان dotnet-ef commands استفاده می‌شود.
/// </summary>
public sealed class AppDbContextDesignTimeFactory : IDesignTimeDbContextFactory<AppDbContext>
{
    public AppDbContext CreateDbContext(string[] args)
    {
        var connectionString = "Host=localhost;Port=5432;Database=acadora_db;Username=postgres;Password=postgres;";

        var optionsBuilder = new DbContextOptionsBuilder<AppDbContext>();
        optionsBuilder.UseNpgsql(connectionString);

        var tenantContext = new DesignTimeTenantContext();
        var clock = new SystemClock();

        return new AppDbContext(optionsBuilder.Options, tenantContext, clock);
    }
}

/// <summary>
/// TenantContext stub فقط برای Design-Time
/// </summary>
internal sealed class DesignTimeTenantContext : ITenantContext
{
    public bool IsSystemContext => true;
    public bool AllowCrossTenantDbLookup => true;
    public Guid TenantId => Guid.Empty;
    public Guid? PersonId => null;
    public Guid? BranchId => null;
    public Guid? UserId => null;
    public string? Username => null;
    public IReadOnlySet<string> Roles => new HashSet<string>();
    public IReadOnlySet<string> Permissions => new HashSet<string>();
    public IReadOnlySet<Guid> AllowedBranchIds => new HashSet<Guid>();

    public bool HasPermission(string permission) => false;
    public bool CanAccessBranch(Guid branchId) => false;
}
