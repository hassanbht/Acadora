using Acadora.Modules.Academic.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

public sealed record CreatePlacementTestRequestDto(
    string Title,
    string Subject);

public sealed record SubmitPlacementAnswersRequestDto(
    Guid TestId,
    Dictionary<Guid, int> Answers);

public sealed record CreateDigitalContractRequestDto(
    Guid StudentId,
    Guid CourseId,
    string TermsText);

public sealed record SignDigitalContractRequestDto(
    string ParentSignatureBase64,
    string ParentNationalCode);

public sealed class CreatePlacementTestRequestValidator : AbstractValidator<CreatePlacementTestRequestDto>
{
    public CreatePlacementTestRequestValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان آزمون تعیین سطح الزامی است");
        RuleFor(x => x.Subject).NotEmpty().WithMessage("رشته/موضوع آزمون الزامی است");
    }
}

public sealed class SignDigitalContractRequestValidator : AbstractValidator<SignDigitalContractRequestDto>
{
    public SignDigitalContractRequestValidator()
    {
        RuleFor(x => x.ParentSignatureBase64).NotEmpty().WithMessage("امضای دیجیتال والد الزامی است");
        RuleFor(x => x.ParentNationalCode).NotEmpty().Length(10).WithMessage("کد ملی ۱۰ رقمی والد الزامی است");
    }
}
