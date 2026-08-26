using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record AnalyticsDateRangeFilterDto(
    DateTime? StartDateUtc = null,
    DateTime? EndDateUtc = null,
    Guid? BranchId = null);

public sealed record AssessChurnRiskDto(
    Guid StudentPersonId,
    string StudentFullName,
    double AttendanceRatePercent,
    int ConsecutiveAbsencesCount,
    int OverdueInstallmentDays,
    int? NpsScore = null,
    int MissingHomeworksCount = 0);

public sealed class AnalyticsDateRangeFilterValidator : AbstractValidator<AnalyticsDateRangeFilterDto>
{
    public AnalyticsDateRangeFilterValidator()
    {
        RuleFor(x => x)
            .Must(x => !x.StartDateUtc.HasValue || !x.EndDateUtc.HasValue || x.EndDateUtc >= x.StartDateUtc)
            .WithMessage("تاریخ پایان باید بعد از تاریخ شروع باشد");
    }
}

public sealed class AssessChurnRiskValidator : AbstractValidator<AssessChurnRiskDto>
{
    public AssessChurnRiskValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.StudentFullName).NotEmpty().WithMessage("نام هنرجو الزامی است");
        RuleFor(x => x.AttendanceRatePercent).InclusiveBetween(0, 100).WithMessage("درصد حضور باید بین ۰ تا ۱۰۰ باشد");
    }
}
