using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <summary>
    /// Phase 4 — registration completion, B2C &amp; financial integrity (docs/registration-domain-decision.md §16–§24):
    /// refund accounting (invoice.RefundedAmount, refund_record idempotency/payment link), payment attempt metadata,
    /// registration payer/discount snapshot/contract link, versioned registration contracts, tenant_sequence +
    /// student_profile.StudentNumber (backfilled), referral code uniqueness (conditional). Rollback: Down (drops the new
    /// columns — Student Numbers and refund metadata are lost; take a pg_dump of refund_record/student_profile first).
    /// </summary>
    public partial class Phase4RegistrationCompletion : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "StudentNumber",
                table: "student_profile",
                type: "character varying(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "ContractId",
                table: "registration",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "DiscountPercent",
                table: "registration",
                type: "numeric(5,2)",
                precision: 5,
                scale: 2,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "DiscountSource",
                table: "registration",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "PayerPersonId",
                table: "registration",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "CreatedByUserId",
                table: "refund_record",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "IdempotencyKey",
                table: "refund_record",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "PaymentTransactionId",
                table: "refund_record",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "RequestHash",
                table: "refund_record",
                type: "character varying(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "FailureReason",
                table: "payment_transaction",
                type: "character varying(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "GatewayCallbackAtUtc",
                table: "payment_transaction",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<long>(
                name: "RefundedAmount",
                table: "invoice",
                type: "bigint",
                nullable: false,
                defaultValue: 0L);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeclinedAtUtc",
                table: "digital_enrollment_contract",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "RegistrationId",
                table: "digital_enrollment_contract",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "SignedByUserId",
                table: "digital_enrollment_contract",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "SignerPersonId",
                table: "digital_enrollment_contract",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "Status",
                table: "digital_enrollment_contract",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "StatusReason",
                table: "digital_enrollment_contract",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "TemplateKey",
                table: "digital_enrollment_contract",
                type: "character varying(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "TemplateVersion",
                table: "digital_enrollment_contract",
                type: "integer",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "tenant_sequence",
                columns: table => new
                {
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    CurrentValue = table.Column<long>(type: "bigint", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_tenant_sequence", x => new { x.TenantId, x.Name });
                });

            migrationBuilder.CreateIndex(
                name: "IX_student_profile_TenantId_StudentNumber",
                table: "student_profile",
                columns: new[] { "TenantId", "StudentNumber" },
                unique: true,
                filter: "\"StudentNumber\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_registration_TenantId_PayerPersonId",
                table: "registration",
                columns: new[] { "TenantId", "PayerPersonId" });

            migrationBuilder.CreateIndex(
                name: "UX_registration_referral_once_per_student",
                table: "registration",
                columns: new[] { "TenantId", "StudentPersonId" },
                unique: true,
                filter: "\"DiscountKind\" = 4 AND \"Status\" NOT IN (5, 6) AND \"DeletedAtUtc\" IS NULL");

            migrationBuilder.CreateIndex(
                name: "IX_refund_record_PaymentTransactionId",
                table: "refund_record",
                column: "PaymentTransactionId");

            migrationBuilder.CreateIndex(
                name: "IX_refund_record_TenantId_IdempotencyKey",
                table: "refund_record",
                columns: new[] { "TenantId", "IdempotencyKey" },
                unique: true,
                filter: "\"IdempotencyKey\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_payment_transaction_PaymentCode",
                table: "payment_transaction",
                column: "PaymentCode");

            migrationBuilder.CreateIndex(
                name: "IX_digital_enrollment_contract_RegistrationId",
                table: "digital_enrollment_contract",
                column: "RegistrationId",
                unique: true,
                filter: "\"RegistrationId\" IS NOT NULL");

            // Data steps run with the RLS system context of this migration transaction only (FORCE RLS applies to the
            // table owner too; without it the backfill would silently touch no rows).
            migrationBuilder.Sql("SELECT set_config('app.system_context', 'on', true);");

            // Student Number backfill: existing profiles get S-000001… per tenant in creation order (soft-deleted rows
            // included, so numbers stay unique), and the tenant sequence continues after the highest number.
            migrationBuilder.Sql(@"
WITH numbered AS (
    SELECT ""Id"", ROW_NUMBER() OVER (PARTITION BY ""TenantId"" ORDER BY ""CreatedAtUtc"", ""Id"") AS rn
    FROM student_profile WHERE ""StudentNumber"" IS NULL)
UPDATE student_profile sp SET ""StudentNumber"" = 'S-' || lpad(n.rn::text, 6, '0')
FROM numbered n WHERE sp.""Id"" = n.""Id"";
INSERT INTO tenant_sequence (""TenantId"", ""Name"", ""CurrentValue"")
SELECT ""TenantId"", 'student_number', count(*) FROM student_profile GROUP BY ""TenantId""
ON CONFLICT (""TenantId"", ""Name"") DO UPDATE SET ""CurrentValue"" = GREATEST(tenant_sequence.""CurrentValue"", EXCLUDED.""CurrentValue"");");

            // Referral codes: unique per tenant (as db/schema.sql always declared) — created only when existing data is
            // clean; otherwise skipped with a NOTICE (see docs/registration-domain-decision.md §24 for the cleanup query).
            migrationBuilder.Sql(@"
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM referral_code GROUP BY ""TenantId"", ""Code"" HAVING count(*) > 1) THEN
    RAISE NOTICE 'IX_referral_code_TenantId_Code skipped: duplicate referral codes exist';
  ELSE
    CREATE UNIQUE INDEX IF NOT EXISTS ""IX_referral_code_TenantId_Code"" ON referral_code (""TenantId"", ""Code"");
  END IF;
END $$;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "tenant_sequence");

            migrationBuilder.DropIndex(
                name: "IX_student_profile_TenantId_StudentNumber",
                table: "student_profile");

            migrationBuilder.DropIndex(
                name: "IX_registration_TenantId_PayerPersonId",
                table: "registration");

            migrationBuilder.DropIndex(
                name: "UX_registration_referral_once_per_student",
                table: "registration");

            migrationBuilder.DropIndex(
                name: "IX_refund_record_PaymentTransactionId",
                table: "refund_record");

            migrationBuilder.DropIndex(
                name: "IX_refund_record_TenantId_IdempotencyKey",
                table: "refund_record");

            migrationBuilder.Sql("DROP INDEX IF EXISTS \"IX_referral_code_TenantId_Code\";");

            migrationBuilder.DropIndex(
                name: "IX_payment_transaction_PaymentCode",
                table: "payment_transaction");

            migrationBuilder.DropIndex(
                name: "IX_digital_enrollment_contract_RegistrationId",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "StudentNumber",
                table: "student_profile");

            migrationBuilder.DropColumn(
                name: "ContractId",
                table: "registration");

            migrationBuilder.DropColumn(
                name: "DiscountPercent",
                table: "registration");

            migrationBuilder.DropColumn(
                name: "DiscountSource",
                table: "registration");

            migrationBuilder.DropColumn(
                name: "PayerPersonId",
                table: "registration");

            migrationBuilder.DropColumn(
                name: "CreatedByUserId",
                table: "refund_record");

            migrationBuilder.DropColumn(
                name: "IdempotencyKey",
                table: "refund_record");

            migrationBuilder.DropColumn(
                name: "PaymentTransactionId",
                table: "refund_record");

            migrationBuilder.DropColumn(
                name: "RequestHash",
                table: "refund_record");

            migrationBuilder.DropColumn(
                name: "FailureReason",
                table: "payment_transaction");

            migrationBuilder.DropColumn(
                name: "GatewayCallbackAtUtc",
                table: "payment_transaction");

            migrationBuilder.DropColumn(
                name: "RefundedAmount",
                table: "invoice");

            migrationBuilder.DropColumn(
                name: "DeclinedAtUtc",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "RegistrationId",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "SignedByUserId",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "SignerPersonId",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "Status",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "StatusReason",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "TemplateKey",
                table: "digital_enrollment_contract");

            migrationBuilder.DropColumn(
                name: "TemplateVersion",
                table: "digital_enrollment_contract");
        }
    }
}
