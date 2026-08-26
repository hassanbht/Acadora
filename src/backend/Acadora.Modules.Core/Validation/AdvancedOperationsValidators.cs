using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record ValidatePrivateSessionLocationRequestDto(
    double TeacherLatitude,
    double TeacherLongitude,
    double TargetLatitude,
    double TargetLongitude,
    double? MaxAllowedRadiusMeters = null);

public sealed class ValidatePrivateSessionLocationRequestValidator : AbstractValidator<ValidatePrivateSessionLocationRequestDto>
{
    public ValidatePrivateSessionLocationRequestValidator()
    {
        RuleFor(x => x.TeacherLatitude).InclusiveBetween(-90.0, 90.0).WithMessage("عرض جغرافیایی مدرس نامعتبر است");
        RuleFor(x => x.TeacherLongitude).InclusiveBetween(-180.0, 180.0).WithMessage("طول جغرافیایی مدرس نامعتبر است");
        RuleFor(x => x.TargetLatitude).InclusiveBetween(-90.0, 90.0).WithMessage("عرض جغرافیایی مقصد نامعتبر است");
        RuleFor(x => x.TargetLongitude).InclusiveBetween(-180.0, 180.0).WithMessage("طول جغرافیایی مقصد نامعتبر است");
    }
}
