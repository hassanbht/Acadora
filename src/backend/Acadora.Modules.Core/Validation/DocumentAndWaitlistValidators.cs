using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record UploadPersonDocumentRequestDto(
    Guid PersonId,
    DocumentType DocType,
    string Title,
    string FileStoragePath,
    string FileSha256Hash,
    DateOnly? ExpiryDate = null);

public sealed record VerifyPersonDocumentRequestDto(
    DocumentVerificationStatus Status,
    string? RejectionReason = null);

public sealed record JoinWaitlistRequestDto(
    Guid CourseId,
    Guid StudentId,
    Guid? ClassGroupId = null);

public sealed class UploadPersonDocumentRequestValidator : AbstractValidator<UploadPersonDocumentRequestDto>
{
    public UploadPersonDocumentRequestValidator()
    {
        RuleFor(x => x.PersonId).NotEmpty().WithMessage("شناسه شخص الزامی است");
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان مدرک الزامی است");
        RuleFor(x => x.FileStoragePath).NotEmpty().WithMessage("مسیر فایل مدرک الزامی است");
        RuleFor(x => x.FileSha256Hash).NotEmpty().WithMessage("هش امنیتی فایل مدرک الزامی است");
    }
}

public sealed class JoinWaitlistRequestValidator : AbstractValidator<JoinWaitlistRequestDto>
{
    public JoinWaitlistRequestValidator()
    {
        RuleFor(x => x.CourseId).NotEmpty().WithMessage("شناسه دوره الزامی است");
        RuleFor(x => x.StudentId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
    }
}
