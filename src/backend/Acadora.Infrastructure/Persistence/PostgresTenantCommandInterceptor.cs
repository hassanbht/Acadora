using System.Data.Common;
using System.Runtime.CompilerServices;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Acadora.Infrastructure.Persistence;

/// <summary>
/// Pushes the request's tenant into PostgreSQL session settings so the RLS policies
/// (<c>"TenantId" = NULLIF(current_setting('app.tenant_id', true), '')::uuid OR current_setting('app.system_context', true) = 'on'</c>)
/// can enforce isolation independently of EF query filters.
///
/// Phase 2 (P7):
/// <list type="bullet">
/// <item>Both settings are written on EVERY connection open. Npgsql resets pooled physical connections
/// (DISCARD ALL) when they return to the pool, so the previous "already set for this DbConnection" cache
/// could skip the SET after EF closed and reopened the connection — leaving the session with no tenant.</item>
/// <item>An empty tenant is written as '' (fail-closed: no rows) instead of being skipped, so a reused session can
/// never keep another request's tenant.</item>
/// <item><c>app.system_context = 'on'</c> only for explicit system work (<see cref="ITenantContext.IsSystemContext"/>:
/// background jobs, startup seed) and reviewed anonymous cross-tenant lookups
/// (<see cref="ITenantContext.AllowCrossTenantDbLookup"/>).</item>
/// <item>Values are passed as parameters to <c>set_config</c> (no string interpolation into SQL).</item>
/// </list>
/// </summary>
public sealed class PostgresTenantCommandInterceptor : DbCommandInterceptor, IDbConnectionInterceptor
{
    private readonly ITenantContext _tenantContext;
    private static readonly ConditionalWeakTable<DbTransaction, string> TransactionState = new();
    private static readonly ConditionalWeakTable<DbConnection, string> ConnectionState = new();

    public PostgresTenantCommandInterceptor(ITenantContext tenantContext)
    {
        _tenantContext = tenantContext;
    }

    private string TenantValue => _tenantContext.TenantId == Guid.Empty ? string.Empty : _tenantContext.TenantId.ToString();
    private string SystemValue => _tenantContext.IsSystemContext || _tenantContext.AllowCrossTenantDbLookup ? "on" : "off";
    private string DesiredState => TenantValue + "|" + SystemValue;

    public void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
    {
        using var cmd = CreateSetCommand(connection, null, local: false);
        cmd.ExecuteNonQuery();
        ConnectionState.AddOrUpdate(connection, DesiredState);
    }

    public async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
    {
        await using var cmd = CreateSetCommand(connection, null, local: false);
        await cmd.ExecuteNonQueryAsync(cancellationToken);
        ConnectionState.AddOrUpdate(connection, DesiredState);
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

    public override InterceptionResult<object> ScalarExecuting(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<object> result)
    {
        EnsureTenantSession(command);
        return base.ScalarExecuting(command, eventData, result);
    }

    public override async ValueTask<InterceptionResult<object>> ScalarExecutingAsync(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<object> result,
        CancellationToken cancellationToken = default)
    {
        await EnsureTenantSessionAsync(command, cancellationToken);
        return await base.ScalarExecutingAsync(command, eventData, result, cancellationToken);
    }

    private static bool IsOwnCommand(DbCommand command) =>
        command.CommandText.StartsWith("SELECT set_config('app.tenant_id'", StringComparison.Ordinal) ||
        command.CommandText.StartsWith("SET app.tenant_id", StringComparison.OrdinalIgnoreCase);

    private DbCommand? PrepareSync(DbCommand command)
    {
        if (IsOwnCommand(command) || command.Connection == null)
            return null;

        var desired = DesiredState;
        if (command.Transaction != null)
        {
            // SET LOCAL semantics inside a transaction (EF SaveChanges / explicit transactions).
            if (TransactionState.TryGetValue(command.Transaction, out var txState) && txState == desired)
                return null;
            TransactionState.AddOrUpdate(command.Transaction, desired);
            return CreateSetCommand(command.Connection, command.Transaction, local: true);
        }

        if (ConnectionState.TryGetValue(command.Connection, out var connState) && connState == desired)
            return null;
        ConnectionState.AddOrUpdate(command.Connection, desired);
        return CreateSetCommand(command.Connection, null, local: false);
    }

    private void EnsureTenantSession(DbCommand command)
    {
        using var setCmd = PrepareSync(command);
        setCmd?.ExecuteNonQuery();
    }

    private async Task EnsureTenantSessionAsync(DbCommand command, CancellationToken cancellationToken)
    {
        await using var setCmd = PrepareSync(command);
        if (setCmd != null)
            await setCmd.ExecuteNonQueryAsync(cancellationToken);
    }

    private DbCommand CreateSetCommand(DbConnection connection, DbTransaction? transaction, bool local)
    {
        var cmd = connection.CreateCommand();
        cmd.Transaction = transaction;
        var isLocal = local ? "true" : "false";
        cmd.CommandText = $"SELECT set_config('app.tenant_id', @acadora_tid, {isLocal}), set_config('app.system_context', @acadora_sys, {isLocal});";

        var tid = cmd.CreateParameter();
        tid.ParameterName = "acadora_tid";
        tid.Value = TenantValue;
        cmd.Parameters.Add(tid);

        var sys = cmd.CreateParameter();
        sys.ParameterName = "acadora_sys";
        sys.Value = SystemValue;
        cmd.Parameters.Add(sys);
        return cmd;
    }
}
