using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>Result of the startup check of the PostgreSQL role the API connects with (Phase 2, P7).</summary>
public sealed class DatabaseIsolationStatus
{
    public bool Checked { get; set; }
    public string? CurrentRole { get; set; }
    /// <summary>True when the app role is SUPERUSER or BYPASSRLS — RLS is then NOT an active defence layer.</summary>
    public bool RoleBypassesRls { get; set; }
    public bool UsesSeparateMigrationRole { get; set; }
}

/// <summary>
/// Phase 2 (P7) — PostgreSQL row-level security as defence in depth (application authorization + IAccessScope stay
/// the primary control; RLS never replaces them).
/// <list type="bullet">
/// <item>The policy (<see cref="PolicySql"/>) admits a row when its TenantId equals <c>app.tenant_id</c>, or when the
/// session is explicitly in system context. An empty/missing tenant matches nothing.</item>
/// <item>The API should connect as a NOSUPERUSER NOBYPASSRLS role (docker-compose: <c>acadora_app</c>); schema
/// migrations run through <c>ConnectionStrings:MigrationConnection</c> (owner role), which also grants the app
/// role DML on all tables. <c>Database:RequireRlsEnforcedRole=true</c> refuses to start with a bypassing role.</item>
/// <item>Anonymous endpoints that must look across tenants declare it with <see cref="AllowCrossTenantLookup{TBuilder}"/>.</item>
/// </list>
/// </summary>
public static class DatabaseIsolation
{
    /// <summary>Idempotent RLS bootstrap for every table with a "TenantId" column (EF names columns in PascalCase).</summary>
    public const string PolicySql = @"
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.columns
           WHERE column_name = 'TenantId' AND table_schema = 'public'
           AND table_name NOT IN ('invoice_sequence_counter', 'tenant')
  LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY;', t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY;', t);
    EXECUTE format('DROP POLICY IF EXISTS tenant_isolation ON %I;', t);
    EXECUTE format($f$CREATE POLICY tenant_isolation ON %I
      USING (""TenantId"" = NULLIF(current_setting('app.tenant_id', true), '')::uuid
             OR current_setting('app.system_context', true) = 'on')
      WITH CHECK (""TenantId"" = NULLIF(current_setting('app.tenant_id', true), '')::uuid
             OR current_setting('app.system_context', true) = 'on');$f$, t);
  END LOOP;
END $$;";

    /// <summary>Grants the (non-owner) application role DML on everything the migration role created.</summary>
    public static string GrantSql(string appRole)
    {
        var role = QuoteIdentifier(appRole);
        return $@"
GRANT USAGE ON SCHEMA public TO {role};
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO {role};
GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO {role};
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO {role};
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO {role};";
    }

    public static async Task<(string Role, bool BypassesRls)> InspectCurrentRoleAsync(DbContext db, CancellationToken ct = default)
    {
        var rows = await db.Database
            .SqlQueryRaw<RoleRow>("SELECT current_user::text AS \"Role\", (rolsuper OR rolbypassrls) AS \"Bypasses\" FROM pg_roles WHERE rolname = current_user")
            .ToListAsync(ct);
        var row = rows.FirstOrDefault();
        return row == null ? ("unknown", true) : (row.Role, row.Bypasses);
    }

    /// <summary>
    /// For a reviewed anonymous endpoint that must look across tenants (e.g. find the tenant of a username at login):
    /// the database session gets <c>app.system_context='on'</c> for this request only. EF query filters are
    /// unaffected; the handler must keep using explicit predicates. Never use on authenticated routes.
    /// </summary>
    public static TBuilder AllowCrossTenantLookup<TBuilder>(this TBuilder builder)
        where TBuilder : IEndpointConventionBuilder =>
        builder.AddEndpointFilter(async (ctx, next) =>
        {
            if (ctx.HttpContext.User.Identity?.IsAuthenticated != true)
                ctx.HttpContext.RequestServices.GetRequiredService<TenantContext>().AllowCrossTenantDbLookup = true;
            return await next(ctx);
        });

    private static string QuoteIdentifier(string identifier) => "\"" + identifier.Replace("\"", "\"\"") + "\"";

    private sealed record RoleRow(string Role, bool Bypasses);
}
