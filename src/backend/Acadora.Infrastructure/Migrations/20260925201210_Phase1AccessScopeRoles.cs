using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <summary>
    /// Phase 1 — Identity &amp; Access Scope (data-only; no schema change). Mirrors the new defaults in
    /// <c>AppRole.CreateDefaultSystemRoles</c> for system roles of existing tenants:
    /// - Student: remove tenant-wide <c>classes.read</c>, <c>sessions.read</c>, <c>attendance.read</c>, <c>finance.read</c>
    ///   (own data is served by <c>/api/v1/me/student/*</c>).
    /// - Guardian: remove tenant-wide <c>students.read</c>, <c>attendance.read</c>, <c>finance.read</c>
    ///   (linked children are served by <c>/api/v1/me/guardian/*</c>).
    /// - AcademyManager, Accountant: add <c>scope.all_branches</c> so they keep today's academy-wide data scope.
    ///   Everyone else holding staff permissions is now limited to explicitly assigned branches.
    /// - Existing-user compatibility: in tenants that have exactly ONE branch, users holding the BranchManager or
    ///   Receptionist system role with no branch assignment are assigned that branch (deterministic; the only
    ///   branch they could have been working in). Multi-branch tenants are NOT guessed: such users stay unassigned
    ///   (fail-closed) and are listed by <c>GET /api/v1/admin/identity-review</c> for the owner to assign.
    /// Custom roles are left untouched (the academy owner decides).
    /// Rollback: Down() restores the previous permission sets. Branch assignments made by Up() are intentionally
    /// kept: code before Phase 1 ignores them, so leaving them is harmless and avoids deleting assignments an
    /// owner may have confirmed or edited afterwards.
    /// </summary>
    public partial class Phase1AccessScopeRoles : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE app_role
                SET permissions = array_remove(array_remove(array_remove(array_remove(permissions,
                        'classes.read'), 'sessions.read'), 'attendance.read'), 'finance.read'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Student';

                UPDATE app_role
                SET permissions = array_remove(array_remove(array_remove(permissions,
                        'students.read'), 'attendance.read'), 'finance.read'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Guardian';

                UPDATE app_role
                SET permissions = array_append(permissions, 'scope.all_branches'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('AcademyManager', 'Accountant')
                  AND NOT ('scope.all_branches' = ANY(permissions));

                UPDATE app_user u
                SET assigned_branch_ids = ARRAY[sole.branch_id],
                    "UpdatedAtUtc" = now()
                FROM (
                    SELECT "TenantId" AS tenant_id, (array_agg("Id"))[1] AS branch_id
                    FROM branch
                    WHERE "DeletedAtUtc" IS NULL
                    GROUP BY "TenantId"
                    HAVING count(*) = 1
                ) sole
                WHERE u."TenantId" = sole.tenant_id
                  AND u."DeletedAtUtc" IS NULL
                  AND (u.assigned_branch_ids IS NULL OR cardinality(u.assigned_branch_ids) = 0)
                  AND EXISTS (
                      SELECT 1 FROM app_role r
                      WHERE r."Id" = ANY(u.role_ids)
                        AND r."TenantId" = u."TenantId"
                        AND r."IsSystemRole"
                        AND r."Name" IN ('BranchManager', 'Receptionist'));
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE app_role
                SET permissions = array_remove(permissions, 'scope.all_branches'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('AcademyManager', 'Accountant');

                UPDATE app_role
                SET permissions = permissions
                        || (SELECT coalesce(array_agg(p), '{}') FROM unnest(ARRAY['students.read', 'attendance.read', 'finance.read']) p
                            WHERE NOT (p = ANY(app_role.permissions))),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Guardian';

                UPDATE app_role
                SET permissions = permissions
                        || (SELECT coalesce(array_agg(p), '{}') FROM unnest(ARRAY['classes.read', 'sessions.read', 'attendance.read', 'finance.read']) p
                            WHERE NOT (p = ANY(app_role.permissions))),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Student';
                """);
        }
    }
}
