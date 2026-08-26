using Acadora.Modules.Academic.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

public sealed record IssueCertificateDto(
    Guid StudentPersonId,
    string StudentFullName,
    Guid CourseId,
    string CourseTitle,
    string FinalGrade,
    double? ScorePercent = null,
    Guid? ClassGroupId = null,
    Guid? TeacherPersonId = null,
    string? TeacherFullName = null,
    DateTime? ExpiryDateUtc = null,
    string? CustomCode = null);

public sealed record RevokeCertificateDto(
    string Reason);

public sealed record CreateAcademyEventDto(
    string Title,
    string Description,
    EventType Type,
    DateTime StartDateTimeUtc,
    DateTime EndDateTimeUtc,
    int Capacity,
    long TicketPriceRials,
    Guid? BranchId = null,
    string? InstructorNames = null,
    string? LocationDetails = null);

public sealed record RegisterEventAttendeeDto(
    string AttendeeName,
    string AttendeePhone,
    long AmountPaidRials,
    Guid? AttendeePersonId = null,
    string? TrackingNumber = null);

public sealed class IssueCertificateValidator : AbstractValidator<IssueCertificateDto>
{
    public IssueCertificateValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.StudentFullName).NotEmpty().WithMessage("نام هنرجو الزامی است");
        RuleFor(x => x.CourseId).NotEmpty().WithMessage("شناسه دوره الزامی است");
        RuleFor(x => x.CourseTitle).NotEmpty().WithMessage("عنوان دوره الزامی است");
        RuleFor(x => x.FinalGrade).NotEmpty().WithMessage("نمره یا درجه نهایی الزامی است");
    }
}

public sealed class RevokeCertificateValidator : AbstractValidator<RevokeCertificateDto>
{
    public RevokeCertificateValidator()
    {
        RuleFor(x => x.Reason).NotEmpty().WithMessage("دلیل ابطال الزامی است");
    }
}

public sealed class CreateAcademyEventValidator : AbstractValidator<CreateAcademyEventDto>
{
    public CreateAcademyEventValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان رویداد الزامی است").MaximumLength(128);
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت باید بیشتر از صفر باشد");
        RuleFor(x => x.TicketPriceRials).GreaterThanOrEqualTo(0).WithMessage("قیمت بلیت نمی‌تواند منفی باشد");
        RuleFor(x => x.EndDateTimeUtc).GreaterThan(x => x.StartDateTimeUtc).WithMessage("زمان پایان باید بعد از زمان شروع باشد");
    }
}

public sealed class RegisterEventAttendeeValidator : AbstractValidator<RegisterEventAttendeeDto>
{
    public RegisterEventAttendeeValidator()
    {
        RuleFor(x => x.AttendeeName).NotEmpty().WithMessage("نام شرکت‌کننده الزامی است");
        RuleFor(x => x.AttendeePhone).NotEmpty().WithMessage("شماره تماس شرکت‌کننده الزامی است");
    }
}
