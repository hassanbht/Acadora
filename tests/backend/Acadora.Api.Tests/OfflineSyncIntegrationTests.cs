using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class OfflineSyncIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public OfflineSyncIntegrationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task AuthenticateAsync()
    {
        var loginPayload = new { Username = "admin", Password = "Admin@123456", Role = "AcademyOwner" };
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        response.EnsureSuccessStatusCode();

        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var token = body.GetProperty("accessToken").GetString();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
    }

    [Fact]
    public async Task PushCommands_SameCommandIdTwice_ReturnsDuplicateOnSecondCallAndPersistsOnlyOneLogRow()
    {
        await AuthenticateAsync();

        // Phase 2 (P1): this test used to push "attendance.record" for a random, non-existent session and expected
        // "Applied" — the server answered Applied for every command without writing anything. Commands are now really
        // applied and validated, so the command targets a real session with an enrolled student. The idempotency
        // assertions (second push = Duplicate, one log row) are unchanged.
        Guid sessionId, studentId;
        using (var seedScope = _factory.Services.CreateScope())
        {
            var seedDb = seedScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = await seedDb.Branches.FirstAsync();
            var classGroup = Acadora.Modules.Academic.Domain.ClassGroup.Create(
                branch.TenantId, branch.Id, Guid.NewGuid(), Guid.NewGuid(), "کلاس همگام‌سازی", "SYNC-" + Guid.NewGuid().ToString("N")[..4],
                1, 10, DateTime.UtcNow.AddDays(-7)).Value;
            seedDb.ClassGroups.Add(classGroup);
            var session = Acadora.Modules.Academic.Domain.ClassSession.Create(
                classGroup.TenantId, classGroup.Id, new Random().Next(100000, 999999),
                DateTime.UtcNow.AddMinutes(5), DateTime.UtcNow.AddHours(1), classGroup.TeacherPersonId).Value;
            seedDb.ClassSessions.Add(session);
            var student = Acadora.Modules.Core.Domain.Person.Create(
                classGroup.TenantId, "همگام", "آزمون", Acadora.Modules.Core.Domain.PersonType.Student).Value;
            seedDb.Persons.Add(student);
            seedDb.Enrollments.Add(Acadora.Modules.Academic.Domain.Enrollment.Create(
                classGroup.TenantId, student.Id, classGroup.Id, Acadora.Modules.Academic.Domain.EnrollmentType.FullCourse,
                Acadora.SharedKernel.Money.FromTomans(100_000), 10).Value);
            await seedDb.SaveChangesAsync();
            sessionId = session.Id;
            studentId = student.Id;
        }

        var commandId = Guid.NewGuid();
        var payload = new
        {
            DeviceId = "tablet-teacher-201",
            Commands = new[]
            {
                new
                {
                    CommandId = commandId,
                    CommandType = "attendance.record",
                    AggregateId = (Guid?)sessionId,
                    PayloadJson = "{\"studentPersonId\":\"" + studentId + "\",\"status\":\"Present\"}",
                    ClientCreatedAtUtc = DateTime.UtcNow,
                    DeviceId = "tablet-teacher-201",
                    BaseVersion = 1,
                    AttemptsCount = 0
                }
            }
        };

        var firstResp = await _client.PostAsJsonAsync("/api/v1/sync/commands", payload);
        Assert.Equal(HttpStatusCode.OK, firstResp.StatusCode);
        var firstBody = await firstResp.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1, firstBody.GetProperty("appliedCount").GetInt32());

        var secondResp = await _client.PostAsJsonAsync("/api/v1/sync/commands", payload);
        Assert.Equal(HttpStatusCode.OK, secondResp.StatusCode);
        var secondBody = await secondResp.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1, secondBody.GetProperty("duplicateCount").GetInt32());

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var logCount = await db.SyncCommandLogs.CountAsync(c => c.CommandId == commandId);
        Assert.Equal(1, logCount);
    }

    [Fact]
    public async Task PullChanges_AfterAttendanceFinalize_ReturnsChangeAndAdvancesCursor()
    {
        await AuthenticateAsync();

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var classGroup = await db.ClassGroups.FirstOrDefaultAsync();
        Assert.NotNull(classGroup);

        var session = Acadora.Modules.Academic.Domain.ClassSession.Create(
            classGroup.TenantId,
            classGroup.Id,
            new Random().Next(10000, 99999),
            DateTime.UtcNow,
            DateTime.UtcNow.AddHours(2),
            classGroup.TeacherPersonId).Value;
        db.ClassSessions.Add(session);
        await db.SaveChangesAsync();

        var student = await db.Persons.FirstOrDefaultAsync(p => p.Type == Acadora.Modules.Core.Domain.PersonType.Student);
        Assert.NotNull(student);

        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/mark", new
        {
            StudentPersonId = student.Id,
            Status = Acadora.Modules.Academic.Domain.AttendanceStatus.Present,
            Channel = Acadora.Modules.Core.Domain.AttendanceChannelType.TeacherApp,
            LateMinutes = 0,
            Notes = "حاضر"
        });
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/confirm", new
        {
            TeacherPersonId = session.TeacherPersonId,
            TopicsCovered = "مبحث تست همگام‌سازی",
            Notes = "تأییدیه"
        });
        var finalizeResp = await _client.PostAsync($"/api/v1/academic/attendance/sessions/{session.Id}/finalize", null);
        Assert.Equal(HttpStatusCode.OK, finalizeResp.StatusCode);

        var pullResp = await _client.GetAsync("/api/v1/sync/pull?cursor=0&limit=50");
        Assert.Equal(HttpStatusCode.OK, pullResp.StatusCode);
        var pullBody = await pullResp.Content.ReadFromJsonAsync<JsonElement>();

        var changes = pullBody.GetProperty("changes").EnumerateArray().ToList();
        Assert.Contains(changes, c => c.GetProperty("entityId").GetGuid() == session.Id && c.GetProperty("entityType").GetString() == "ClassSession");
        Assert.True(pullBody.GetProperty("nextCursor").GetInt64() > 0);
    }
}
