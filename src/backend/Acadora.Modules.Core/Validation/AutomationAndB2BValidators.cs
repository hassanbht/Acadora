using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record CreateAutomationRuleRequestDto(
    string RuleName,
    string TriggerEvent,
    AutomationActionType ActionType,
    string ActionConfigJson,
    string? ConditionExpressionJson = null);

public sealed record CreateWebhookSubscriptionRequestDto(
    string TargetUrl,
    string SubscribedEvents,
    string? SecretKey = null);

public sealed record CreateCorporateOrganizationRequestDto(
    string OrgName,
    string RegistrationNumber,
    string ContactPhone,
    string? Email = null);

public sealed record CreateCorporateContractRequestDto(
    Guid OrganizationId,
    string ContractTitle,
    decimal EmployerSharePercentage,
    decimal EmployeeSharePercentage,
    int MaxStudentsQuota,
    DateTime StartDateUtc,
    DateTime EndDateUtc);

public sealed class CreateAutomationRuleRequestValidator : AbstractValidator<CreateAutomationRuleRequestDto>
{
    public CreateAutomationRuleRequestValidator()
    {
        RuleFor(x => x.RuleName).NotEmpty().WithMessage("نام قانون اتوماسیون الزامی است");
        RuleFor(x => x.TriggerEvent).NotEmpty().WithMessage("رویداد محرک (Trigger) الزامی است");
        RuleFor(x => x.ActionConfigJson).NotEmpty().WithMessage("پیکربندی اکشن الزامی است");
    }
}

public sealed class CreateWebhookSubscriptionRequestValidator : AbstractValidator<CreateWebhookSubscriptionRequestDto>
{
    public CreateWebhookSubscriptionRequestValidator()
    {
        RuleFor(x => x.TargetUrl).NotEmpty().Must(uri => Uri.TryCreate(uri, UriKind.Absolute, out _)).WithMessage("آدرس اینترنتی وب‌هوک باید معتبر باشد");
        RuleFor(x => x.SubscribedEvents).NotEmpty().WithMessage("رویدادهای مشترک‌شده الزامی است");
    }
}

public sealed class CreateCorporateContractRequestValidator : AbstractValidator<CreateCorporateContractRequestDto>
{
    public CreateCorporateContractRequestValidator()
    {
        RuleFor(x => x.ContractTitle).NotEmpty().WithMessage("عنوان قرارداد سازمانی الزامی است");
        RuleFor(x => x.EmployerSharePercentage).InclusiveBetween(0, 100).WithMessage("درصد سهم کارفرما باید بین ۰ تا ۱۰۰ باشد");
        RuleFor(x => x.EmployeeSharePercentage).InclusiveBetween(0, 100).WithMessage("درصد سهم کارمند باید بین ۰ تا ۱۰۰ باشد");
        RuleFor(x => x.MaxStudentsQuota).GreaterThan(0).WithMessage("سقف تعداد هنرجویان باید بیشتر از صفر باشد");
    }
}
