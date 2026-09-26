using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// P1-057: قبلاً هیچ trigger واقعی برای اعلان‌های پایه (غیبت/تأخیر/لغو کلاس) وجود نداشت —
/// نه NotificationEngine صدا زده می‌شد و نه چیزی در NotificationMessages ذخیره می‌شد.
/// </summary>
public class NotificationTriggersTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public NotificationTriggersTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> AuthenticateAsync()
    {
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var token = body.GetProperty("accessToken").GetString()!;
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return token;
    }

    [Fact]
    public async Task FinalizeSession_WithAbsentAndLateStudents_NotifiesStudentsAndGuardians()
    {
        await AuthenticateAsync();

        Guid sessionId, presentStudentId, absentStudentId, lateStudentId, guardianOfAbsentId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            // Phase 6 (§50): explicit class instead of "the first class in the database" (none is seeded — SEC-01).
            var classGroup = (await TestAcademicSeed.NewClassAsync(db, DbSeeder.DemoTenantId)).ClassGroup;

            var session = ClassSession.Create(classGroup.TenantId, classGroup.Id, new Random().Next(10000, 99999),
                DateTime.UtcNow, DateTime.UtcNow.AddHours(2), classGroup.TeacherPersonId).Value;
            db.ClassSessions.Add(session);
            sessionId = session.Id;

            var present = Person.Create(classGroup.TenantId, "حاضر", "تست‌اعلان", PersonType.Student,
                PhoneNumber.Create("09121112201").Value).Value;
            var absent = Person.Create(classGroup.TenantId, "غایب", "تست‌اعلان", PersonType.Student,
                PhoneNumber.Create("09121112202").Value).Value;
            var late = Person.Create(classGroup.TenantId, "متأخر", "تست‌اعلان", PersonType.Student,
                PhoneNumber.Create("09121112203").Value).Value;
            var guardian = Person.Create(classGroup.TenantId, "ولی", "تست‌اعلان", PersonType.Guardian,
                PhoneNumber.Create("09121112204").Value).Value;
            db.Persons.AddRange(present, absent, late, guardian);
            presentStudentId = present.Id;
            absentStudentId = absent.Id;
            lateStudentId = late.Id;
            guardianOfAbsentId = guardian.Id;

            db.GuardianStudentLinks.Add(GuardianStudentLink.Create(classGroup.TenantId, guardian.Id, absent.Id));
            // Phase 6: attendance is taken for the class roster (Class → Session → Enrollment → Attendance); the
            // students must be enrolled — the removed demo seed used to provide an enrolled roster.
            foreach (var s in new[] { present, absent, late })
            {
                var enrollment = Enrollment.Create(classGroup.TenantId, s.Id, classGroup.Id,
                    EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
                enrollment.Confirm();
                db.Enrollments.Add(enrollment);
            }
            await db.SaveChangesAsync();
        }

        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{sessionId}/mark",
            new { StudentPersonId = presentStudentId, Status = AttendanceStatus.Present, Channel = AttendanceChannelType.TeacherApp, LateMinutes = 0 });
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{sessionId}/mark",
            new { StudentPersonId = absentStudentId, Status = AttendanceStatus.Absent, Channel = AttendanceChannelType.TeacherApp, LateMinutes = 0 });
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{sessionId}/mark",
            new { StudentPersonId = lateStudentId, Status = AttendanceStatus.Late, Channel = AttendanceChannelType.TeacherApp, LateMinutes = 12 });

        Guid teacherPersonId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            teacherPersonId = (await db.ClassSessions.FirstAsync(s => s.Id == sessionId)).TeacherPersonId;
        }
        await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{sessionId}/confirm",
            new { TeacherPersonId = teacherPersonId, TopicsCovered = "تست", Notes = "تأیید تست" });

        var finalizeRes = await _client.PostAsync($"/api/v1/academic/attendance/sessions/{sessionId}/finalize", null);
        Assert.Equal(HttpStatusCode.OK, finalizeRes.StatusCode);

        using var verifyScope = _factory.Services.CreateScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var messages = await verifyDb.NotificationMessages
            .Where(m => m.TemplateKey == "attendance.absent_or_late")
            .ToListAsync();

        Assert.Contains(messages, m => m.RecipientPersonId == absentStudentId && m.Body.Contains("غیبت"));
        Assert.Contains(messages, m => m.RecipientPersonId == guardianOfAbsentId && m.Body.Contains("غیبت"));
        Assert.Contains(messages, m => m.RecipientPersonId == lateStudentId && m.Body.Contains("12"));
        Assert.DoesNotContain(messages, m => m.RecipientPersonId == presentStudentId);
    }

    [Fact]
    public async Task CancelSession_NotifiesEnrolledStudentsAndGuardians()
    {
        var token = await AuthenticateAsync();

        Guid sessionId, studentId, guardianId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            // Phase 6 (§50): explicit class instead of "the first class in the database" (none is seeded — SEC-01).
            var classGroup = (await TestAcademicSeed.NewClassAsync(db, DbSeeder.DemoTenantId)).ClassGroup;

            var session = ClassSession.Create(classGroup.TenantId, classGroup.Id, new Random().Next(10000, 99999),
                DateTime.UtcNow.AddDays(1), DateTime.UtcNow.AddDays(1).AddHours(2), classGroup.TeacherPersonId).Value;
            db.ClassSessions.Add(session);
            sessionId = session.Id;

            var student = Person.Create(classGroup.TenantId, "هنرجو", "تست‌لغو", PersonType.Student,
                PhoneNumber.Create("09121112205").Value).Value;
            var guardian = Person.Create(classGroup.TenantId, "ولی", "تست‌لغو", PersonType.Guardian,
                PhoneNumber.Create("09121112206").Value).Value;
            db.Persons.AddRange(student, guardian);
            studentId = student.Id;
            guardianId = guardian.Id;
            db.GuardianStudentLinks.Add(GuardianStudentLink.Create(classGroup.TenantId, guardian.Id, student.Id));

            var enrollment = Enrollment.Create(classGroup.TenantId, student.Id, classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
            enrollment.Confirm();
            db.Enrollments.Add(enrollment);

            await db.SaveChangesAsync();
        }

        var cancelRes = await _client.PostAsJsonAsync($"/api/v1/academic/classes/sessions/{sessionId}/cancel",
            new { Reason = "بیماری مدرس" });
        Assert.Equal(HttpStatusCode.OK, cancelRes.StatusCode);

        using var verifyScope = _factory.Services.CreateScope();
        var verifyDb = verifyScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var messages = await verifyDb.NotificationMessages
            .Where(m => m.TemplateKey == "session.cancelled")
            .ToListAsync();

        Assert.Contains(messages, m => m.RecipientPersonId == studentId && m.Body.Contains("بیماری مدرس"));
        Assert.Contains(messages, m => m.RecipientPersonId == guardianId);
    }
}
