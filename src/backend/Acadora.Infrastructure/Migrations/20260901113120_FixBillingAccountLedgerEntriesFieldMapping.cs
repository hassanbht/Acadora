using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class FixBillingAccountLedgerEntriesFieldMapping : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_account_ledger_billing_account_BillingAccountId",
                table: "account_ledger");

            migrationBuilder.CreateTable(
                name: "manual_payment_receipt",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    InvoiceId = table.Column<Guid>(type: "uuid", nullable: false),
                    BillingAccountId = table.Column<Guid>(type: "uuid", nullable: false),
                    StudentPersonId = table.Column<Guid>(type: "uuid", nullable: false),
                    Amount = table.Column<long>(type: "bigint", nullable: false),
                    Method = table.Column<int>(type: "integer", nullable: false),
                    TrackingNumber = table.Column<string>(type: "text", nullable: false),
                    CardLast4Digits = table.Column<string>(type: "text", nullable: true),
                    PaidAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    ReceiptAttachmentPath = table.Column<string>(type: "text", nullable: true),
                    Notes = table.Column<string>(type: "text", nullable: true),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    ReviewedByStaffPersonId = table.Column<Guid>(type: "uuid", nullable: true),
                    ReviewedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    RejectionReason = table.Column<string>(type: "text", nullable: true),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    DeletedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_manual_payment_receipt", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "refund_record",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    InvoiceId = table.Column<Guid>(type: "uuid", nullable: false),
                    BillingAccountId = table.Column<Guid>(type: "uuid", nullable: false),
                    StudentPersonId = table.Column<Guid>(type: "uuid", nullable: false),
                    Amount = table.Column<long>(type: "bigint", nullable: false),
                    Reason = table.Column<string>(type: "text", nullable: false),
                    CorrelationId = table.Column<Guid>(type: "uuid", nullable: false),
                    ApprovedByStaffPersonId = table.Column<Guid>(type: "uuid", nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    DeletedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    IsDeleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_refund_record", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_manual_payment_receipt_TenantId_InvoiceId",
                table: "manual_payment_receipt",
                columns: new[] { "TenantId", "InvoiceId" });

            migrationBuilder.CreateIndex(
                name: "IX_refund_record_TenantId_InvoiceId",
                table: "refund_record",
                columns: new[] { "TenantId", "InvoiceId" });

            migrationBuilder.AddForeignKey(
                name: "FK_account_ledger_billing_account_BillingAccountId",
                table: "account_ledger",
                column: "BillingAccountId",
                principalTable: "billing_account",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_account_ledger_billing_account_BillingAccountId",
                table: "account_ledger");

            migrationBuilder.DropTable(
                name: "manual_payment_receipt");

            migrationBuilder.DropTable(
                name: "refund_record");

            migrationBuilder.AddForeignKey(
                name: "FK_account_ledger_billing_account_BillingAccountId",
                table: "account_ledger",
                column: "BillingAccountId",
                principalTable: "billing_account",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }
    }
}
