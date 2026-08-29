using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class chnageClass : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "DurationHours",
                table: "class_group",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "Syllabus",
                table: "class_group",
                type: "text",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DurationHours",
                table: "class_group");

            migrationBuilder.DropColumn(
                name: "Syllabus",
                table: "class_group");
        }
    }
}
