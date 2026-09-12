using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Acadora.Modules.Core.Domain;
using FluentValidation;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Acadora.Modules.Core.Validation;

// --- Phase 0 & 1 DTOs ---
public sealed record CreateTenantDto(
    string Name,
    string Slug,
    string OwnerFullName,
    string OwnerMobile,
    string? DisplayName,
    string? ContactPhone,
    string? ContactEmail,
    string? OwnerEmail,
    string? Address);

public sealed record UpdateTenantProfileDto(
    string Name,
    string DisplayName,
    string? ContactPhone,
    string? ContactEmail,
    string? Address,
    string? LogoUrl);

public sealed record CreateBranchDto(
    string Name,
    string Code,
    string? Address,
    string? Phone,
    string? Email,
    Guid? ManagerPersonId);

public sealed record UpdateBranchDto(
    string Name,
    string Code,
    string? Address,
    string? Phone,
    string? Email,
    Guid? ManagerPersonId);

public sealed record BranchDto(
    Guid Id,
    string Name,
    string Code,
    string? Address,
    bool IsActive);

public sealed record CreateRoomDto(
    string Name,
    string Code,
    int Capacity,
    RoomType Type);

public sealed record UpdateRoomDto(
    string Name,
    string Code,
    int Capacity,
    RoomType Type);

public sealed record RoomDto(
    Guid Id,
    Guid BranchId,
    string Name,
    string Code,
    int Capacity,
    RoomType Type,
    bool IsActive);

public sealed record CreateUserDto(
    Guid PersonId,
    string Username,
    string Password,
    string? Email,
    List<Guid>? RoleIds,
    List<Guid>? AssignedBranchIds);

public sealed record CreateRoleDto(
    string Name,
    string DisplayName,
    string? Description,
    List<string>? Permissions);

// --- Phase 2: People DTOs ---
public sealed record CreateStudentDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? NationalCode,
    DateTime? BirthDateUtc,
    string? Email,
    string? Address,
    string? EmergencyContactName,
    string? EmergencyContactPhone,
    string? EmergencyContactRelationship,
    MediaConsentScope MediaConsent = MediaConsentScope.None,
    string? SchoolName = null,
    string? GradeLevel = null,
    string? Allergies = null,
    string? SpecialNeeds = null,
    string? Notes = null);

public sealed record UpdateStudentDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? NationalCode,
    DateTime? BirthDateUtc,
    string? Email,
    string? Address,
    string? EmergencyContactName,
    string? EmergencyContactPhone,
    string? EmergencyContactRelationship,
    MediaConsentScope MediaConsent,
    string? SchoolName,
    string? GradeLevel,
    string? Allergies,
    string? SpecialNeeds,
    string? Notes);

public sealed record TransitionStudentStatusDto(
    StudentStatus TargetStatus,
    string? Reason);

public sealed class SingleOrListStringJsonConverter : JsonConverter<List<string>?>
{
    public override List<string>? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
    {
        if (reader.TokenType == JsonTokenType.Null)
            return null;

        if (reader.TokenType == JsonTokenType.String)
        {
            var str = reader.GetString();
            if (string.IsNullOrWhiteSpace(str))
                return new List<string>();

            return str.Split(new[] { ',', '،', ';' }, StringSplitOptions.RemoveEmptyEntries)
                      .Select(s => s.Trim())
                      .Where(s => !string.IsNullOrEmpty(s))
                      .ToList();
        }

        if (reader.TokenType == JsonTokenType.StartArray)
        {
            var list = new List<string>();
            while (reader.Read())
            {
                if (reader.TokenType == JsonTokenType.EndArray)
                    break;
                if (reader.TokenType == JsonTokenType.String)
                {
                    var val = reader.GetString();
                    if (!string.IsNullOrWhiteSpace(val))
                        list.Add(val.Trim());
                }
            }
            return list;
        }

        return null;
    }

    public override void Write(Utf8JsonWriter writer, List<string>? value, JsonSerializerOptions options)
    {
        if (value == null)
        {
            writer.WriteNullValue();
            return;
        }
        writer.WriteStartArray();
        foreach (var item in value)
        {
            writer.WriteStringValue(item);
        }
        writer.WriteEndArray();
    }
}

public sealed record CreateTeacherDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? Email,
    string? Bio,
    [property: JsonConverter(typeof(SingleOrListStringJsonConverter))]
    List<string>? Skills,
    List<Guid>? AssignedBranchIds,
    string? ContractNumber,
    DateTime? ContractStartUtc,
    DateTime? ContractEndUtc,
    TeacherPaymentModel PaymentModel = TeacherPaymentModel.PerSession,
    long BaseSalaryRials = 0,
    long PerSessionRateRials = 0,
    decimal RevenueSharePercentage = 0.0m);

