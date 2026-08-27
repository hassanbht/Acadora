using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed class ExhibitionArtwork : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid CourseId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Description { get; private set; } = string.Empty;
    public string MediumOrSoftware { get; private set; } = string.Empty; // e.g. Photoshop, Gouache, Blender
    public string ImageUrl { get; private set; } = string.Empty;
    public int LikesCount { get; private set; } = 0;
    public bool IsFeaturedOfMonth { get; private set; } = false;
    public bool IsApprovedByTeacher { get; private set; } = false;
    public Guid? ApprovedByTeacherPersonId { get; private set; }

    private ExhibitionArtwork() { }

    public static Result<ExhibitionArtwork> Create(
        Guid tenantId,
        Guid studentPersonId,
        Guid courseId,
        string title,
        string description,
        string mediumOrSoftware,
        string imageUrl)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("artwork.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (studentPersonId == Guid.Empty)
            return Error.Validation("artwork.student_empty", "شناسه هنرجو الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("artwork.title_empty", "عنوان اثر الزامی است");
        if (string.IsNullOrWhiteSpace(imageUrl))
            return Error.Validation("artwork.image_empty", "آدرس تصویر اثر الزامی است");

        return new ExhibitionArtwork
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            CourseId = courseId,
            Title = title.Trim(),
            Description = description?.Trim() ?? string.Empty,
            MediumOrSoftware = mediumOrSoftware?.Trim() ?? "نقاشی دیجیتال",
            ImageUrl = imageUrl.Trim(),
            LikesCount = 0,
            IsFeaturedOfMonth = false,
            IsApprovedByTeacher = false,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Approve(Guid teacherPersonId)
    {
        IsApprovedByTeacher = true;
        ApprovedByTeacherPersonId = teacherPersonId;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result AddLike()
    {
        LikesCount++;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result SetFeatured(bool isFeatured)
    {
        IsFeaturedOfMonth = isFeatured;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}
