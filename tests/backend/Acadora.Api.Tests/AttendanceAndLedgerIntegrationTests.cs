using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class AttendanceAndLedgerIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public AttendanceAndLedgerIntegrationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> AuthenticateAsync()
    {
        var loginPayload = new { Username = "admin", Password = "Admin@123456", Role = "AcademyOwner" };
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        response.EnsureSuccessStatusCode();

        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var token = body.GetProperty("accessToken").GetString();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return token!;
    }

    [Fact]
    public async Task Attendance_MarkAndFinalize_DebitsSessionCreditLedgerAndConfirmsSession()
    {
        await AuthenticateAsync();

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var session = await db.ClassSessions.FirstOrDefaultAsync();
        Assert.NotNull(session);

        var student = await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Student);
        Assert.NotNull(student);

        // 1. Mark attendance
        var markPayload = new
        {
            StudentPersonId = student.Id,
            Status = AttendanceStatus.Present,
            Channel = AttendanceChannelType.TeacherApp,
            LateMinutes = 0,
            Notes = "حاضر در کلاس"
        };

        var markResp = await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/mark", markPayload);
        Assert.Equal(HttpStatusCode.OK, markResp.StatusCode);

        // 2. Finalize without teacher confirmation MUST fail with 409 Conflict per Invariant #6
        var unconfirmedFinalizeResp = await _client.PostAsync($"/api/v1/academic/attendance/sessions/{session.Id}/finalize", null);
        Assert.Equal(HttpStatusCode.Conflict, unconfirmedFinalizeResp.StatusCode);

        // 3. Teacher confirms session
        var confirmPayload = new
        {
            TeacherPersonId = session.TeacherPersonId,
            TopicsCovered = "رنگ‌شناسی و پرسپکتیو دیجیتال",
            Notes = "تأییدیه استاد سپهری"
        };
        var confirmResp = await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/confirm", confirmPayload);
        Assert.Equal(HttpStatusCode.OK, confirmResp.StatusCode);

        // 4. Now Finalize succeeds
        var finalizeResp = await _client.PostAsync($"/api/v1/academic/attendance/sessions/{session.Id}/finalize", null);
        Assert.Equal(HttpStatusCode.OK, finalizeResp.StatusCode);

        // 5. Verify Database Invariant: SessionCreditLedger debited with -1
        using var verifyScope = _factory.Services.CreateScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<AppDbContext>();

        var ledgerEntry = await verifyDb.SessionCreditLedgers
            .FirstOrDefaultAsync(l => l.SessionId == session.Id && l.StudentId == student.Id);

        Assert.NotNull(ledgerEntry);
        Assert.Equal(-1, ledgerEntry.CreditDelta);

        // 6. Verify Teacher Session Confirmation exists
        var confirmation = await verifyDb.TeacherSessionConfirmations
            .FirstOrDefaultAsync(c => c.ClassSessionId == session.Id);

        Assert.NotNull(confirmation);
        Assert.Equal("تأییدیه استاد سپهری", confirmation.Notes);
    }
}
