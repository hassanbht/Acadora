using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <summary>
    /// Phase 3 — Registration, Enrollment &amp; Commercial Flow (docs/registration-domain-decision.md).
    /// <list type="bullet">
    /// <item>New <c>registration</c> table (RLS is applied at startup by DatabaseIsolation.PolicySql like every table
    /// with a TenantId column).</item>
    /// <item><c>invoice.RegistrationId</c> / <c>enrollment.RegistrationId</c>: the commercial trace used for branch revenue
    /// attribution (unique when set → no duplicate invoice or enrollment per registration).</item>
    /// <item><c>UX_enrollment_active_student_class</c>: one live (PendingPayment/Confirmed) enrollment per student and
    /// class. Existing duplicates are NOT modified: if any exist the index is skipped with a NOTICE and must be created
    /// after a human resolves them (see the decision document); the application duplicate check and the class row
    /// lock still apply.</item>
    /// <item><c>invoice_sequence_counter."RowVersion"</c> dropped: a SQL-Server-style rowversion that PostgreSQL never
    /// generates, so the first counter row of a tenant could not be inserted (NOT NULL violation). CurrentValue remains
    /// the concurrency token.</item>
    /// </list>
    /// Rollback: <c>dotnet ef database update Phase2FileOwnershipAndBranchScope</c>. Down drops the registration table
    /// and the two RegistrationId columns — take a pg_dump of <c>registration</c> first if the data must be kept.
    /// </summary>
    public partial class Phase3RegistrationEnrollmentFlow : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "RowVersion",
                table: "invoice_sequence_counter");

            migrationBuilder.AddColumn<Guid>(
                name: "RegistrationId",
                table: "invoice",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "RegistrationId",
                table: "enrollment",
                type: "uuid",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "registration",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    ApplicationNumber = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    StudentPersonId = table.Column<Guid>(type: "uuid", nullable: false),
                    GuardianPersonId = table.Column<Guid>(type: "uuid", nullable: true),
                    Channel = table.Column<int>(type: "integer", nullable: false),
                    InitiatedByUserId = table.Column<Guid>(type: "uuid", nullable: false),
                    BranchId = table.Column<Guid>(type: "uuid", nullable: false),
                    CourseId = table.Column<Guid>(type: "uuid", nullable: false),
                    CourseLevelId = table.Column<Guid>(type: "uuid", nullable: false),
                    CourseOfferingId = table.Column<Guid>(type: "uuid", nullable: true),
                    ClassGroupId = table.Column<Guid>(type: "uuid", nullable: false),
                    TeacherPersonId = table.Column<Guid>(type: "uuid", nullable: true),
                    CourseTitle = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    LevelTitle = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    ClassTitle = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    BasePrice = table.Column<long>(type: "bigint", nullable: false),
                    RegistrationFee = table.Column<long>(type: "bigint", nullable: false),
                    MaterialFee = table.Column<long>(type: "bigint", nullable: false),
                    TotalAmount = table.Column<long>(type: "bigint", nullable: false),
                    DiscountAmount = table.Column<long>(type: "bigint", nullable: false),
                    FinalAmount = table.Column<long>(type: "bigint", nullable: false),
                    DiscountKind = table.Column<int>(type: "integer", nullable: false),
                    CouponId = table.Column<Guid>(type: "uuid", nullable: true),
                    CouponCode = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    DiscountReason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    DiscountAuthorizedByUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    PaymentPlan = table.Column<int>(type: "integer", nullable: false),
                    InstallmentCount = table.Column<int>(type: "integer", nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    InvoiceId = table.Column<Guid>(type: "uuid", nullable: true),
                    EnrollmentId = table.Column<Guid>(type: "uuid", nullable: true),
                    WaitlistEntryId = table.Column<Guid>(type: "uuid", nullable: true),
                    PlacementTestId = table.Column<Guid>(type: "uuid", nullable: true),
                    IdempotencyKey = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    RequestHash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    CustomValuesJson = table.Column<string>(type: "text", nullable: false),
                    SignatureHash = table.Column<string>(type: "text", nullable: true),
                    Notes = table.Column<string>(type: "text", nullable: true),
                    StatusReason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    SubmittedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    ReviewedBy = table.Column<Guid>(type: "uuid", nullable: true),
                    ReviewedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    ApprovedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    CancelledAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    HistoryJson = table.Column<string>(type: "text", nullable: false),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    DeletedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_registration", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_invoice_RegistrationId",
                table: "invoice",
                column: "RegistrationId",
                unique: true,
                filter: "\"RegistrationId\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_enrollment_RegistrationId",
                table: "enrollment",
                column: "RegistrationId",
                unique: true,
                filter: "\"RegistrationId\" IS NOT NULL");

            // Created only when existing data has no duplicate live enrollments (never rewrites data silently).
            migrationBuilder.Sql(@"
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM enrollment
    WHERE ""Status"" IN (1, 2) AND ""DeletedAtUtc"" IS NULL
    GROUP BY ""TenantId"", ""StudentPersonId"", ""ClassGroupId""
    HAVING COUNT(*) > 1)
  THEN
    RAISE NOTICE 'Phase 3: duplicate live enrollments exist; UX_enrollment_active_student_class NOT created. Resolve duplicates and create it manually (docs/registration-domain-decision.md).';
  ELSE
    CREATE UNIQUE INDEX IF NOT EXISTS ""UX_enrollment_active_student_class"" ON enrollment (""TenantId"", ""StudentPersonId"", ""ClassGroupId"")
      WHERE ""Status"" IN (1, 2) AND ""DeletedAtUtc"" IS NULL;
  END IF;
END $$;");

            migrationBuilder.CreateIndex(
                name: "IX_course_waitlist_TenantId_ClassGroupId_Status",
                table: "course_waitlist",
                columns: new[] { "TenantId", "ClassGroupId", "Status" });

            migrationBuilder.CreateIndex(
                name: "IX_registration_InvoiceId",
                table: "registration",
                column: "InvoiceId");

            migrationBuilder.CreateIndex(
                name: "IX_registration_TenantId_ApplicationNumber",
                table: "registration",
                columns: new[] { "TenantId", "ApplicationNumber" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_registration_TenantId_BranchId_CreatedAtUtc",
                table: "registration",
                columns: new[] { "TenantId", "BranchId", "CreatedAtUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_registration_TenantId_ClassGroupId_Status",
                table: "registration",
                columns: new[] { "TenantId", "ClassGroupId", "Status" });

            migrationBuilder.CreateIndex(
                name: "IX_registration_TenantId_IdempotencyKey",
                table: "registration",
                columns: new[] { "TenantId", "IdempotencyKey" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "UX_registration_open_student_class",
                table: "registration",
                columns: new[] { "TenantId", "StudentPersonId", "ClassGroupId" },
                unique: true,
                filter: "\"Status\" IN (1, 2, 3, 7) AND \"DeletedAtUtc\" IS NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "registration");

            migrationBuilder.DropIndex(
                name: "IX_invoice_RegistrationId",
                table: "invoice");

            migrationBuilder.DropIndex(
                name: "IX_enrollment_RegistrationId",
                table: "enrollment");

            migrationBuilder.Sql(@"DROP INDEX IF EXISTS ""UX_enrollment_active_student_class"";");

            migrationBuilder.DropIndex(
                name: "IX_course_waitlist_TenantId_ClassGroupId_Status",
                table: "course_waitlist");

            migrationBuilder.DropColumn(
                name: "RegistrationId",
                table: "invoice");

            migrationBuilder.DropColumn(
                name: "RegistrationId",
                table: "enrollment");

            migrationBuilder.AddColumn<byte[]>(
                name: "RowVersion",
                table: "invoice_sequence_counter",
                type: "bytea",
                rowVersion: true,
                nullable: false,
                defaultValue: new byte[0]);
        }
    }
}
