using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class pay : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "Authority",
                table: "payment_transaction",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CardNumberMasked",
                table: "payment_transaction",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PaymentCode",
                table: "payment_transaction",
                type: "text",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "Authority",
                table: "payment_transaction");

            migrationBuilder.DropColumn(
                name: "CardNumberMasked",
                table: "payment_transaction");

            migrationBuilder.DropColumn(
                name: "PaymentCode",
                table: "payment_transaction");
        }
    }
}
