using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AnnouncementCategory
{
    General = 1,
    Urgent = 2,
    Holiday = 3,
    Event = 4,
    Exam = 5
}

public sealed class Announcement : AggregateRoot<Guid>
{
    public string Title { get; private set; } = string.Empty;
    public string Content { get; private set; } = string.Empty;
    public AnnouncementCategory Category { get; private set; } = AnnouncementCategory.General;
    public Guid? TargetBranchId { get; private set; }
    public Guid? TargetClassGroupId { get; private set; }
    public bool IsUrgent { get; private set; } = false;
    public DateTime? ExpiresAtUtc { get; private set; }
    public Guid AuthorStaffId { get; private set; }

    private Announcement() { }

    public static Result<Announcement> Create(
        Guid tenantId,
        string title,
        string content,
        Guid authorStaffId,
        AnnouncementCategory category = AnnouncementCategory.General,
        bool isUrgent = false,
        Guid? targetBranchId = null,
        Guid? targetClassGroupId = null,
        DateTime? expiresAtUtc = null)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("announcement.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("announcement.title_empty", "عنوان اطلاعیه الزامی است");
        if (string.IsNullOrWhiteSpace(content))
            return Error.Validation("announcement.content_empty", "متن اطلاعیه الزامی است");

        return new Announcement
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            Content = content.Trim(),
            AuthorStaffId = authorStaffId,
            Category = category,
            IsUrgent = isUrgent,
            TargetBranchId = targetBranchId,
            TargetClassGroupId = targetClassGroupId,
            ExpiresAtUtc = expiresAtUtc,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class AnnouncementReadLog : AggregateRoot<Guid>
{
    public Guid AnnouncementId { get; private set; }
    public Guid UserPersonId { get; private set; }
    public DateTime ReadAtUtc { get; private set; }

    private AnnouncementReadLog() { }

    public static Result<AnnouncementReadLog> MarkRead(
        Guid tenantId,
        Guid announcementId,
        Guid userPersonId)
    {
        return new AnnouncementReadLog
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            AnnouncementId = announcementId,
            UserPersonId = userPersonId,
            ReadAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