public sealed record CreateStaffDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? Email,
    StaffRoleType RoleType,
    string? JobTitle,
    List<Guid>? AssignedBranchIds);

public sealed record CreateGuardianDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? Email,
    string? NationalCode);

public sealed record LinkGuardianStudentDto(
    Guid GuardianPersonId,
    Guid StudentPersonId,
    string Relationship = "Parent",
    bool IsPrimaryContact = true,
    bool CanPickup = true,
    bool HasFinancialAccess = true,
    bool HasEducationalAccess = true,
    bool IsEmergencyContact = true,
    bool CanConsentMedia = true,
    int PriorityOrder = 1,
    string? Notes = null);

public sealed record UpdateGuardianStudentLinkDto(
    string Relationship = "Parent",
    bool IsPrimaryContact = true,
    bool CanPickup = true,
    bool HasFinancialAccess = true,
    bool HasEducationalAccess = true,
    bool IsEmergencyContact = true,
    bool CanConsentMedia = true,
    int PriorityOrder = 1,
    string? Notes = null);

public sealed record AddStudentTimelineActivityDto(
    StudentActivityType ActivityType,
    string Title,
    string? Description = null,
    string? MetadataJson = null,
    DateTime? OccurredAtUtc = null);

public sealed record CheckStudentDuplicateDto(
    string FirstName,
    string LastName,
    string? NationalCode = null,
    string? Mobile = null,
    Guid? ExcludePersonId = null);

public sealed record CreateCustomFieldDefinitionDto(
    string EntityType,
    string FieldKey,
    string LabelFa,
    string? LabelEn = null,
    CustomFieldDataType DataType = CustomFieldDataType.Text,
    bool IsRequired = false,
    string? OptionsJson = null,
    string? DefaultValue = null,
    int DisplayOrder = 0,
    bool IsActive = true);

public sealed record UpdateCustomFieldDefinitionDto(
    string LabelFa,
    string? LabelEn = null,
    bool IsRequired = false,
    string? OptionsJson = null,
    string? DefaultValue = null,
    int DisplayOrder = 0,
    bool IsActive = true);

public sealed record CustomFieldValueItemDto(
    Guid DefinitionId,
    string ValueText);

public sealed record SetCustomFieldValuesDto(
    List<CustomFieldValueItemDto> Values);

public sealed record UpdateMediaConsentDto(
    MediaConsentScope ConsentScope);

public sealed record UpdateMedicalEmergencyDto(
    MedicalInfo? MedicalInfo,
    EmergencyContactInfo? EmergencyContact,
    string? SchoolName,
    string? GradeLevel,
    string? Notes);

public sealed record UpdateTeacherContractDto(
    TeacherPaymentModel PaymentModel,
    long BaseSalaryRials,
    long PerSessionRateRials,
    decimal RevenueSharePercentage,
    string? ContractNumber,
    DateTime? ContractStartUtc,
    DateTime? ContractEndUtc);

public sealed record SetTeacherStatusDto(
    TeacherStatus Status);

public sealed record SetTeacherSkillsDto(
    List<string> Skills);

public sealed record SetAssignedBranchesDto(
    List<Guid> BranchIds);

public sealed record SetStaffStatusDto(
    bool IsActive);

public sealed record CreatePickupAuthorizationDto(
    string AuthorizedPersonName,
    string Relationship,
    string? Phone,
    string? NationalCode,
    string? PhotoUrl,
    DateTime? ValidFromUtc,
    DateTime? ValidUntilUtc,
    string? Notes);

public sealed record RecordChildPickupDto(
    string PickedUpByPersonName,
    Guid? PickupAuthorizationId,
    string? Notes);

// --- Phase 0 & 1 Validators ---
public sealed class CreateTenantValidator : AbstractValidator<CreateTenantDto>
{
    public CreateTenantValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام آموزشگاه الزامی است").MaximumLength(128);
        RuleFor(x => x.Slug).NotEmpty().WithMessage("شناسه یکتا (slug) الزامی است").MaximumLength(64).Matches("^[a-z0-9-]+$").WithMessage("اسلاگ فقط می‌تواند شامل حروف کوچک انگلیسی، اعداد و خط تیره باشد");
        RuleFor(x => x.OwnerFullName).NotEmpty().WithMessage("نام و نام‌خانوادگی مالک آموزشگاه الزامی است").MaximumLength(128);
        RuleFor(x => x.OwnerMobile).NotEmpty().WithMessage("شماره موبایل مالک آموزشگاه الزامی است");
        RuleFor(x => x.ContactEmail).EmailAddress().When(x => !string.IsNullOrEmpty(x.ContactEmail)).WithMessage("فرمت ایمیل نامعتبر است");
        RuleFor(x => x.OwnerEmail).EmailAddress().When(x => !string.IsNullOrEmpty(x.OwnerEmail)).WithMessage("فرمت ایمیل مالک نامعتبر است");
    }
}

