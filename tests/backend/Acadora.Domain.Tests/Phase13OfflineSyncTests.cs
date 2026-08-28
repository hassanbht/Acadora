using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

/// جانشین ISyncStateProvider واقعی (EfSyncStateProvider که در Infrastructure و به AppDbContext وابسته است)
/// برای تست خالص منطق تصمیم‌گیری OfflineSyncEngine بدون نیاز به دیتابیس.
public sealed class FakeSyncStateProvider : ISyncStateProvider
{
    private readonly HashSet<Guid> _finalized = new();
    private readonly HashSet<Guid> _cancelled = new();

    public void MarkFinalized(Guid sessionId) => _finalized.Add(sessionId);
    public void MarkCancelled(Guid sessionId) => _cancelled.Add(sessionId);

    public Task<bool> IsSessionFinalizedAsync(Guid sessionId) => Task.FromResult(_finalized.Contains(sessionId));
    public Task<bool> IsSessionCancelledAsync(Guid sessionId) => Task.FromResult(_cancelled.Contains(sessionId));

    public Task<string> GetSessionServerStateJsonAsync(Guid sessionId)
    {
        if (_finalized.Contains(sessionId))
            return Task.FromResult("{\"isFinalized\":true,\"status\":\"Finalized\"}");
        if (_cancelled.Contains(sessionId))
            return Task.FromResult("{\"isCancelled\":true,\"status\":\"Cancelled\"}");
        return Task.FromResult("{\"status\":\"Scheduled\"}");
    }
}

public class Phase13OfflineSyncTests
{
    [Fact]
    public async Task ProcessCommandAsync_NormalCommand_ReturnsApplied()
    {
        var engine = new OfflineSyncEngine();
        var stateProvider = new FakeSyncStateProvider();

        var envelope = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.record",
            AggregateId: Guid.NewGuid(),
            PayloadJson: "{\"studentId\":\"" + Guid.NewGuid() + "\",\"status\":\"Present\"}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-101");

        var result = await engine.ProcessCommandAsync(envelope, stateProvider);

        Assert.Equal(SyncCommandStatus.Applied, result.Status);
    }

    [Fact]
    public async Task ProcessCommandAsync_AttendanceFinalize_ReturnsConflictWhenAlreadyFinalizedOnServer()
    {
        var engine = new OfflineSyncEngine();
        var stateProvider = new FakeSyncStateProvider();
        var sessionId = Guid.NewGuid();

        // Server already finalized this session via the real REST path
        stateProvider.MarkFinalized(sessionId);

        var finalizeCommand = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.finalize",
            AggregateId: sessionId,
            PayloadJson: "{\"sessionNumber\":4}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-102");

        var result = await engine.ProcessCommandAsync(finalizeCommand, stateProvider);

        Assert.Equal(SyncCommandStatus.Conflict, result.Status);
        Assert.NotNull(result.ServerStateJson);
        Assert.Contains("isFinalized", result.ServerStateJson);
        Assert.Contains("قبلاً توسط کاربر دیگری", result.ErrorMessage);
    }

    [Fact]
    public async Task ProcessCommandAsync_AttendanceFinalize_ReturnsRejectedWhenSessionCancelledOnServer()
    {
        var engine = new OfflineSyncEngine();
        var stateProvider = new FakeSyncStateProvider();
        var sessionId = Guid.NewGuid();

        stateProvider.MarkCancelled(sessionId);

        var finalizeCommand = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.finalize",
            AggregateId: sessionId,
            PayloadJson: "{\"sessionNumber\":1}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-103");

        var result = await engine.ProcessCommandAsync(finalizeCommand, stateProvider);

        Assert.Equal(SyncCommandStatus.Rejected, result.Status);
        Assert.Contains("لغو شده است", result.ErrorMessage);
    }

    [Fact]
    public async Task ProcessCommandAsync_AttendanceFinalize_ReturnsAppliedWhenSessionStillScheduledOnServer()
    {
        var engine = new OfflineSyncEngine();
        var stateProvider = new FakeSyncStateProvider();
        var sessionId = Guid.NewGuid();

        var finalizeCommand = new SyncCommandEnvelope(
            CommandId: Guid.NewGuid(),
            CommandType: "attendance.finalize",
            AggregateId: sessionId,
            PayloadJson: "{\"sessionNumber\":2}",
            ClientCreatedAtUtc: DateTime.UtcNow,
            DeviceId: "tablet-teacher-104");

        var result = await engine.ProcessCommandAsync(finalizeCommand, stateProvider);

        Assert.Equal(SyncCommandStatus.Applied, result.Status);
    }
}
