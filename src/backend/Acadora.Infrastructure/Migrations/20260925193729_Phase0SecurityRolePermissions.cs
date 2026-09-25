using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <summary>
    /// Phase 0 security hot-fix (SEC-07, SEC-12, H-16) — data-only migration on system roles of existing tenants,
    /// matching the new defaults in <c>AppRole.CreateDefaultSystemRoles</c>:
    /// - Guardian: remove <c>finance.collect</c> (cashier powers), add <c>finance.pay_online</c>.
    /// - Student: add <c>finance.pay_online</c>.
    /// - AcademyManager / BranchManager / Receptionist: add <c>comms.send</c> and <c>files.manage</c>
    ///   (endpoints that were open to any logged-in user now require them).
    /// Only rows with IsSystemRole = true are touched; custom roles are left to the academy owner.
    /// Rollback: Down() restores the previous permission sets for the same system roles.
    /// </summary>
    public partial class Phase0SecurityRolePermissions : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE app_role
                SET permissions = array_remove(permissions, 'finance.collect'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Guardian' AND 'finance.collect' = ANY(permissions);

                UPDATE app_role
                SET permissions = array_append(permissions, 'finance.pay_online'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('Guardian', 'Student')
                  AND NOT ('finance.pay_online' = ANY(permissions));

                UPDATE app_role
                SET permissions = array_append(permissions, 'comms.send'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('AcademyManager', 'BranchManager', 'Receptionist')
                  AND NOT ('comms.send' = ANY(permissions));

                UPDATE app_role
                SET permissions = array_append(permissions, 'files.manage'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('AcademyManager', 'BranchManager', 'Receptionist')
                  AND NOT ('files.manage' = ANY(permissions));
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE app_role
                SET permissions = array_remove(array_remove(permissions, 'comms.send'), 'files.manage'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('AcademyManager', 'BranchManager', 'Receptionist');

                UPDATE app_role
                SET permissions = array_remove(permissions, 'finance.pay_online'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" IN ('Guardian', 'Student');

                UPDATE app_role
                SET permissions = array_append(permissions, 'finance.collect'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'Guardian' AND NOT ('finance.collect' = ANY(permissions));
                """);
        }
    }
}
