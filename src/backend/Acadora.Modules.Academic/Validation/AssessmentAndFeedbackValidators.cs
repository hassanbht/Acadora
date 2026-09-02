using Acadora.Modules.Academic.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

public sealed record CreateAssessmentDto(
    Guid StudentPersonId,
    Guid ClassGroupId,
    Guid CourseId,
    string Title,
    AssessmentType Type,
    double Score,
    double MaxScore,
    Guid AssessedByTeacherPersonId,
    string? FeedbackNotes = null);

public sealed record SubmitTeacherFeedbackDto(
    Guid TeacherPersonId,
    Guid CourseId,
    Guid ClassGroupId,
    Guid StudentPersonId,
    int MasteryScore,
    int TeachingDeliveryScore,
    int EthicsAndCommunicationScore,
    int PunctualityScore,
    int HomeworkFollowUpScore,
    string? PrivateNotes = null);

public sealed record SubmitCourseNpsDto(
    Guid CourseId,
    Guid StudentPersonId,
    int NpsScore,
    string? FeedbackReason = null);

public sealed record SubmitGeneralFeedbackDto(
    FeedbackTargetType TargetType,
    int Rating,
    Guid StudentPersonId,
    Guid? CourseOfferingId = null,
    string? Comment = null);

public sealed class CreateAssessmentValidator : AbstractValidator<CreateAssessmentDto>
{
    public CreateAssessmentValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان ارزیابی الزامی است");
        RuleFor(x => x.Score).GreaterThanOrEqualTo(0).WithMessage("نمره نمی‌تواند منفی باشد");
        RuleFor(x => x.MaxScore).GreaterThan(0).WithMessage("حداکثر نمره باید بیشتر از صفر باشد");
    }
}

public sealed class SubmitTeacherFeedbackValidator : AbstractValidator<SubmitTeacherFeedbackDto>
{
    public SubmitTeacherFeedbackValidator()
    {
        RuleFor(x => x.TeacherPersonId).NotEmpty().WithMessage("شناسه استاد الزامی است");
        RuleFor(x => x.MasteryScore).InclusiveBetween(1, 5).WithMessage("امتیاز تسلط علمی باید بین ۱ تا ۵ باشد");
        RuleFor(x => x.TeachingDeliveryScore).InclusiveBetween(1, 5).WithMessage("امتیاز فن بیان باید بین ۱ تا ۵ باشد");
        RuleFor(x => x.EthicsAndCommunicationScore).InclusiveBetween(1, 5).WithMessage("امتیاز اخلاق باید بین ۱ تا ۵ باشد");
        RuleFor(x => x.PunctualityScore).InclusiveBetween(1, 5).WithMessage("امتیاز نظم و وقت‌شناسی باید بین ۱ تا ۵ باشد");
        RuleFor(x => x.HomeworkFollowUpScore).InclusiveBetween(1, 5).WithMessage("امتیاز پیگیری تکالیف باید بین ۱ تا ۵ باشد");
    }
}

public sealed class SubmitCourseNpsValidator : AbstractValidator<SubmitCourseNpsDto>
{
    public SubmitCourseNpsValidator()
    {
        RuleFor(x => x.CourseId).NotEmpty().WithMessage("شناسه دوره الزامی است");
        RuleFor(x => x.NpsScore).InclusiveBetween(0, 10).WithMessage("امتیاز NPS باید در بازه ۰ تا ۱۰ باشد");
    }
}

public sealed class SubmitGeneralFeedbackValidator : AbstractValidator<SubmitGeneralFeedbackDto>
{
    public SubmitGeneralFeedbackValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.Rating).InclusiveBetween(1, 5).WithMessage("امتیاز باید بین ۱ تا ۵ باشد");
        RuleFor(x => x.TargetType).IsInEnum().WithMessage("نوع بازخورد نامعتبر است");
        RuleFor(x => x.CourseOfferingId)
            .NotNull().WithMessage("برای بازخورد دوره، شناسه ارائه دوره الزامی است")
            .When(x => x.TargetType == FeedbackTargetType.Course);
        RuleFor(x => x.CourseOfferingId)
            .Null().WithMessage("شناسه ارائه دوره فقط برای بازخورد نوع دوره مجاز است")
            .When(x => x.TargetType != FeedbackTargetType.Course);
    }
}
