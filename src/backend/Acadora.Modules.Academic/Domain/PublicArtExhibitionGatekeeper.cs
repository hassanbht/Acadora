using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record PublicExhibitionArtworkDto(
    Guid ArtworkId,
    Guid StudentId,
    string StudentName,
    string ArtworkTitle,
    string MediaUrl,
    string CourseName,
    DateTime CreatedAtUtc);

public sealed class PublicArtExhibitionGatekeeper
{
    public Result CanPublishToPublicExhibition(bool isApprovedByTeacher, MediaConsentScope consentScope)
    {
        if (!isApprovedByTeacher)
        {
            return Error.Validation("exhibition.teacher_approval_required", "انتشار اثر در نمایشگاه عمومی نیازمند تأیید رسمی مربی دوره است");
        }

        if (consentScope < MediaConsentScope.SocialMedia)
        {
            return Error.Forbidden("exhibition.media_consent_denied", "به دلیل عدم وجود رضایت‌نامه رسانه‌ای معتبر از ولی هنرجو، امکان انتشار عمومی اثر وجود ندارد");
        }

        return Result.Success();
    }
}
