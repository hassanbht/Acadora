using Acadora.Modules.Academic.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

public sealed record CreateTeacherLeaveRequestDto(
    Guid ClassGroupId,
    DateTime LeaveDateUtc,
    int SessionNumber,
    LeaveRequestReasonCategory ReasonCategory,
    string Description,
    string? AttachmentName);

public sealed record UpdateTeacherLeaveRequestDto(
    DateTime? LeaveDateUtc,
    int? SessionNumber,
    LeaveRequestReasonCategory? ReasonCategory,
    string? Description,
    string? AttachmentName);

public sealed record ReviewTeacherLeaveRequestDto(
    bool Approved,
    string? RejectionReason,
    string? ReviewerNotes);

public sealed class CreateTeacherLeaveRequestValidator : AbstractValidator<CreateTeacherLeaveRequestDto>
{
    public CreateTeacherLeaveRequestValidator()
    {
        RuleFor(x => x.ClassGroupId).NotEmpty().WithMessage("شناسه کلاس الزامی است");
        RuleFor(x => x.LeaveDateUtc).NotEmpty().WithMessage("تاریخ مرخصی الزامی است");
        RuleFor(x => x.SessionNumber).GreaterThan(0).WithMessage("شماره جلسه باید بزرگتر از صفر باشد");
        RuleFor(x => x.Description).NotEmpty().WithMessage("توضیحات مرخصی الزامی است")
            .MaximumLength(500).WithMessage("توضیحات نباید بیشتر از ۵۰۰ کاراکتر باشد");
    }
}

public sealed class UpdateTeacherLeaveRequestValidator : AbstractValidator<UpdateTeacherLeaveRequestDto>
{
    public UpdateTeacherLeaveRequestValidator()
    {
        RuleFor(x => x.SessionNumber).GreaterThan(0).When(x => x.SessionNumber.HasValue)
            .WithMessage("شماره جلسه باید بزرگتر از صفر باشد");
        RuleFor(x => x.Description).MaximumLength(500).When(x => x.Description != null)
            .WithMessage("توضیحات نباید بیشتر از ۵۰۰ کاراکتر باشد");
    }
}

public sealed class ReviewTeacherLeaveRequestValidator : AbstractValidator<ReviewTeacherLeaveRequestDto>
{
    public ReviewTeacherLeaveRequestValidator()
    {
        RuleFor(x => x.RejectionReason).NotEmpty().When(x => !x.Approved)
            .WithMessage("علت رد درخواست الزامی است");
        RuleFor(x => x.ReviewerNotes).MaximumLength(500).When(x => x.ReviewerNotes != null)
            .WithMessage("یادداشت بازبین نباید بیشتر از ۵۰۰ کاراکتر باشد");
    }
}