public sealed class CreateBranchValidator : AbstractValidator<CreateBranchDto>
{
    public CreateBranchValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام شعبه الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد شعبه الزامی است").MaximumLength(32);
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrEmpty(x.Email)).WithMessage("فرمت ایمیل نامعتبر است");
    }
}

public sealed class UpdateBranchValidator : AbstractValidator<UpdateBranchDto>
{
    public UpdateBranchValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام شعبه الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد شعبه الزامی است").MaximumLength(32);
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrEmpty(x.Email)).WithMessage("فرمت ایمیل نامعتبر است");
    }
}

public sealed class CreateRoomValidator : AbstractValidator<CreateRoomDto>
{
    public CreateRoomValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام اتاق الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد اتاق الزامی است").MaximumLength(32);
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت اتاق باید بزرگتر از صفر باشد");
    }
}

public sealed class UpdateRoomValidator : AbstractValidator<UpdateRoomDto>
{
    public UpdateRoomValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام اتاق الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد اتاق الزامی است").MaximumLength(32);
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت اتاق باید بزرگتر از صفر باشد");
    }
}

public sealed class CreateUserValidator : AbstractValidator<CreateUserDto>
{
    public CreateUserValidator()
    {
        RuleFor(x => x.PersonId).NotEmpty().WithMessage("شناسه شخص الزامی است");
        RuleFor(x => x.Username).NotEmpty().WithMessage("نام کاربری الزامی است").MinimumLength(3).MaximumLength(64);
        RuleFor(x => x.Password).NotEmpty().WithMessage("رمز عبور الزامی است").MinimumLength(6).WithMessage("رمز عبور باید حداقل ۶ کاراکتر باشد");
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrEmpty(x.Email)).WithMessage("فرمت ایمیل نامعتبر است");
    }
}

public sealed class CreateRoleValidator : AbstractValidator<CreateRoleDto>
{
    public CreateRoleValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام سیستمی نقش الزامی است").MaximumLength(64);
        RuleFor(x => x.DisplayName).NotEmpty().WithMessage("عنوان نمایشی نقش الزامی است").MaximumLength(128);
    }
}

// --- Phase 2 Validators ---
public sealed class CreateStudentValidator : AbstractValidator<CreateStudentDto>
{
    public CreateStudentValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام هنرجو الزامی است").MaximumLength(64);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی هنرجو الزامی است").MaximumLength(64);
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrEmpty(x.Email)).WithMessage("فرمت ایمیل نامعتبر است");
        RuleFor(x => x.Mobile).Must(m => PhoneNumber.Create(m).IsSuccess).When(x => !string.IsNullOrWhiteSpace(x.Mobile)).WithMessage("شماره همراه هنرجو نامعتبر است");
        RuleFor(x => x.NationalCode).Must(nc => IranIdentityValidators.IsValidNationalCode(nc)).When(x => !string.IsNullOrWhiteSpace(x.NationalCode)).WithMessage("کد ملی هنرجو نامعتبر است");
    }
}

public sealed class CreateTeacherValidator : AbstractValidator<CreateTeacherDto>
{
    public CreateTeacherValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام استاد الزامی است").MaximumLength(64);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی استاد الزامی است").MaximumLength(64);
        RuleFor(x => x.Mobile).Must(m => PhoneNumber.Create(m).IsSuccess).When(x => !string.IsNullOrWhiteSpace(x.Mobile)).WithMessage("شماره همراه استاد نامعتبر است");
        RuleFor(x => x.RevenueSharePercentage).InclusiveBetween(0.0m, 1.0m).WithMessage("درصد سهم از درآمد باید بین ۰ تا ۱ (۰ تا ۱۰۰٪) باشد");
        RuleFor(x => x.BaseSalaryRials).GreaterThanOrEqualTo(0).WithMessage("حقوق پایه نمی‌تواند منفی باشد");
        RuleFor(x => x.PerSessionRateRials).GreaterThanOrEqualTo(0).WithMessage("نرخ جلسه نمی‌تواند منفی باشد");
    }
}

