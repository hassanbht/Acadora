using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class FixSchedulePatternMapping : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_class_schedule_pattern_class_group_ClassGroupId",
                table: "class_schedule_pattern");

            migrationBuilder.AddForeignKey(
                name: "FK_class_schedule_pattern_class_group_ClassGroupId",
                table: "class_schedule_pattern",
                column: "ClassGroupId",
                principalTable: "class_group",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_class_schedule_pattern_class_group_ClassGroupId",
                table: "class_schedule_pattern");

            migrationBuilder.AddForeignKey(
                name: "FK_class_schedule_pattern_class_group_ClassGroupId",
                table: "class_schedule_pattern",
                column: "ClassGroupId",
                principalTable: "class_group",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }
    }
}
