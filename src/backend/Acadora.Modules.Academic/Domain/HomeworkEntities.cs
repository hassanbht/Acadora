using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum HomeworkStickerReward
{
    None = 0,
    Star = 1,           // ستاره طلایی
    SuperArtist = 2,    // هنرمند برتر
    Creative = 3,       // خلاقیت فوق‌العاده
    Diligent = 4        // تلاش و پشتکار عالی
}

public sealed class HomeworkAssignment : AggregateRoot<Guid>
{
    public Guid ClassGroupId { get; private set; }
    public Guid CourseId { get; private set; }
    public Guid TeacherPersonId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public string Description { get; private set; } = string.Empty;
    public string? AttachmentUrl { get; private set; }
    public DateTime DueDateUtc { get; private set; }
    public int MaxScore { get; private set; } = 100;
    public bool IsActive { get; private set; } = true;

    private HomeworkAssignment() { }

    public static Result<HomeworkAssignment> Create(
        Guid tenantId,
        Guid classGroupId,
        Guid courseId,
        Guid teacherPersonId,
        string title,
        string description,
        DateTime dueDateUtc,
        int maxScore = 100,
        string? attachmentUrl = null)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("homework.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (classGroupId == Guid.Empty)
            return Error.Validation("homework.class_empty", "شناسه کلاس الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("homework.title_empty", "عنوان تمرین/تکلیف الزامی است");

        return new HomeworkAssignment
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ClassGroupId = classGroupId,
            CourseId = courseId,
            TeacherPersonId = teacherPersonId,
            Title = title.Trim(),
            Description = description?.Trim() ?? string.Empty,
            DueDateUtc = dueDateUtc,
            MaxScore = maxScore > 0 ? maxScore : 100,
            AttachmentUrl = attachmentUrl?.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string title,
        string description,
        DateTime dueDateUtc,
        int maxScore = 100,
        string? attachmentUrl = null,
        bool? isActive = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("homework.title_empty", "عنوان تمرین/تکلیف الزامی است");

        Title = title.Trim();
        Description = description?.Trim() ?? string.Empty;
        DueDateUtc = dueDateUtc;
        if (maxScore > 0) MaxScore = maxScore;
        if (attachmentUrl != null) AttachmentUrl = attachmentUrl.Trim();
        if (isActive.HasValue) IsActive = isActive.Value;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}

public sealed class HomeworkSubmission : AggregateRoot<Guid>
{
    public Guid HomeworkAssignmentId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public DateTime SubmissionDateUtc { get; private set; }
    public string? FileAttachmentUrl { get; private set; }
    public string? StudentNotes { get; private set; }
    public int? Score { get; private set; }
    public string? TeacherFeedback { get; private set; }
    public HomeworkStickerReward Sticker { get; private set; } = HomeworkStickerReward.None;
    public DateTime? ReviewedAtUtc { get; private set; }
    public Guid? ReviewedByTeacherPersonId { get; private set; }

    private HomeworkSubmission() { }

    public static Result<HomeworkSubmission> Submit(
        Guid tenantId,
        Guid homeworkAssignmentId,
        Guid studentPersonId,
        string? fileAttachmentUrl,
        string? studentNotes = null)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("submission.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (homeworkAssignmentId == Guid.Empty)
            return Error.Validation("submission.assignment_empty", "شناسه تکلیف الزامی است");
        if (studentPersonId == Guid.Empty)
            return Error.Validation("submission.student_empty", "شناسه هنرجو الزامی است");

        return new HomeworkSubmission
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            HomeworkAssignmentId = homeworkAssignmentId,
            StudentPersonId = studentPersonId,
            SubmissionDateUtc = DateTime.UtcNow,
            FileAttachmentUrl = fileAttachmentUrl?.Trim(),
            StudentNotes = studentNotes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Review(
        Guid teacherPersonId,
        int score,
        string? feedback = null,
        HomeworkStickerReward sticker = HomeworkStickerReward.Star)
    {
        if (score < 0 || score > 100)
            return Error.Validation("submission.invalid_score", "نمره تکلیف باید بین ۰ تا ۱۰۰ باشد");

        Score = score;
        TeacherFeedback = feedback?.Trim();
        Sticker = sticker;
        ReviewedByTeacherPersonId = teacherPersonId;
        ReviewedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
