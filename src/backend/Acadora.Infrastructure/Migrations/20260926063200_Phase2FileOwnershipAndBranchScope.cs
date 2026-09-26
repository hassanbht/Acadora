using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <summary>
    /// Phase 2 — file ownership, unassigned-student attribution, branch reports.
    /// <list type="bullet">
    /// <item><b>stored_file</b> (new): ownership row per stored file (tenant, owner person, class, branch, visibility,
    /// uploader, soft-delete). Reason: files had tenant isolation only; any user of the tenant could download any file
    /// id. Existing files (uploaded before Phase 2) get no row here: they stay readable only by academy-wide staff with
    /// files.manage, who then record an ownership row (see StorageEndpoints.LoadReadableAsync). No blob is touched.</item>
    /// <item><b>student_profile.HomeBranchId</b> (new, nullable): explicit branch of a student with no enrollment.
    /// Existing data: in tenants with exactly one branch every student without any enrollment gets that branch (the
    /// only branch they could belong to, so nothing that branch staff could see before disappears). Multi-branch
    /// tenants are not guessed: such students go to the unassigned intake queue for staff to assign.</item>
    /// <item><b>BranchManager</b> system role: + reports.finance (branch-scoped revenue/KPIs). Custom roles untouched.</item>
    /// </list>
    /// Rollback: Down() removes reports.finance from BranchManager and drops the new column/table. Dropping discards
    /// ownership rows and home-branch assignments made since Up — pre-Phase-2 code does not use them. If you may roll
    /// forward again, back them up first: <c>pg_dump -t stored_file</c> and
    /// <c>COPY (SELECT "Id","HomeBranchId" FROM student_profile WHERE "HomeBranchId" IS NOT NULL) TO ...</c>.
    /// </summary>
    public partial class Phase2FileOwnershipAndBranchScope : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "HomeBranchId",
                table: "student_profile",
                type: "uuid",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "stored_file",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Category = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    OriginalFileName = table.Column<string>(type: "character varying(260)", maxLength: 260, nullable: false),
                    ContentType = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    SizeBytes = table.Column<long>(type: "bigint", nullable: false),
                    Sha256Hash = table.Column<string>(type: "text", nullable: false),
                    StorageKey = table.Column<string>(type: "character varying(512)", maxLength: 512, nullable: false),
                    OwnerPersonId = table.Column<Guid>(type: "uuid", nullable: true),
                    ClassGroupId = table.Column<Guid>(type: "uuid", nullable: true),
                    BranchId = table.Column<Guid>(type: "uuid", nullable: true),
                    Visibility = table.Column<int>(type: "integer", nullable: false),
                    UploadedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    UploadedByPersonId = table.Column<Guid>(type: "uuid", nullable: true),
                    DeletedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    DeletedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_stored_file", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_student_profile_TenantId_HomeBranchId",
                table: "student_profile",
                columns: new[] { "TenantId", "HomeBranchId" });

            migrationBuilder.CreateIndex(
                name: "IX_stored_file_TenantId_ClassGroupId",
                table: "stored_file",
                columns: new[] { "TenantId", "ClassGroupId" });

            migrationBuilder.CreateIndex(
                name: "IX_stored_file_TenantId_OwnerPersonId",
                table: "stored_file",
                columns: new[] { "TenantId", "OwnerPersonId" });

            migrationBuilder.Sql("""
                UPDATE student_profile sp
                SET "HomeBranchId" = sole.branch_id,
                    "UpdatedAtUtc" = now()
                FROM (
                    SELECT "TenantId" AS tenant_id, (array_agg("Id"))[1] AS branch_id
                    FROM branch
                    WHERE "DeletedAtUtc" IS NULL
                    GROUP BY "TenantId"
                    HAVING count(*) = 1
                ) sole
                WHERE sp."TenantId" = sole.tenant_id
                  AND sp."DeletedAtUtc" IS NULL
                  AND sp."HomeBranchId" IS NULL
                  AND NOT EXISTS (
                      SELECT 1 FROM enrollment e
                      WHERE e."TenantId" = sp."TenantId" AND e."StudentPersonId" = sp."PersonId");

                UPDATE app_role
                SET permissions = array_append(permissions, 'reports.finance'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'BranchManager'
                  AND NOT ('reports.finance' = ANY(permissions));
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE app_role
                SET permissions = array_remove(permissions, 'reports.finance'),
                    "UpdatedAtUtc" = now()
                WHERE "IsSystemRole" AND "Name" = 'BranchManager';
                """);

            migrationBuilder.DropTable(
                name: "stored_file");

            migrationBuilder.DropIndex(
                name: "IX_student_profile_TenantId_HomeBranchId",
                table: "student_profile");

            migrationBuilder.DropColumn(
                name: "HomeBranchId",
                table: "student_profile");
        }
    }
}
