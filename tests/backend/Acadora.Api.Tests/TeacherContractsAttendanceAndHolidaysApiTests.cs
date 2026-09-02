using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class TeacherContractsAttendanceAndHolidaysApiTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public TeacherContractsAttendanceAndHolidaysApiTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> LoginAdminAsync()
    {
        var res = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        res.EnsureSuccessStatusCode();
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        return body.GetProperty("accessToken").GetString()!;
    }

    [Fact]
    public async Task TeacherContracts_And_Payroll_Workflow_Succeeds()
    {
        var token = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var teacher = await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Teacher && p.TenantId == DbSeeder.DemoTenantId)
                      ?? db.Persons.Add(Person.Create(DbSeeder.DemoTenantId, "استاد", "علوی", PersonType.Teacher).Value).Entity;
        await db.SaveChangesAsync();

        // 1. Create Teacher Contract
        var contractRes = await _client.PostAsJsonAsync("/api/v1/finance/payroll/contracts", new
        {
            TeacherPersonId = teacher.Id,
            Model = 2, // PerSession
            PerSessionRateRials = 4_000_000, // 400,000 Tomans
            Iban = "IR1200000000000000000000"
        });
        Assert.Equal(HttpStatusCode.Created, contractRes.StatusCode);

        // 2. Create Payroll Period
        var startUtc = DateTime.UtcNow.AddDays(-30);
        var endUtc = DateTime.UtcNow.AddDays(1);
        var periodRes = await _client.PostAsJsonAsync("/api/v1/finance/payroll/periods", new
        {
            JalaliYear = 1405,
            JalaliMonth = 6,
            Title = "حقوق شهریور ۱۴۰۵",
            StartDateUtc = startUtc,
            EndDateUtc = endUtc
        });
        Assert.Equal(HttpStatusCode.Created, periodRes.StatusCode);
        var periodJson = await periodRes.Content.ReadFromJsonAsync<JsonElement>();
        var periodId = periodJson.GetProperty("id").GetGuid();

        // 3. Generate Payroll (Real sessions evaluation with Rule 12 confirmation gate)
        var calcRes = await _client.PostAsJsonAsync("/api/v1/finance/payroll/generate", new
        {
            TeacherPersonId = teacher.Id,
            PayrollPeriodId = periodId
        });
        Assert.Equal(HttpStatusCode.OK, calcRes.StatusCode);
        var calcJson = await calcRes.Content.ReadFromJsonAsync<JsonElement>();
        var payslipId = calcJson.GetProperty("id").GetGuid();

        // 4. Approve and Pay Payslip
        var approveRes = await _client.PostAsync($"/api/v1/finance/payroll/payslips/{payslipId}/approve", null);
        Assert.Equal(HttpStatusCode.OK, approveRes.StatusCode);

        var payRes = await _client.PostAsync($"/api/v1/finance/payroll/payslips/{payslipId}/pay", null);
        Assert.Equal(HttpStatusCode.OK, payRes.StatusCode);
    }

    [Fact]
    public async Task QuickMarkAll_Attendance_And_SafetyAlerts_Lifecycle_Succeeds()
    {
        var token = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var branch = await db.Branches.FirstOrDefaultAsync(b => b.TenantId == DbSeeder.DemoTenantId)
                     ?? db.Branches.Add(Branch.Create(DbSeeder.DemoTenantId, "شعبه مرکزی", "BR-101").Value).Entity;

        var teacher = await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Teacher && p.TenantId == DbSeeder.DemoTenantId)
                      ?? db.Persons.Add(Person.Create(DbSeeder.DemoTenantId, "استاد", "کریمی", PersonType.Teacher).Value).Entity;

        var student = Person.Create(DbSeeder.DemoTenantId, "آرتین", "رادمنش", PersonType.Student).Value;
        db.Persons.Add(student);

        var course = Course.Create(DbSeeder.DemoTenantId, "خوشنویسی و خط تحریری", "CAL-101", null, "").Value;
        db.Courses.Add(course);

        var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "مقدماتی", "LVL-1", 1, 10, Money.FromTomans(2_000_000)).Value;
        db.CourseLevels.Add(level);

        var classGroup = ClassGroup.Create(
            DbSeeder.DemoTenantId,
            branch.Id,
            level.Id,
            teacher.Id,
            "کلاس خط تحریری ۱",
            "CLS-CAL",
            minCapacity: 5,
            maxCapacity: 15,
            startDateUtc: DateTime.UtcNow,
            totalPlannedSessions: 10).Value;
        db.ClassGroups.Add(classGroup);

        var enrollment = Enrollment.Create(
            DbSeeder.DemoTenantId,
            student.Id,
            classGroup.Id,
            EnrollmentType.FullCourse,
            Money.FromTomans(2_000_000),
            totalSessions: 10).Value;
        enrollment.Confirm();
        db.Enrollments.Add(enrollment);

        // Session scheduled start was 15 minutes ago (triggers AbsentWithoutNotice rule)
        var session = ClassSession.Create(
            DbSeeder.DemoTenantId,
            classGroup.Id,
            1,
            DateTime.UtcNow.AddMinutes(-15),
            DateTime.UtcNow.AddMinutes(75),
            teacher.Id).Value;
        db.ClassSessions.Add(session);

        await db.SaveChangesAsync();

        // 1. Quick mark all attendance with student absent
        var quickMarkRes = await _client.PostAsJsonAsync($"/api/v1/academic/attendance/sessions/{session.Id}/quick-mark-all", new
        {
            AbsentStudentIds = new[] { student.Id },
            TopicsCovered = "قواعد اتصالات حروف و مفردات",
            ConfirmSession = true
        });
        Assert.Equal(HttpStatusCode.OK, quickMarkRes.StatusCode);
        var quickJson = await quickMarkRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1, quickJson.GetProperty("absentCount").GetInt32());
        Assert.Equal(1, quickJson.GetProperty("safetyAlertsRaised").GetInt32());

        // 2. Query Safety Alerts
        var alertsRes = await _client.GetAsync($"/api/v1/academic/safety-alerts?studentPersonId={student.Id}");
        Assert.Equal(HttpStatusCode.OK, alertsRes.StatusCode);
        var alerts = await alertsRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        Assert.NotEmpty(alerts!);
        var alertId = alerts![0].GetProperty("id").GetGuid();

        // 3. Acknowledge and Resolve Safety Alert
        var ackRes = await _client.PostAsJsonAsync($"/api/v1/academic/safety-alerts/{alertId}/acknowledge", new { Notes = "رویت شد" });
        Assert.Equal(HttpStatusCode.OK, ackRes.StatusCode);

        var resolveRes = await _client.PostAsJsonAsync($"/api/v1/academic/safety-alerts/{alertId}/resolve", new
        {
            ResolutionNotes = "با ولی تماس گرفته شد؛ اعلام شد با تأخیر حرکت کرده‌اند."
        });
        Assert.Equal(HttpStatusCode.OK, resolveRes.StatusCode);
    }

    [Fact]
    public async Task Holidays_CRUD_Cycle_Succeeds()
    {
        var token = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        // 1. Create Holiday
        var createRes = await _client.PostAsJsonAsync("/api/v1/academic/holidays", new
        {
            Date = "2026-03-21",
            Title = "عید نوروز باستانی",
            IsOfficial = true
        });
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var created = await createRes.Content.ReadFromJsonAsync<JsonElement>();
        var holidayId = created.GetProperty("id").GetGuid();

        // 2. List Holidays
        var listRes = await _client.GetAsync("/api/v1/academic/holidays");
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);

        // 3. Delete Holiday
        var deleteRes = await _client.DeleteAsync($"/api/v1/academic/holidays/{holidayId}");
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);
    }
}
