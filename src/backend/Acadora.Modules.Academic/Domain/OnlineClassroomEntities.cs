using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum OnlineSessionStatus
{
    Scheduled = 1,
    Live = 2,
    Ended = 3,
    Cancelled = 4
}

public sealed class WhiteboardRecordingArchive : Entity<Guid>
{
    public Guid OnlineSessionId { get; private set; }
    public string RecordingTitle { get; private set; } = string.Empty;
    public string VideoStoragePath { get; private set; } = string.Empty;
    public int DurationMinutes { get; private set; }
    public DateTime RecordedAtUtc { get; private set; }
    public bool IsAvailableForAbsentees { get; private set; } = true;

    internal WhiteboardRecordingArchive() { }

    public static WhiteboardRecordingArchive Create(
        Guid tenantId,
        Guid onlineSessionId,
        string recordingTitle,
        string videoStoragePath,
        int durationMinutes)
    {
        return new WhiteboardRecordingArchive
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            OnlineSessionId = onlineSessionId,
            RecordingTitle = recordingTitle.Trim(),
            VideoStoragePath = videoStoragePath.Trim(),
            DurationMinutes = durationMinutes,
            IsAvailableForAbsentees = true,
            RecordedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class OnlineClassroomSession : AggregateRoot<Guid>
{
    private readonly List<WhiteboardRecordingArchive> _recordings = new();

    public Guid ClassGroupId { get; private set; }
    public Guid TeacherPersonId { get; private set; }
    public string SessionTitle { get; private set; } = string.Empty;
    public string RoomJoinUrl { get; private set; } = string.Empty;
    public DateTime ScheduledStartUtc { get; private set; }
    public OnlineSessionStatus Status { get; private set; } = OnlineSessionStatus.Scheduled;

    public IReadOnlyCollection<WhiteboardRecordingArchive> Recordings => _recordings.AsReadOnly();

    private OnlineClassroomSession() { }

    public static OnlineClassroomSession Create(
        Guid tenantId,
        Guid classGroupId,
        Guid teacherPersonId,
        string sessionTitle,
        DateTime scheduledStartUtc,
        string roomJoinUrl)
    {
        return new OnlineClassroomSession
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ClassGroupId = classGroupId,
            TeacherPersonId = teacherPersonId,
            SessionTitle = sessionTitle.Trim(),
            ScheduledStartUtc = scheduledStartUtc,
            RoomJoinUrl = roomJoinUrl.Trim(),
            Status = OnlineSessionStatus.Scheduled,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void StartLive()
    {
        Status = OnlineSessionStatus.Live;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void EndAndArchiveRecording(string recordingTitle, string videoStoragePath, int durationMinutes)
    {
        Status = OnlineSessionStatus.Ended;
        var archive = WhiteboardRecordingArchive.Create(TenantId, Id, recordingTitle, videoStoragePath, durationMinutes);
        _recordings.Add(archive);
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
