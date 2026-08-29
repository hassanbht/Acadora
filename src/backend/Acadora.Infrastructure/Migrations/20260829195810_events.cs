using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Acadora.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class events : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ClassName",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<bool>(
                name: "ConductAccepted",
                table: "digital_contract",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<long>(
                name: "DiscountRials",
                table: "digital_contract",
                type: "bigint",
                nullable: false,
                defaultValue: 0L);

            migrationBuilder.AddColumn<string>(
                name: "FatherName",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<long>(
                name: "FinalPayableRials",
                table: "digital_contract",
                type: "bigint",
                nullable: false,
                defaultValue: 0L);

            migrationBuilder.AddColumn<string>(
                name: "FormAnswersJson",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "HealthAndAllergies",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "HomeAddress",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "LandlinePhone",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "LivingSituation",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "LivingSituationDetails",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "MobilePhone",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "Motivation",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "ParentName",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "PaymentMethod",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "PaymentRefNumber",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "ReferralSources",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<bool>(
                name: "RulesAccepted",
                table: "digital_contract",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "ScheduleDays",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "ScheduleHours",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "Sha256IntegrityHash",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "StaffSignatureBase64",
                table: "digital_contract",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "StudentBirthDateJalali",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "StudentFullName",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "StudentNationalCode",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<string>(
                name: "StudentSignatureBase64",
                table: "digital_contract",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "TeacherName",
                table: "digital_contract",
                type: "text",
                nullable: false,
                defaultValue: "");

            migrationBuilder.AddColumn<long>(
                name: "TuitionFeeRials",
                table: "digital_contract",
                type: "bigint",
                nullable: false,
                defaultValue: 0L);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ClassName",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "ConductAccepted",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "DiscountRials",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "FatherName",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "FinalPayableRials",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "FormAnswersJson",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "HealthAndAllergies",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "HomeAddress",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "LandlinePhone",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "LivingSituation",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "LivingSituationDetails",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "MobilePhone",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "Motivation",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "ParentName",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "PaymentMethod",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "PaymentRefNumber",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "ReferralSources",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "RulesAccepted",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "ScheduleDays",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "ScheduleHours",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "Sha256IntegrityHash",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "StaffSignatureBase64",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "StudentBirthDateJalali",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "StudentFullName",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "StudentNationalCode",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "StudentSignatureBase64",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "TeacherName",
                table: "digital_contract");

            migrationBuilder.DropColumn(
                name: "TuitionFeeRials",
                table: "digital_contract");
        }
    }
}
