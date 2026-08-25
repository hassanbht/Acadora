using System.Data.Common;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Acadora.Infrastructure.Persistence;

public sealed class PostgresTenantCommandInterceptor : DbCommandInterceptor
{
    private readonly ITenantContext _tenantContext;

    public PostgresTenantCommandInterceptor(ITenantContext tenantContext)
    {
        _tenantContext = tenantContext;
    }

    public override InterceptionResult<DbDataReader> ReaderExecuting(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<DbDataReader> result)
    {
        ApplyTenantSessionVariable(command);
        return base.ReaderExecuting(command, eventData, result);
    }

    public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<DbDataReader> result,
        CancellationToken cancellationToken = default)
    {
        ApplyTenantSessionVariable(command);
        return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
    }

    public override InterceptionResult<int> NonQueryExecuting(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<int> result)
    {
        ApplyTenantSessionVariable(command);
        return base.NonQueryExecuting(command, eventData, result);
    }

    public override ValueTask<InterceptionResult<int>> NonQueryExecutingAsync(
        DbCommand command,
        CommandEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        ApplyTenantSessionVariable(command);
        return base.NonQueryExecutingAsync(command, eventData, result, cancellationToken);
    }

    private void ApplyTenantSessionVariable(DbCommand command)
    {
        if (_tenantContext.TenantId != Guid.Empty)
        {
            // Set session parameter for Postgres Row-Level Security (RLS)
            var sqlPrefix = $"SET LOCAL app.tenant_id = '{_tenantContext.TenantId}'; ";
            if (!command.CommandText.StartsWith("SET LOCAL app.tenant_id"))
            {
                command.CommandText = sqlPrefix + command.CommandText;
            }
        }
    }
}
