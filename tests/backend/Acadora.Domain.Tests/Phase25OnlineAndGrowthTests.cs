using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase25OnlineAndGrowthTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void OnlineClassroomSession_CreatesSessionAndArchivesRecording()
    {
        // Arrange
        var classGroupId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var session = OnlineClassroomSession.Create(
            _tenantId,
            classGroupId,
            teacherId,
            "کارگاه آنلاین طراحی کاراکتر دیجیتال",
            DateTime.UtcNow.AddDays(1),
            "https://live.acadora.ir/room/char-01");

        Assert.Equal(OnlineSessionStatus.Scheduled, session.Status);
        Assert.Empty(session.Recordings);

        // Act 1: Go live
        session.StartLive();
        Assert.Equal(OnlineSessionStatus.Live, session.Status);

        // Act 2: End and archive whiteboard recording
        session.EndAndArchiveRecording(
            "ضبط کامل وایت‌برد و تدریس جلسه ۱",
            "/storage/recordings/whiteboard-session-01.mp4",
            durationMinutes: 90);

        // Assert
        Assert.Equal(OnlineSessionStatus.Ended, session.Status);
        Assert.Single(session.Recordings);
        var recording = session.Recordings.First();
        Assert.Equal(90, recording.DurationMinutes);
        Assert.True(recording.IsAvailableForAbsentees);
        Assert.Equal("/storage/recordings/whiteboard-session-01.mp4", recording.VideoStoragePath);
    }

    [Fact]
    public void WebAuthnSecurityEngine_GeneratesChallengeAndVerifiesCredential()
    {
        // Arrange
        var engine = new WebAuthnSecurityEngine();

        // Act 1: Generate 32-byte hex challenge (64 characters)
        var challenge = engine.GenerateRandomChallengeHex();
        Assert.NotNull(challenge);
        Assert.Equal(64, challenge.Length);

        // Act 2: Verify matching challenge
        var isMatch = engine.VerifyAssertionChallenge(challenge, challenge);
        Assert.True(isMatch);

        // Act 3: Reject mismatching challenge
        var isMismatch = engine.VerifyAssertionChallenge(challenge, "wrong-challenge-hex-12345");
        Assert.False(isMismatch);
    }

    [Fact]
    public void StudentSkillGrowthInfographicEngine_CalculatesGrowthMetricsAccurately()
    {
        // Arrange
        var engine = new StudentSkillGrowthInfographicEngine();
        var studentId = Guid.NewGuid();

        // Act: Generate report for high-achieving student
        var report = engine.GenerateGrowthReport(
            studentId,
            completedProjects: 8,
            onTimeSubmissions: 7,
            attendanceRatePercent: 95,
            teacherEvaluationScore: 90);

        // Assert
        Assert.Equal(studentId, report.StudentId);
        Assert.Equal(95, report.CreativityScore);     // 90 + 5 = 95
        Assert.Equal(100, report.TechniqueScore);     // 8 * 10 + 20 = 100
        Assert.Equal(90, report.ProblemSolvingScore); // 90
        Assert.Equal(95, report.DisciplineScore);     // 95
        Assert.Equal(95.0, report.OverallGrowthPercentage);
        Assert.Contains("رشد مهارتی و خلاقیت فوق‌العاده", report.SummaryNarrative);
    }
}