public sealed class CreateGuardianValidator : AbstractValidator<CreateGuardianDto>
{
    public CreateGuardianValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام ولی الزامی است").MaximumLength(64);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی ولی الزامی است").MaximumLength(64);
        RuleFor(x => x.Mobile).Must(m => PhoneNumber.Create(m).IsSuccess).When(x => !string.IsNullOrWhiteSpace(x.Mobile)).WithMessage("شماره همراه ولی نامعتبر است");
        RuleFor(x => x.NationalCode).Must(nc => IranIdentityValidators.IsValidNationalCode(nc)).When(x => !string.IsNullOrWhiteSpace(x.NationalCode)).WithMessage("کد ملی ولی نامعتبر است");
    }
}

public sealed class CreateStaffValidator : AbstractValidator<CreateStaffDto>
{
    public CreateStaffValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام پرسنل الزامی است").MaximumLength(64);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی پرسنل الزامی است").MaximumLength(64);
        RuleFor(x => x.Mobile).Must(m => PhoneNumber.Create(m).IsSuccess).When(x => !string.IsNullOrWhiteSpace(x.Mobile)).WithMessage("شماره همراه پرسنل نامعتبر است");
    }
}

public sealed class CreatePickupAuthorizationValidator : AbstractValidator<CreatePickupAuthorizationDto>
{
    public CreatePickupAuthorizationValidator()
    {
        RuleFor(x => x.AuthorizedPersonName).NotEmpty().WithMessage("نام فرد مجاز الزامی است").MaximumLength(128);
        RuleFor(x => x.Relationship).NotEmpty().WithMessage("نسبت فرد با کودک الزامی است").MaximumLength(64);
        RuleFor(x => x.Phone).Must(m => PhoneNumber.Create(m).IsSuccess).When(x => !string.IsNullOrWhiteSpace(x.Phone)).WithMessage("شماره همراه فرد مجاز نامعتبر است");
        RuleFor(x => x.NationalCode).Must(nc => IranIdentityValidators.IsValidNationalCode(nc)).When(x => !string.IsNullOrWhiteSpace(x.NationalCode)).WithMessage("کد ملی فرد مجاز نامعتبر است");
    }
}

public sealed class LinkGuardianStudentValidator : AbstractValidator<LinkGuardianStudentDto>
{
    public LinkGuardianStudentValidator()
    {
        RuleFor(x => x.GuardianPersonId).NotEmpty().WithMessage("شناسه ولی الزامی است");
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.Relationship).NotEmpty().WithMessage("نسبت با هنرجو الزامی است").MaximumLength(64);
    }
}

public sealed class UpdateGuardianStudentLinkValidator : AbstractValidator<UpdateGuardianStudentLinkDto>
{
    public UpdateGuardianStudentLinkValidator()
    {
        RuleFor(x => x.Relationship).NotEmpty().WithMessage("نسبت با هنرجو الزامی است").MaximumLength(64);
    }
}

public sealed class AddStudentTimelineActivityValidator : AbstractValidator<AddStudentTimelineActivityDto>
{
    public AddStudentTimelineActivityValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان فعالیت الزامی است").MaximumLength(256);
    }
}

public sealed class CheckStudentDuplicateValidator : AbstractValidator<CheckStudentDuplicateDto>
{
    public CheckStudentDuplicateValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام الزامی است").MaximumLength(64);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی الزامی است").MaximumLength(64);
    }
}

public sealed class CreateCustomFieldDefinitionValidator : AbstractValidator<CreateCustomFieldDefinitionDto>
{
    public CreateCustomFieldDefinitionValidator()
    {
        RuleFor(x => x.EntityType).NotEmpty().WithMessage("نوع موجودیت الزامی است").MaximumLength(64);
        RuleFor(x => x.FieldKey).NotEmpty().WithMessage("شناسه کلید فیلد الزامی است").MaximumLength(64);
        RuleFor(x => x.LabelFa).NotEmpty().WithMessage("عنوان فارسی الزامی است").MaximumLength(128);
    }
}

public sealed class UpdateCustomFieldDefinitionValidator : AbstractValidator<UpdateCustomFieldDefinitionDto>
{
    public UpdateCustomFieldDefinitionValidator()
    {
        RuleFor(x => x.LabelFa).NotEmpty().WithMessage("عنوان فارسی الزامی است").MaximumLength(128);
    }
}

public sealed class SetCustomFieldValuesValidator : AbstractValidator<SetCustomFieldValuesDto>
{
    public SetCustomFieldValuesValidator()
    {
        RuleFor(x => x.Values).NotNull().WithMessage("فهرست مقادیر نمی‌تواند خالی باشد");
    }
}
