using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase13OfflineSyncTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void OfflineSyncEngine_ProcessCommands_AppliesFirstTimeAndReturnsDuplicateOnRetry()
    {
        // Arrange
        var engine = new OfflineSyncEngine();
        var stateProvider = new DefaultSyncStateProvider();
        var commandId = Guid.NewGuid();

        var envelope = new SyncCommandEnvelope(
            CommandId: commandId,
            CommandType: "attendance.record",
            AggregateId: Guid.NewGuid(),
            PayloadJson: "{\"studentId\":\"" + Guid.NewGuid() + "\",\"status\":\"Present\"}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-101",
            BaseVersion: 1);

        // Act 1: Initial Push (Applies successfully)
        var result1 = engine.ProcessCommands(_tenantId, new[] { envelope }, stateProvider);

        Assert.Single(result1);
        Assert.Equal(commandId, result1[0].CommandId);
        Assert.Equal(SyncCommandStatus.Applied, result1[0].Status);

        // Act 2: Retry Push with same CommandId (Should return Duplicate, Safe Idempotency)
        var result2 = engine.ProcessCommands(_tenantId, new[] { envelope }, stateProvider);

        Assert.Single(result2);
        Assert.Equal(commandId, result2[0].CommandId);
        Assert.Equal(SyncCommandStatus.Duplicate, result2[0].Status);
    }

    [Fact]
    public void OfflineSyncEngine_AttendanceFinalize_ReturnsConflictWhenAlreadyFinalized()
    {
        // Arrange
        var engine = new OfflineSyncEngine();
        var stateProvider = new DefaultSyncStateProvider();
        var sessionId = Guid.NewGuid();

        // Server already finalized this session
        stateProvider.MarkFinalized(sessionId);

        var finalizeCommand = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.finalize",
            AggregateId: sessionId,
            PayloadJson: "{\"sessionNumber\":4}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-102");

        // Act
        var results = engine.ProcessCommands(_tenantId, new[] { finalizeCommand }, stateProvider);

        // Assert
        Assert.Single(results);
        Assert.Equal(SyncCommandStatus.Conflict, results[0].Status);
        Assert.NotNull(results[0].ServerStateJson);
        Assert.Contains("isFinalized", results[0].ServerStateJson);
        Assert.Contains("قبلاً توسط کاربر دیگری", results[0].ErrorMessage);
    }

    [Fact]
    public void OfflineSyncEngine_CancelledSession_ReturnsRejected()
    {
        // Arrange
        var engine = new OfflineSyncEngine();
        var stateProvider = new DefaultSyncStateProvider();
        var sessionId = Guid.NewGuid();

        // Session was cancelled on server (e.g. holiday or weather)
        stateProvider.MarkCancelled(sessionId);

        var finalizeCommand = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.finalize",
            AggregateId: sessionId,
            PayloadJson: "{\"sessionNumber\":1}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-103");

        // Act
        var results = engine.ProcessCommands(_tenantId, new[] { finalizeCommand }, stateProvider);

        // Assert
        Assert.Single(results);
        Assert.Equal(SyncCommandStatus.Rejected, results[0].Status);
        Assert.Contains("لغو شده است", results[0].ErrorMessage);
    }

    [Fact]
    public void OfflineSyncEngine_PullChanges_ReturnsIncrementalDeltaWithNextCursor()
    {
        // Arrange
        var engine = new OfflineSyncEngine();

        var studentId1 = Guid.NewGuid();
        var studentId2 = Guid.NewGuid();
        var sessionId = Guid.NewGuid();

        engine.AppendServerChange("Student", studentId1, ChangeFeedAction.Upsert, "{\"name\":\"آراد بهتویی\"}");
        engine.AppendServerChange("Student", studentId2, ChangeFeedAction.Upsert, "{\"name\":\"سارا راد\"}");
        engine.AppendServerChange("Session", sessionId, ChangeFeedAction.Upsert, "{\"room\":\"102\"}");

        // Act 1: Initial Pull from sequence 0
        var (changes1, nextCursor1) = engine.PullChanges(_tenantId, cursorSequence: 0);

        Assert.Equal(3, changes1.Count);
        Assert.Equal(1003, nextCursor1);

        // Act 2: Append 1 more change and pull from last cursor
        var newSessionId = Guid.NewGuid();
        engine.AppendServerChange("Session", newSessionId, ChangeFeedAction.Upsert, "{\"room\":\"105\"}");

        var (changes2, nextCursor2) = engine.PullChanges(_tenantId, cursorSequence: nextCursor1);

        Assert.Single(changes2);
        Assert.Equal(newSessionId, changes2[0].EntityId);
        Assert.Equal(1004, nextCursor2);

        // Act 3: Pull with no new changes returns empty with unchanged cursor
        var (changes3, nextCursor3) = engine.PullChanges(_tenantId, cursorSequence: nextCursor2);
        Assert.Empty(changes3);
        Assert.Equal(nextCursor2, nextCursor3);
    }

    [Fact]
    public void OfflineSyncEngine_ProcessBatch_HandlesMixedAppliedDuplicateAndConflictCorrectly()
    {
        // Arrange
        var engine = new OfflineSyncEngine();
        var stateProvider = new DefaultSyncStateProvider();

        var appliedCmd1 = new SyncCommandEnvelope(Guid.NewGuid(), "student_note.save", Guid.NewGuid(), "{}", DateTime.UtcNow, "dev1");
        var appliedCmd2 = new SyncCommandEnvelope(Guid.NewGuid(), "form.submit", Guid.NewGuid(), "{}", DateTime.UtcNow, "dev1");

        // Pre-process appliedCmd1 to make it duplicate on next batch
        engine.ProcessCommands(_tenantId, new[] { appliedCmd1 }, stateProvider);

        var conflictSessionId = Guid.NewGuid();
        stateProvider.MarkFinalized(conflictSessionId);
        var conflictCmd = new SyncCommandEnvelope(Guid.NewGuid(), "attendance.finalize", conflictSessionId, "{}", DateTime.UtcNow, "dev1");

        var newValidCmd = new SyncCommandEnvelope(Guid.NewGuid(), "attendance.record", Guid.NewGuid(), "{}", DateTime.UtcNow, "dev1");

        var batch = new[] { appliedCmd1, appliedCmd2, conflictCmd, newValidCmd };

        // Act
        var results = engine.ProcessCommands(_tenantId, batch, stateProvider);

        // Assert
        Assert.Equal(4, results.Count);
        Assert.Equal(SyncCommandStatus.Duplicate, results[0].Status);
        Assert.Equal(SyncCommandStatus.Applied, results[1].Status);
        Assert.Equal(SyncCommandStatus.Conflict, results[2].Status);
        Assert.Equal(SyncCommandStatus.Applied, results[3].Status);
    }
}
