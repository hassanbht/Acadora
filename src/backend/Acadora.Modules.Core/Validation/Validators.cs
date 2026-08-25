using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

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
