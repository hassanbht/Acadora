using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

public sealed record CreateOnlineSessionRequestDto(
    Guid ClassGroupId,
    Guid TeacherPersonId,
    string SessionTitle,
    DateTime ScheduledStartUtc,
    string RoomJoinUrl);

public sealed record ArchiveWhiteboardRecordingRequestDto(
    Guid OnlineSessionId,
    string RecordingTitle,
    string VideoStoragePath,
    int DurationMinutes);

public sealed record RegisterWebAuthnCredentialRequestDto(
    Guid UserId,
    string CredentialIdBase64,
    string PublicKeyBase64,
    string DeviceFriendlyName);

public sealed record VerifyWebAuthnChallengeRequestDto(
    string ExpectedChallengeHex,
    string ReceivedChallengeHex);

public sealed class CreateOnlineSessionRequestValidator : AbstractValidator<CreateOnlineSessionRequestDto>
{
    public CreateOnlineSessionRequestValidator()
    {
        RuleFor(x => x.ClassGroupId).NotEmpty().WithMessage("شناسه گروه کلاسی الزامی است");
        RuleFor(x => x.TeacherPersonId).NotEmpty().WithMessage("شناسه مدرس الزامی است");
        RuleFor(x => x.SessionTitle).NotEmpty().WithMessage("عنوان جلسه آنلاین الزامی است");
        RuleFor(x => x.RoomJoinUrl).NotEmpty().WithMessage("آدرس اتاق ویدیویی آنلاین الزامی است");
    }
}

public sealed class RegisterWebAuthnCredentialRequestValidator : AbstractValidator<RegisterWebAuthnCredentialRequestDto>
{
    public RegisterWebAuthnCredentialRequestValidator()
    {
        RuleFor(x => x.UserId).NotEmpty().WithMessage("شناسه کاربر الزامی است");
        RuleFor(x => x.CredentialIdBase64).NotEmpty().WithMessage("شناسه بیومتریک الزامی است");
        RuleFor(x => x.PublicKeyBase64).NotEmpty().WithMessage("کلید عمومی الزامی است");
    }
}
