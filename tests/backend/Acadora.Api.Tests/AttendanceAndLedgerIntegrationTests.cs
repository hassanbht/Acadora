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

        // Phase 6 (§50): explicit seed — the demo seeder creates no classes/students (SEC-01), so "the first class in the
        // database" only existed when another test had created one first (order dependency).
        var classGroup = (await TestAcademicSeed.NewClassAsync(db, DbSeeder.DemoTenantId)).ClassGroup;

        var session = ClassSession.Create(
            classGroup.TenantId,
            classGroup.Id,
            new Random().Next(1000, 9999),
            DateTime.UtcNow,
            DateTime.UtcNow.AddHours(2),
            classGroup.TeacherPersonId).Value;
        db.ClassSessions.Add(session);
        await db.SaveChangesAsync();

        var student = await TestAcademicSeed.NewEnrolledStudentAsync(db, classGroup);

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

    [Fact]
    public async Task AttendanceCorrection_OnFinalizedSession_InsertsCompensatingCreditEntry()
    {
        await AuthenticateAsync();

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        // Phase 6 (§50): explicit seed — the demo seeder creates no classes/students (SEC-01), so "the first class in the
        // database" only existed when another test had created one first (order dependency).
        var classGroup = (await TestAcademicSeed.NewClassAsync(db, DbSeeder.DemoTenantId)).ClassGroup;

        var session = ClassSession.Create(
            classGroup.TenantId,
            classGroup.Id,
            new Random().Next(1000, 9999),
            DateTime.UtcNow,
            DateTime.UtcNow.AddHours(2),
            classGroup.TeacherPersonId).Value;
        db.ClassSessions.Add(session);
        await db.SaveChangesAsync();

        var student = await TestAcademicSeed.NewEnrolledStudentAsync(db, classGroup);

        // Ensure session is marked and confirmed
        var markPayload = new
        {
            StudentPersonId = student.Id,
            Status = AttendanceStatus.Present,
            Channel = AttendanceChannelType.TeacherApp,
            LateMinutes = 0,
            Notes = "حاضر اولیه"
        };
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/mark", markPayload);

        var confirmPayload = new
        {
            TeacherPersonId = session.TeacherPersonId,
            TopicsCovered = "مباحث روز",
            Notes = "تأییدیه"
        };
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/confirm", confirmPayload);
        await _client.PostAsync($"/api/v1/academic/attendance/sessions/{session.Id}/finalize", null);

        // Get the attendance record
        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var record = await readDb.AttendanceRecords.FirstOrDefaultAsync(r => r.ClassSessionId == session.Id && r.StudentPersonId == student.Id);
        Assert.NotNull(record);

        // Act: Correct attendance from Present to Absent (P1-024)
        var correctPayload = new
        {
            NewStatus = AttendanceStatus.Absent,
            Reason = "غیبت موجه با گواهی پزشکی — بازگشت اعتبار جلسه",
            LateMinutes = 0
        };

        var correctResp = await _client.PostAsJsonAsync($"/api/v1/academic/attendance/records/{record.Id}/correct", correctPayload);
        Assert.Equal(HttpStatusCode.OK, correctResp.StatusCode);

        // Assert: Database has Compensating Ledger Entry (+1 Credit Delta)
        using var verifyScope = _factory.Services.CreateScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<AppDbContext>();

        var correctionRecord = await verifyDb.AttendanceCorrections
            .FirstOrDefaultAsync(c => c.AttendanceRecordId == record.Id);
        Assert.NotNull(correctionRecord);
        Assert.Equal(AttendanceStatus.Present, correctionRecord.OldStatus);
        Assert.Equal(AttendanceStatus.Absent, correctionRecord.NewStatus);

        var refundLedgerEntry = await verifyDb.SessionCreditLedgers
            .Where(l => l.SessionId == session.Id && l.StudentId == student.Id && l.CreditDelta == 1)
            .FirstOrDefaultAsync();

        Assert.NotNull(refundLedgerEntry);
        Assert.Equal(1, refundLedgerEntry.CreditDelta);
    }
}
