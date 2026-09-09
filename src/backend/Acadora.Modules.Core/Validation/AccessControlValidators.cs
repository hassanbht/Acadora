using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record RegisterKioskDeviceRequestDto(
    string DeviceIdentifier,
    string DeviceName,
    Guid BranchId,
    string DeviceFingerprint);

public sealed record ScanAccessEventRequestDto(
    Guid StudentId,
    Guid BranchId,
    AccessEventType EventType,
    AccessMethod Method,
    string? DynamicToken = null,
    string? AuthorizedPickupPersonName = null);

public sealed record ScanUserAccessEventRequestDto(
    Guid UserId,
    AccessMethod Method,
    string? DynamicToken = null,
    Guid? BranchId = null,
    Guid? KioskDeviceId = null);

public sealed record StaffClockRequestDto(
    Guid StaffPersonId,
    DateTime ClockTimeUtc,
    AccessEventType EventType);

public sealed class RegisterKioskDeviceRequestValidator : AbstractValidator<RegisterKioskDeviceRequestDto>
{
    public RegisterKioskDeviceRequestValidator()
    {
        RuleFor(x => x.DeviceIdentifier).NotEmpty().WithMessage("شناسه دستگاه الزامی است");
        RuleFor(x => x.DeviceName).NotEmpty().WithMessage("نام دستگاه تبلت کیوسک الزامی است");
        RuleFor(x => x.DeviceFingerprint).NotEmpty().WithMessage("اثر انگشت امنیتی دستگاه الزامی است");
    }
}

public sealed class ScanAccessEventRequestValidator : AbstractValidator<ScanAccessEventRequestDto>
{
    public ScanAccessEventRequestValidator()
    {
        RuleFor(x => x.StudentId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.BranchId).NotEmpty().WithMessage("شناسه شعبه الزامی است");
    }
}
