using System.Data.Common;
using System.Runtime.CompilerServices;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Acadora.Infrastructure.Persistence;

public sealed class PostgresTenantCommandInterceptor : DbCommandInterceptor, IDbConnectionInterceptor
{
    private readonly ITenantContext _tenantContext;
    private static readonly ConditionalWeakTable<DbTransaction, object> InitializedTransactions = new();
    private static readonly ConditionalWeakTable<DbConnection, string> ConnectionTenantMap = new();

    public PostgresTenantCommandInterceptor(ITenantContext tenantContext)
    {
        _tenantContext = tenantContext;
    }

    public void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
    {
        SetTenantSession(connection);
    }

    public async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
    {
        await SetTenantSessionAsync(connection, cancellationToken);
    }

    private void SetTenantSession(DbConnection connection)
    {
        if (_tenantContext.TenantId == Guid.Empty)
            return;

        var tidStr = _tenantContext.TenantId.ToString();
        if (ConnectionTenantMap.TryGetValue(connection, out var currentTid) && currentTid == tidStr)
            return;

        using var cmd = connection.CreateCommand();
        cmd.CommandText = $"SET app.tenant_id = '{tidStr}';";
        cmd.ExecuteNonQuery();
        ConnectionTenantMap.AddOrUpdate(connection, tidStr);
    }

    private async Task SetTenantSessionAsync(DbConnection connection, CancellationToken cancellationToken)
    {
        if (_tenantContext.TenantId == Guid.Empty)
            return;

        var tidStr = _tenantContext.TenantId.ToString();
        if (ConnectionTenantMap.TryGetValue(connection, out var currentTid) && currentTid == tidStr)
            return;

        await using var cmd = connection.CreateCommand();
        cmd.CommandText = $"SET app.tenant_id = '{tidStr}';";
        await cmd.ExecuteNonQueryAsync(cancellationToken);
        ConnectionTenantMap.AddOrUpdate(connection, tidStr);
    }

    public override InterceptionResult<DbDataReader> ReaderExecuting(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<DbDataReader> result)
    {
        EnsureTenantSession(command);
        return base.ReaderExecuting(command, eventData, result);
    }

    public override async ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<DbDataReader> result,
        CancellationToken cancellationToken = default)
    {
        await EnsureTenantSessionAsync(command, cancellationToken);
        return await base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
    }

    public override InterceptionResult<int> NonQueryExecuting(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<int> result)
    {
        EnsureTenantSession(command);
        return base.NonQueryExecuting(command, eventData, result);
    }

    public override async ValueTask<InterceptionResult<int>> NonQueryExecutingAsync(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        await EnsureTenantSessionAsync(command, cancellationToken);
        return await base.NonQueryExecutingAsync(command, eventData, result, cancellationToken);
    }

    private void EnsureTenantSession(DbCommand command)
    {
        if (_tenantContext.TenantId == Guid.Empty)
            return;

        if (command.CommandText.StartsWith("SET app.tenant_id", StringComparison.OrdinalIgnoreCase))
            return;

        if (command.Transaction != null)
        {
            if (!InitializedTransactions.TryGetValue(command.Transaction, out _))
            {
                using var setCmd = command.Connection!.CreateCommand();
                setCmd.Transaction = command.Transaction;
                setCmd.CommandText = $"SET LOCAL app.tenant_id = '{_tenantContext.TenantId}';";
                setCmd.ExecuteNonQuery();
                InitializedTransactions.Add(command.Transaction, new object());
            }
        }
        else if (command.Connection != null)
        {
            var tidStr = _tenantContext.TenantId.ToString();
            if (!ConnectionTenantMap.TryGetValue(command.Connection, out var currentTid) || currentTid != tidStr)
            {
                using var setCmd = command.Connection.CreateCommand();
                setCmd.CommandText = $"SET app.tenant_id = '{tidStr}';";
                setCmd.ExecuteNonQuery();
                ConnectionTenantMap.AddOrUpdate(command.Connection, tidStr);
            }
        }
    }

    private async Task EnsureTenantSessionAsync(DbCommand command, CancellationToken cancellationToken)
    {
        if (_tenantContext.TenantId == Guid.Empty)
            return;

        if (command.CommandText.StartsWith("SET app.tenant_id", StringComparison.OrdinalIgnoreCase))
            return;

        if (command.Transaction != null)
        {
            if (!InitializedTransactions.TryGetValue(command.Transaction, out _))
            {
                await using var setCmd = command.Connection!.CreateCommand();
                setCmd.Transaction = command.Transaction;
                setCmd.CommandText = $"SET LOCAL app.tenant_id = '{_tenantContext.TenantId}';";
                await setCmd.ExecuteNonQueryAsync(cancellationToken);
                InitializedTransactions.Add(command.Transaction, new object());
            }
        }
        else if (command.Connection != null)
        {
            var tidStr = _tenantContext.TenantId.ToString();
            if (!ConnectionTenantMap.TryGetValue(command.Connection, out var currentTid) || currentTid != tidStr)
            {
                await using var setCmd = command.Connection.CreateCommand();
                setCmd.CommandText = $"SET app.tenant_id = '{tidStr}';";
                await setCmd.ExecuteNonQueryAsync(cancellationToken);
                ConnectionTenantMap.AddOrUpdate(command.Connection, tidStr);
            }
        }
    }
}
