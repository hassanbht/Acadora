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

namespace Acadora.Api.Tests;

public class ExecutiveAnalyticsTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public ExecutiveAnalyticsTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token) => new(method, url)
    {
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task CourseProfitability_ReflectsRealEnrollmentTuition_NotHardcodedSample()
    {
        var token = await GetAdminTokenAsync();
        Guid courseId, teacherPersonId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست سود", "BR-PROFIT", "آدرس", "02100000001").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌سود", PersonType.Teacher,
                PhoneNumber.Create("09121230088").Value).Value;
            db.Persons.Add(teacherPerson);
            teacherPersonId = teacherPerson.Id;

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست سود", "cat-profit-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست سود", "CRS-PROFIT", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            courseId = course.Id;
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست سود", "LVL-PROFIT", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);

            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPersonId,
                "کلاس تست سود", "CLS-PROFIT", 5, 15, DateTime.UtcNow.AddDays(-10)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            // مبلغ واقعی این ثبت‌نام کاملاً متفاوت از عدد ۳۶,۰۰۰,۰۰۰ تومان hardcode قدیمی است
            var enrollment = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(7_777_000), 10).Value;
            enrollment.Confirm();
            db.Enrollments.Add(enrollment);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/profitability/courses", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var courseEntry = json.EnumerateArray().FirstOrDefault(c => c.GetProperty("courseId").GetGuid() == courseId);
        Assert.True(courseEntry.ValueKind != JsonValueKind.Undefined, $"course not found in response: {body}");
        Assert.Equal(7_777_000, courseEntry.GetProperty("grossRevenueTomans").GetInt64());
        Assert.DoesNotContain("36000000", body);
    }

    [Fact]
    public async Task RoomUtilization_ReflectsRealBookedSessions_NotHardcodedFakeRoom()
    {
        var token = await GetAdminTokenAsync();
        Guid roomId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست اتاق", "BR-ROOM", "آدرس", "02100000002").Value;
            db.Branches.Add(branch);
            var room = Room.Create(DbSeeder.DemoTenantId, branch.Id, "اتاق تست", "RM-TEST", 20).Value;
            db.Rooms.Add(room);
            roomId = room.Id;

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌اتاق", PersonType.Teacher,
                PhoneNumber.Create("09121230099").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست اتاق", "cat-room-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست اتاق", "CRS-ROOM", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست اتاق", "LVL-ROOM", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست اتاق", "CLS-ROOM", 5, 15, DateTime.UtcNow.AddDays(-10), room.Id).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            var session = ClassSession.Create(DbSeeder.DemoTenantId, classGroup.Id, 1,
                DateTime.UtcNow.AddDays(-2), DateTime.UtcNow.AddDays(-2).AddHours(2), teacherPerson.Id, room.Id).Value;
            db.ClassSessions.Add(session);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/room-utilization", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var roomEntry = json.EnumerateArray().FirstOrDefault(r => r.GetProperty("roomId").GetGuid() == roomId);
        Assert.True(roomEntry.ValueKind != JsonValueKind.Undefined, $"room not found in response: {body}");
        Assert.Equal(2.0, roomEntry.GetProperty("weeklyBookedHours").GetDouble(), 2);
    }

    [Fact]
    public async Task Kpis_ReflectsRealInvoiceAndExpenseData_NotHardcodedSample()
    {
        var token = await GetAdminTokenAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var expense = Expense.Create(DbSeeder.DemoTenantId, "هزینه تست KPI", ExpenseCategory.Other,
                Money.FromTomans(123_000), DateTime.UtcNow, Guid.NewGuid()).Value;
            db.Expenses.Add(expense);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/kpis", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        // نباید هیچ‌کدام از اعداد hardcode قدیمی باشد
        Assert.NotEqual(120_000_000, json.GetProperty("totalRevenueTomans").GetInt64());
        Assert.True(json.GetProperty("directExpensesTomans").GetInt64() >= 123_000);
    }
}
