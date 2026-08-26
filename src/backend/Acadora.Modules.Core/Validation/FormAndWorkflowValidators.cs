using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record CreateFormTemplateDto(
    string Key,
    string TitleFa,
    string TitleEn,
    string? DescriptionFa = null,
    string? DescriptionEn = null,
    string? WorkflowKey = null,
    bool RequiresSignature = false,
    List<FormFieldDefinition>? Fields = null);

public sealed record SubmitFormDto(
    Guid FormTemplateId,
    string TemplateKey,
    int TemplateVersion,
    Guid SubmitterPersonId,
    Dictionary<string, string> Answers);

public sealed record AttachSignatureDto(
    Guid SignerPersonId,
    string SignatureImageBase64,
    string? IpAddress = null,
    string? UserAgent = null);

public sealed record CreateWorkflowDto(
    string Key,
    string Title,
    List<WorkflowStepDto>? Steps = null);

public sealed record WorkflowStepDto(
    int StepOrder,
    string StepKey,
    string Title,
    string RoleRequired,
    int SlaHours = 24,
    List<string>? AllowedActions = null);

public sealed record WorkflowTransitionDto(
    string ActionTaken,
    Guid ActorPersonId,
    string? NextRoleRequired = null,
    bool IsFinalStep = false,
    string? DecisionNotes = null,
    int NextSlaHours = 24);

public sealed class CreateFormTemplateValidator : AbstractValidator<CreateFormTemplateDto>
{
    public CreateFormTemplateValidator()
    {
        RuleFor(x => x.Key).NotEmpty().WithMessage("شناسه یکتای فرم الزامی است").MaximumLength(64);
        RuleFor(x => x.TitleFa).NotEmpty().WithMessage("عنوان فارسی فرم الزامی است").MaximumLength(128);
    }
}

public sealed class SubmitFormValidator : AbstractValidator<SubmitFormDto>
{
    public SubmitFormValidator()
    {
        RuleFor(x => x.FormTemplateId).NotEmpty().WithMessage("شناسه قالب فرم الزامی است");
        RuleFor(x => x.SubmitterPersonId).NotEmpty().WithMessage("شناسه ثبت‌کننده الزامی است");
        RuleFor(x => x.Answers).NotNull().WithMessage("پاسخ‌های فرم الزامی است");
    }
}

public sealed class AttachSignatureValidator : AbstractValidator<AttachSignatureDto>
{
    public AttachSignatureValidator()
    {
        RuleFor(x => x.SignerPersonId).NotEmpty().WithMessage("شناسه امضاکننده الزامی است");
        RuleFor(x => x.SignatureImageBase64).NotEmpty().WithMessage("داده‌های تصویر امضا الزامی است");
    }
}

public sealed class CreateWorkflowValidator : AbstractValidator<CreateWorkflowDto>
{
    public CreateWorkflowValidator()
    {
        RuleFor(x => x.Key).NotEmpty().WithMessage("شناسه گردش کار الزامی است").MaximumLength(64);
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان گردش کار الزامی است").MaximumLength(128);
    }
}

public sealed class WorkflowTransitionValidator : AbstractValidator<WorkflowTransitionDto>
{
    public WorkflowTransitionValidator()
    {
        RuleFor(x => x.ActionTaken).NotEmpty().WithMessage("نوع اقدام انتخابی الزامی است");
        RuleFor(x => x.ActorPersonId).NotEmpty().WithMessage("شناسه اقدام‌کننده الزامی است");
    }
}
