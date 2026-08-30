using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

// --- Phase 0 & 1 DTOs ---
public sealed record CreateTenantDto(
    string Name,
    string Slug,
    string? DisplayName,
    string? ContactPhone,
    string? ContactEmail,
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

public sealed record CreateRoomDto(
    string Name,
    string Code,
    int Capacity,
    RoomType Type);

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

public sealed record CreateTeacherDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? Email,
    string? Bio,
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
    bool HasFinancialAccess = true);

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
        RuleFor(x => x.ContactEmail).EmailAddress().When(x => !string.IsNullOrEmpty(x.ContactEmail)).WithMessage("فرمت ایمیل نامعتبر است");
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

public sealed class CreateRoomValidator : AbstractValidator<CreateRoomDto>
{
    public CreateRoomValidator()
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
