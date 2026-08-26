using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record SendNotificationDto(
    Guid RecipientPersonId,
    string RecipientPhone,
    string TemplateKey,
    Dictionary<string, string> Parameters,
    NotificationPriority Priority = NotificationPriority.Normal,
    bool ForceSms = false);

public sealed record CreateNotificationTemplateDto(
    string Key,
    string TitleFa,
    string TitleEn,
    string BodyTemplateFa,
    string? BodyTemplateEn = null,
    NotificationChannel PreferredChannel = NotificationChannel.Push,
    bool AllowSmsFallback = true);

public sealed record ChargeSmsWalletDto(
    long AmountRials,
    string? ReferenceId = null);

public sealed class SendNotificationValidator : AbstractValidator<SendNotificationDto>
{
    public SendNotificationValidator()
    {
        RuleFor(x => x.RecipientPersonId).NotEmpty().WithMessage("شناسه دریافت‌کننده الزامی است");
        RuleFor(x => x.RecipientPhone).NotEmpty().WithMessage("شماره تماس دریافت‌کننده الزامی است");
        RuleFor(x => x.TemplateKey).NotEmpty().WithMessage("شناسه قالب پیام الزامی است");
    }
}

public sealed class CreateNotificationTemplateValidator : AbstractValidator<CreateNotificationTemplateDto>
{
    public CreateNotificationTemplateValidator()
    {
        RuleFor(x => x.Key).NotEmpty().WithMessage("شناسه یکتای قالب الزامی است").MaximumLength(64);
        RuleFor(x => x.TitleFa).NotEmpty().WithMessage("عنوان فارسی قالب الزامی است").MaximumLength(128);
        RuleFor(x => x.BodyTemplateFa).NotEmpty().WithMessage("متن قالب الزامی است");
    }
}

public sealed class ChargeSmsWalletValidator : AbstractValidator<ChargeSmsWalletDto>
{
    public ChargeSmsWalletValidator()
    {
        RuleFor(x => x.AmountRials).GreaterThan(0).WithMessage("مبلغ شارژ باید بیشتر از صفر باشد");
    }
}
