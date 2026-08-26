using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Persistence;

public enum DatabaseQueryIntent
{
    ReadWrite = 1, // تراکنش‌های اصلی و عملیات نوشتن روی Master
    ReadOnly = 2   // گزارشات تحلیلی و کوئری‌های سنگین روی Read-Replica
}

public sealed class TenantReadReplicaRouter
{
    private readonly string _masterConnectionString;
    private readonly string _readReplicaConnectionString;

    public TenantReadReplicaRouter(string masterConnectionString, string? readReplicaConnectionString = null)
    {
        _masterConnectionString = masterConnectionString ?? throw new ArgumentNullException(nameof(masterConnectionString));
        _readReplicaConnectionString = !string.IsNullOrWhiteSpace(readReplicaConnectionString)
            ? readReplicaConnectionString
            : masterConnectionString; // Fallback to master if no replica configured
    }

    public string GetConnectionString(DatabaseQueryIntent intent, Guid tenantId)
    {
        if (tenantId == Guid.Empty)
        {
            // Default master for system-wide initialization
            return _masterConnectionString;
        }

        var baseConnection = intent == DatabaseQueryIntent.ReadOnly
            ? _readReplicaConnectionString
            : _masterConnectionString;

        // Returns tenant connection string (supporting pooled tenant RLS or tenant connection tagging)
        return baseConnection;
    }

    public bool HasDedicatedReplica => _masterConnectionString != _readReplicaConnectionString;
}
