using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class Phase6ConsolidationAndPaymentConfig : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_attendance_record_class_session_ClassSessionId",
                table: "attendance_record");

            migrationBuilder.DropForeignKey(
                name: "FK_class_session_class_group_ClassGroupId",
                table: "class_session");

            migrationBuilder.DropForeignKey(
                name: "FK_installment_invoice_InvoiceId",
                table: "installment");

            migrationBuilder.DropForeignKey(
                name: "FK_invoice_item_invoice_InvoiceId",
                table: "invoice_item");

            migrationBuilder.CreateTable(
                name: "tenant_payment_config",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Provider = table.Column<string>(type: "text", nullable: false),
                    EncryptedCredentials = table.Column<string>(type: "text", nullable: false),
                    CredentialHint = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    MerchantDisplayName = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    IsSandbox = table.Column<bool>(type: "boolean", nullable: false),
                    ConnectedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    LastVerifiedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    LastError = table.Column<string>(type: "text", nullable: true),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    DeletedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_tenant_payment_config", x => x.Id);
                });

            // Invariant indexes are created only when the existing data already satisfies them (as in Phase 3/4): a
            // duplicate is a data problem for a person to resolve, never something a migration silently deletes. When
            // skipped, the NOTICE says so, the old lookup index stays, and re-running the DO block after cleanup creates it.
            // The migration role runs with app.system_context=on so FORCE RLS does not hide other tenants' duplicates.
            migrationBuilder.Sql("SELECT set_config('app.system_context', 'on', true);");
            migrationBuilder.Sql(ConditionalUniqueIndex("UX_payment_transaction_gateway_code", "payment_transaction",
                "\"PaymentCode\", \"GatewayProvider\"", "\"PaymentCode\" IS NOT NULL", replaces: null));
            migrationBuilder.Sql(ConditionalUniqueIndex("UX_installment_invoice_number", "installment",
                "\"TenantId\", \"InvoiceId\", \"InstallmentNumber\"", "\"DeletedAtUtc\" IS NULL",
                replaces: "IX_installment_TenantId_InvoiceId_InstallmentNumber"));
            migrationBuilder.Sql(ConditionalUniqueIndex("UX_attendance_record_session_student", "attendance_record",
                "\"TenantId\", \"ClassSessionId\", \"StudentPersonId\"", "\"DeletedAtUtc\" IS NULL",
                replaces: "IX_attendance_record_TenantId_ClassSessionId_StudentPersonId"));

            migrationBuilder.CreateIndex(
                name: "IX_tenant_payment_config_TenantId_Provider",
                table: "tenant_payment_config",
                columns: new[] { "TenantId", "Provider" },
                unique: true,
                filter: "\"DeletedAtUtc\" IS NULL");

            migrationBuilder.AddForeignKey(
                name: "FK_attendance_record_class_session_ClassSessionId",
                table: "attendance_record",
                column: "ClassSessionId",
                principalTable: "class_session",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_class_session_class_group_ClassGroupId",
                table: "class_session",
                column: "ClassGroupId",
                principalTable: "class_group",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_installment_invoice_InvoiceId",
                table: "installment",
                column: "InvoiceId",
                principalTable: "invoice",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_invoice_item_invoice_InvoiceId",
                table: "invoice_item",
                column: "InvoiceId",
                principalTable: "invoice",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_attendance_record_class_session_ClassSessionId",
                table: "attendance_record");

            migrationBuilder.DropForeignKey(
                name: "FK_class_session_class_group_ClassGroupId",
                table: "class_session");

            migrationBuilder.DropForeignKey(
                name: "FK_installment_invoice_InvoiceId",
                table: "installment");

            migrationBuilder.DropForeignKey(
                name: "FK_invoice_item_invoice_InvoiceId",
                table: "invoice_item");

            migrationBuilder.DropTable(
                name: "tenant_payment_config");

            migrationBuilder.Sql("DROP INDEX IF EXISTS \"UX_payment_transaction_gateway_code\";");
            migrationBuilder.Sql("DROP INDEX IF EXISTS \"UX_installment_invoice_number\";");
            migrationBuilder.Sql("DROP INDEX IF EXISTS \"UX_attendance_record_session_student\";");
            migrationBuilder.Sql("CREATE INDEX IF NOT EXISTS \"IX_installment_TenantId_InvoiceId_InstallmentNumber\" ON installment (\"TenantId\", \"InvoiceId\", \"InstallmentNumber\");");
            migrationBuilder.Sql("CREATE INDEX IF NOT EXISTS \"IX_attendance_record_TenantId_ClassSessionId_StudentPersonId\" ON attendance_record (\"TenantId\", \"ClassSessionId\", \"StudentPersonId\");");

            migrationBuilder.AddForeignKey(
                name: "FK_attendance_record_class_session_ClassSessionId",
                table: "attendance_record",
                column: "ClassSessionId",
                principalTable: "class_session",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_class_session_class_group_ClassGroupId",
                table: "class_session",
                column: "ClassGroupId",
                principalTable: "class_group",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_installment_invoice_InvoiceId",
                table: "installment",
                column: "InvoiceId",
                principalTable: "invoice",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_invoice_item_invoice_InvoiceId",
                table: "invoice_item",
                column: "InvoiceId",
                principalTable: "invoice",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }
    
        /// <summary>
        /// CREATE UNIQUE INDEX only when no duplicate (non-null / live) key exists; then drops the non-unique index it
        /// supersedes. Otherwise RAISE NOTICE and keep the existing lookup index.
        /// </summary>
        private static string ConditionalUniqueIndex(string name, string table, string columns, string filter, string replaces) => $@"
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM {table} WHERE {filter} GROUP BY {columns} HAVING COUNT(*) > 1) THEN
    RAISE NOTICE 'Phase6: {name} not created — duplicate rows exist in {table}; resolve them and re-run this block.';
  ELSE
    CREATE UNIQUE INDEX IF NOT EXISTS ""{name}"" ON {table} ({columns}) WHERE {filter};
    {(replaces == null ? "" : $"DROP INDEX IF EXISTS \"{replaces}\";")}
  END IF;
END $$;";
    }
}
