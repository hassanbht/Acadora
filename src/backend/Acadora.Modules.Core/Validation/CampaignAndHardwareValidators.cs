using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record CreateCampaignLandingRequestDto(
    string Slug,
    string Title,
    Guid CourseId,
    string HeroHeadline,
    string? Description = null);

public sealed record SubmitLandingLeadRequestDto(
    Guid LandingPageId,
    string StudentName,
    string PhoneNumber,
    string? UtmSource = null,
    string? UtmMedium = null,
    string? UtmCampaign = null);

public sealed record BindNfcCardRequestDto(
    Guid PersonId,
    string CardHexUid,
    string CardLabel);

public sealed record ScanNfcCardRequestDto(
    string CardHexUid,
    Guid KioskDeviceId);

public sealed class CreateCampaignLandingRequestValidator : AbstractValidator<CreateCampaignLandingRequestDto>
{
    public CreateCampaignLandingRequestValidator()
    {
        RuleFor(x => x.Slug).NotEmpty().WithMessage("اسلاگ آدرس لندینگ‌پیج الزامی است");
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان لندینگ‌پیج الزامی است");
        RuleFor(x => x.HeroHeadline).NotEmpty().WithMessage("تیتر اصلی صفحه فرود الزامی است");
    }
}

public sealed class SubmitLandingLeadRequestValidator : AbstractValidator<SubmitLandingLeadRequestDto>
{
    public SubmitLandingLeadRequestValidator()
    {
        RuleFor(x => x.LandingPageId).NotEmpty().WithMessage("شناسه صفحه فرود الزامی است");
        RuleFor(x => x.StudentName).NotEmpty().WithMessage("نام هنرجو الزامی است");
        RuleFor(x => x.PhoneNumber).NotEmpty().WithMessage("شماره موبایل الزامی است");
    }
}

public sealed class BindNfcCardRequestValidator : AbstractValidator<BindNfcCardRequestDto>
{
    public BindNfcCardRequestValidator()
    {
        RuleFor(x => x.PersonId).NotEmpty().WithMessage("شناسه شخص الزامی است");
        RuleFor(x => x.CardHexUid).NotEmpty().WithMessage("شناسه سخت‌افزاری کارت الزامی است");
        RuleFor(x => x.CardLabel).NotEmpty().WithMessage("برچسب کارت الزامی است");
    }
}
