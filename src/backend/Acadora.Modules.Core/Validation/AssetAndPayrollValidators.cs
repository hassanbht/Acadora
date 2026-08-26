using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record RegisterEquipmentAssetRequestDto(
    string AssetCode,
    string Name,
    string Category,
    long DailyOverdueFineRials,
    string? SerialNumber = null);

public sealed record CreateEquipmentLoanRequestDto(
    Guid AssetId,
    Guid BorrowerPersonId,
    DateOnly BorrowedDate,
    DateOnly DueDate,
    long DepositAmountRials);

public sealed record ReturnEquipmentLoanRequestDto(
    DateOnly ReturnedDate,
    long DailyFineRials);

public sealed record GenerateTeacherPayslipRequestDto(
    Guid TeacherPersonId,
    int Year,
    int Month,
    int TotalFinalizedSessions,
    long GrossPayableRials,
    long? InsuranceDeductionRials = null);

public sealed class RegisterEquipmentAssetRequestValidator : AbstractValidator<RegisterEquipmentAssetRequestDto>
{
    public RegisterEquipmentAssetRequestValidator()
    {
        RuleFor(x => x.AssetCode).NotEmpty().WithMessage("کد اموال الزامی است");
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام کالا/تجهیز الزامی است");
        RuleFor(x => x.Category).NotEmpty().WithMessage("دسته‌بندی تجهیز الزامی است");
        RuleFor(x => x.DailyOverdueFineRials).GreaterThanOrEqualTo(0).WithMessage("جریمه دیرکرد روزانه نمی‌تواند منفی باشد");
    }
}

public sealed class CreateEquipmentLoanRequestValidator : AbstractValidator<CreateEquipmentLoanRequestDto>
{
    public CreateEquipmentLoanRequestValidator()
    {
        RuleFor(x => x.AssetId).NotEmpty().WithMessage("شناسه تجهیز الزامی است");
        RuleFor(x => x.BorrowerPersonId).NotEmpty().WithMessage("شناسه امانت‌گیرنده الزامی است");
    }
}
