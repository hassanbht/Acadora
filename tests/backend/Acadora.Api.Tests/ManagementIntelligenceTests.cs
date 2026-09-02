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

public class ManagementIntelligenceTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public ManagementIntelligenceTests(AcadoraApiTestFactory factory)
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
    public async Task ExecutiveSummary_ReflectsRealInvoiceData_NotHardcodedSample()
    {
        var token = await GetAdminTokenAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var expense = Expense.Create(DbSeeder.DemoTenantId, "هزینه تست خلاصه اجرایی", ExpenseCategory.Other,
                Money.FromTomans(777_000), DateTime.UtcNow, Guid.NewGuid()).Value;
            db.Expenses.Add(expense);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/executive-summary", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        // اعداد hardcode قدیمی نباید در پاسخ باشند
        Assert.NotEqual(145_000_000, json.GetProperty("totalRevenueTomans").GetInt64());
        Assert.DoesNotContain("تصویرسازی دیجیتال پیشرفته", body);
        Assert.True(json.GetProperty("directExpensesTomans").GetInt64() >= 777_000);
    }

    [Fact]
    public async Task ChurnRiskAlerts_ReflectsRealAtRiskStudent_NotHardcodedNames()
    {
        var token = await GetAdminTokenAsync();
        Guid studentPersonId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var studentPerson = Person.Create(DbSeeder.DemoTenantId, "هنرجو", "تست‌ریسک", PersonType.Student,
                PhoneNumber.Create("09121230100").Value).Value;
            db.Persons.Add(studentPerson);
            studentPersonId = studentPerson.Id;

            var studentProfile = StudentProfile.Create(DbSeeder.DemoTenantId, studentPersonId, StudentStatus.Active).Value;
            db.StudentProfiles.Add(studentProfile);

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست ریسک", "BR-RISK", "آدرس", "02100000010").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌ریسک", PersonType.Teacher,
                PhoneNumber.Create("09121230101").Value).Value;
            db.Persons.Add(teacherPerson);

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست ریسک", "cat-risk-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست ریسک", "CRS-RISK", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست ریسک", "LVL-RISK", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست ریسک", "CLS-RISK", 5, 15, DateTime.UtcNow.AddDays(-30)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            var enrollment = Enrollment.Create(DbSeeder.DemoTenantId, studentPersonId, classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(3_000_000), 10).Value;
            enrollment.Confirm();
            db.Enrollments.Add(enrollment);

            // سه غیبت متوالی اخیر برای تحریک ریسک بالا
            for (var i = 1; i <= 3; i++)
            {
                var session = ClassSession.Create(DbSeeder.DemoTenantId, classGroup.Id, i,
                    DateTime.UtcNow.AddDays(-i), DateTime.UtcNow.AddDays(-i).AddHours(2), teacherPerson.Id).Value;
                db.ClassSessions.Add(session);
                await db.SaveChangesAsync();

                var record = new AttendanceRecord(DbSeeder.DemoTenantId, session.Id, studentPersonId,
                    AttendanceStatus.Absent, AttendanceChannelType.TeacherApp, null, 0, null, null, null);
                db.AttendanceRecords.Add(record);
            }

            // فاکتور با ۲۰ روز تاخیر پرداخت
            var invoice = Invoice.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), studentPersonId, "INV-RISK-0001").Value;
            invoice.AddItem("شهریان دوره تست ریسک", Money.FromTomans(3_000_000));
            invoice.Issue(DateTime.UtcNow.AddDays(-20));
            db.Invoices.Add(invoice);

            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/churn-risk-alerts", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var alert = json.EnumerateArray().FirstOrDefault(a => a.GetProperty("studentId").GetGuid() == studentPersonId);
        Assert.True(alert.ValueKind != JsonValueKind.Undefined, $"seeded at-risk student not found in response: {body}");
        Assert.True(alert.GetProperty("riskScore").GetInt32() >= 60);
        Assert.Equal(3, alert.GetProperty("consecutiveAbsences").GetInt32());

        // نام‌های hardcode قدیمی نباید در پاسخ ظاهر شوند
        Assert.DoesNotContain("کیان رضایی", body);
        Assert.DoesNotContain("سارا محمدی", body);
    }

    [Fact]
    public async Task NpsReport_ReflectsRealSurveyData_NotHardcodedSample()
    {
        var token = await GetAdminTokenAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var survey = CourseNpsSurvey.Submit(DbSeeder.DemoTenantId, Guid.NewGuid(), Guid.NewGuid(), 10).Value;
            db.CourseNpsSurveys.Add(survey);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/feedback/nps-report", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.True(json.GetProperty("totalResponses").GetInt32() >= 1);
        Assert.NotEqual(68, json.GetProperty("npsScore").GetInt32());
        Assert.DoesNotContain("استاد علیرضا بهرامی", body);
    }

    [Fact]
    public async Task TeacherPerformance_ReflectsRealSessionsRevenueAndFeedback()
    {
        var token = await GetAdminTokenAsync();
        Guid teacherPersonId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست عملکرد", "BR-PERF", "آدرس", "02100000020").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌عملکرد", PersonType.Teacher,
                PhoneNumber.Create("09121230102").Value).Value;
            db.Persons.Add(teacherPerson);
            teacherPersonId = teacherPerson.Id;

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست عملکرد", "cat-perf-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست عملکرد", "CRS-PERF", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست عملکرد", "LVL-PERF", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPersonId,
                "کلاس تست عملکرد", "CLS-PERF", 5, 15, DateTime.UtcNow.AddDays(-5)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            var session = ClassSession.Create(DbSeeder.DemoTenantId, classGroup.Id, 1,
                DateTime.UtcNow.AddDays(-2), DateTime.UtcNow.AddDays(-2).AddHours(2), teacherPersonId).Value;
            session.CompleteSession(DateTime.UtcNow.AddDays(-2).AddHours(2));
            db.ClassSessions.Add(session);

            var enrollment = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(9_999_000), 10).Value;
            enrollment.Confirm();
            db.Enrollments.Add(enrollment);

            var payslip = TeacherPayslip.Create(DbSeeder.DemoTenantId, teacherPersonId, Guid.NewGuid(), Guid.NewGuid(),
                TeacherPayrollModel.PerSession, Money.FromTomans(2_500_000), 4, 480, 0);
            db.TeacherPayslips.Add(payslip);

            var feedback = TeacherPrivateFeedback.Submit(DbSeeder.DemoTenantId, teacherPersonId, course.Id, classGroup.Id,
                Guid.NewGuid(), 5, 4, 5, 4, 5).Value;
            db.TeacherPrivateFeedbacks.Add(feedback);

            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/analytics/teacher-performance/{teacherPersonId}", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(teacherPersonId, json.GetProperty("teacherPersonId").GetGuid());
        Assert.Equal(1, json.GetProperty("heldSessionsCount").GetInt32());
        Assert.Equal(1, json.GetProperty("studentsCount").GetInt32());
        Assert.Equal(9_999_000, json.GetProperty("revenueGeneratedTomans").GetInt64());
        Assert.Equal(2_500_000, json.GetProperty("payrollAmountTomans").GetInt64());
        Assert.Equal(4.6, json.GetProperty("averageFeedbackRating").GetDouble(), 2);
        Assert.Equal(1, json.GetProperty("feedbackResponsesCount").GetInt32());
    }

    [Fact]
    public async Task CoursePerformance_ReflectsRealEnrollmentAndCapacity()
    {
        var token = await GetAdminTokenAsync();
        Guid courseId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست دوره", "BR-COURSE", "آدرس", "02100000030").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌دوره", PersonType.Teacher,
                PhoneNumber.Create("09121230103").Value).Value;
            db.Persons.Add(teacherPerson);

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست دوره", "cat-course-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست ظرفیت", "CRS-CAP", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            courseId = course.Id;
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست ظرفیت", "LVL-CAP", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست ظرفیت", "CLS-CAP", 5, 20, DateTime.UtcNow.AddDays(-5)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            var enrollment1 = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
            enrollment1.Confirm();
            var enrollment2 = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
            enrollment2.Confirm();
            db.Enrollments.AddRange(enrollment1, enrollment2);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/analytics/course-performance/{courseId}", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(courseId, json.GetProperty("courseId").GetGuid());
        Assert.Equal(2, json.GetProperty("enrollmentCount").GetInt32());
        Assert.Equal(20, json.GetProperty("capacity").GetInt32());
        Assert.Equal(10.0, json.GetProperty("utilizationPercent").GetDouble(), 2);
        Assert.Equal(2_000_000, json.GetProperty("grossRevenueTomans").GetInt64());
    }

    [Fact]
    public async Task GeneralFeedback_SubmitAndSummary_ReflectsRealData()
    {
        var token = await GetAdminTokenAsync();

        var submitRequest = Authorized(HttpMethod.Post, "/api/v1/feedback/general", token);
        submitRequest.Content = JsonContent.Create(new
        {
            targetType = (int)FeedbackTargetType.Academy,
            rating = 5,
            studentPersonId = Guid.NewGuid(),
            comment = "تجربه عالی"
        });
        var submitRes = await _client.SendAsync(submitRequest);
        Assert.Equal(HttpStatusCode.Created, submitRes.StatusCode);

        var summaryRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/feedback/general/summary", token));
        Assert.Equal(HttpStatusCode.OK, summaryRes.StatusCode);
        var body = await summaryRes.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var academyEntry = json.EnumerateArray().FirstOrDefault(e => e.GetProperty("targetType").GetString() == FeedbackTargetType.Academy.ToString());
        Assert.True(academyEntry.ValueKind != JsonValueKind.Undefined, $"academy feedback not found: {body}");
        Assert.True(academyEntry.GetProperty("responsesCount").GetInt32() >= 1);
        Assert.True(academyEntry.GetProperty("averageRating").GetDouble() > 0);
    }

    [Fact]
    public async Task GeneralFeedback_CourseTypeWithoutCourseOfferingId_ReturnsBadRequest()
    {
        var token = await GetAdminTokenAsync();

        var request = Authorized(HttpMethod.Post, "/api/v1/feedback/general", token);
        request.Content = JsonContent.Create(new
        {
            targetType = (int)FeedbackTargetType.Course,
            rating = 4,
            studentPersonId = Guid.NewGuid()
        });
        var res = await _client.SendAsync(request);

        Assert.Equal(HttpStatusCode.BadRequest, res.StatusCode);
    }
}
