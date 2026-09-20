using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record CreateLeadDto(
    string FullName,
    string Mobile,
    LeadSource Source = LeadSource.Instagram,
    Guid? InterestedCourseId = null,
    Guid? InterestedBranchId = null,
    Guid? AssignedStaffPersonId = null,
    string? Email = null);

public sealed record UpdateLeadDto(
    string FullName,
    string Mobile,
    LeadSource? Source = null,
    Guid? InterestedCourseId = null,
    Guid? InterestedBranchId = null,
    Guid? AssignedStaffPersonId = null,
    string? Email = null,
    string? Notes = null,
    string? InterestedCourseTitle = null,
    string? AssignedStaffName = null,
    string? TeacherName = null,
    string? NextFollowupJalali = null);

public sealed record UpdateLeadStageDto(
    LeadPipelineStage Stage,
    LeadLostReason? LostReason = null,
    string? LostNotes = null);

public sealed record AddLeadActivityDto(
    LeadActivityType ActivityType,
    string Notes,
    Guid PerformedByStaffPersonId,
    DateTime? NextFollowUpAtUtc = null);

public sealed record ConvertLeadDto(
    string NationalId,
    DateTime? BirthDateUtc = null,
    string? EmergencyContactName = null,
    string? EmergencyContactPhone = null);

public sealed record SubmitB2cRequestDto(
    Guid StudentPersonId,
    StudentSelfServiceRequestType RequestType,
    string Reason,
    Guid? GuardianPersonId = null,
    Guid? ClassGroupId = null,
    Guid? SessionId = null,
    string? AttachmentPath = null);

public sealed record ReviewB2cRequestDto(
    bool IsApproved,
    Guid StaffPersonId,
    string? DecisionNotes = null);

public sealed record GenerateReferralCodeDto(
    Guid OwnerPersonId,
    string? CustomCode = null,
    decimal DiscountPercentage = 10m,
    long ReferrerRewardRials = 2_000_000,
    int MaxUsages = 50);

public sealed record ApplyReferralCodeDto(
    string ReferralCode,
    Guid NewStudentPersonId,
    long TuitionAmountRials,
    Guid ReferrerBillingAccountId);

public sealed class CreateLeadValidator : AbstractValidator<CreateLeadDto>
{
    public CreateLeadValidator()
    {
        RuleFor(x => x.FullName).NotEmpty().WithMessage("نام و نام خانوادگی متقاضی الزامی است").MaximumLength(128);
        RuleFor(x => x.Mobile).NotEmpty().WithMessage("شماره همراه الزامی است");
    }
}

public sealed class UpdateLeadValidator : AbstractValidator<UpdateLeadDto>
{
    public UpdateLeadValidator()
    {
        RuleFor(x => x.FullName).NotEmpty().WithMessage("نام و نام خانوادگی متقاضی الزامی است").MaximumLength(128);
        RuleFor(x => x.Mobile).NotEmpty().WithMessage("شماره همراه الزامی است");
    }
}

public sealed class UpdateLeadStageValidator : AbstractValidator<UpdateLeadStageDto>
{
    public UpdateLeadStageValidator()
    {
        RuleFor(x => x.Stage).IsInEnum().WithMessage("مرحله سرنخ نامعتبر است");
    }
}

public sealed class AddLeadActivityValidator : AbstractValidator<AddLeadActivityDto>
{
    public AddLeadActivityValidator()
    {
        RuleFor(x => x.Notes).NotEmpty().WithMessage("یادداشت فعالیت الزامی است").MaximumLength(512);
        RuleFor(x => x.PerformedByStaffPersonId).NotEmpty().WithMessage("شناسه کارشناس انجام‌دهنده الزامی است");
    }
}

public sealed class ConvertLeadValidator : AbstractValidator<ConvertLeadDto>
{
    public ConvertLeadValidator()
    {
        RuleFor(x => x.NationalId).NotEmpty().WithMessage("کد ملی الزامی است").Length(10).WithMessage("کد ملی باید ۱۰ رقم باشد");
    }
}

public sealed class SubmitB2cRequestValidator : AbstractValidator<SubmitB2cRequestDto>
{
    public SubmitB2cRequestValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.Reason).NotEmpty().WithMessage("علت درخواست الزامی است").MaximumLength(256);
    }
}

public sealed class GenerateReferralCodeValidator : AbstractValidator<GenerateReferralCodeDto>
{
    public GenerateReferralCodeValidator()
    {
        RuleFor(x => x.OwnerPersonId).NotEmpty().WithMessage("شناسه مالک کد معرف الزامی است");
        RuleFor(x => x.DiscountPercentage).InclusiveBetween(1, 100).WithMessage("درصد تخفیف باید بین ۱ تا ۱۰۰ باشد");
        RuleFor(x => x.ReferrerRewardRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ پاداش معرف نمی‌تواند منفی باشد");
    }
}
