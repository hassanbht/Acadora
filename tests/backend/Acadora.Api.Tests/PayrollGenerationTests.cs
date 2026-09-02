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

public class PayrollGenerationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public PayrollGenerationTests(AcadoraApiTestFactory factory)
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

    [Fact]
    public async Task GeneratePayroll_UsesRealFinalizedConfirmedSessions_NotFakeSampleData()
    {
        var token = await GetAdminTokenAsync();
        Guid teacherPersonId, periodId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var clock = scope.ServiceProvider.GetRequiredService<IClock>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست حقوق", "BR-PAYROLL", "آدرس تست", "02100000000").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌حقوق", PersonType.Teacher,
                PhoneNumber.Create("09121230077").Value).Value;
            db.Persons.Add(teacherPerson);
            teacherPersonId = teacherPerson.Id;

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست", "cat-payroll-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست حقوق", "CRS-PAYROLL", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست", "LVL-PAYROLL", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);

            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPersonId,
                "کلاس تست حقوق", "CLS-PAYROLL", 5, 15, DateTime.UtcNow.AddDays(-30)).Value;
            db.ClassGroups.Add(classGroup);

            var contract = TeacherPayrollContract.Create(DbSeeder.DemoTenantId, teacherPersonId,
                TeacherPayrollModel.PerSession, perSessionRate: Money.FromTomans(500_000)).Value;
            db.TeacherPayrollContracts.Add(contract);

            var period = TeacherPayrollPeriod.Create(DbSeeder.DemoTenantId, 1405, 6,
                "دوره تست", DateTime.UtcNow.AddDays(-15), DateTime.UtcNow.AddDays(15)).Value;
            db.TeacherPayrollPeriods.Add(period);
            periodId = period.Id;

            // جلسه ۱: Finalized + Confirmed → باید در محاسبه حساب شود
            var session1 = ClassSession.Create(DbSeeder.DemoTenantId, classGroup.Id, 1,
                DateTime.UtcNow.AddDays(-5), DateTime.UtcNow.AddDays(-5).AddMinutes(90), teacherPersonId).Value;
            session1.StartSession(clock.UtcNow.AddDays(-5));
            db.ClassSessions.Add(session1);
            db.AttendanceRecords.Add(new AttendanceRecord(DbSeeder.DemoTenantId, session1.Id, Guid.NewGuid(),
                AttendanceStatus.Present, AttendanceChannelType.TeacherApp, null, 0, null, null, null));
            await db.SaveChangesAsync();
            session1.FinalizeSession(clock);
            db.TeacherSessionConfirmations.Add(new TeacherSessionConfirmation(DbSeeder.DemoTenantId, session1.Id, teacherPersonId, "مبحث ۱", null));
            await db.SaveChangesAsync();

            // جلسه ۲: Finalized ولی Confirmed نیست → نباید در مبلغ حساب شود
            var session2 = ClassSession.Create(DbSeeder.DemoTenantId, classGroup.Id, 2,
                DateTime.UtcNow.AddDays(-3), DateTime.UtcNow.AddDays(-3).AddMinutes(90), teacherPersonId).Value;
            session2.StartSession(clock.UtcNow.AddDays(-3));
            db.ClassSessions.Add(session2);
            await db.SaveChangesAsync();
            // توجه: بدون TeacherSessionConfirmation، finalize طبق قانون #۶ باید رد شود —
            // برای این تست مستقیماً وضعیت را از طریق attendance finalize واقعی رد نمی‌کنیم،
            // فقط جلسه Scheduled/Started باقی می‌ماند تا در فیلتر Status==Finalized اصلاً نیاید.
        }

        var generateRes = await _client.SendAsync(new HttpRequestMessage(HttpMethod.Post, "/api/v1/finance/payroll/generate")
        {
            Content = JsonContent.Create(new { teacherPersonId, payrollPeriodId = periodId }),
            Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
        });

        var body = await generateRes.Content.ReadAsStringAsync();
        Assert.True(generateRes.StatusCode == HttpStatusCode.OK, $"Status={generateRes.StatusCode} Body={body}");
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(teacherPersonId, json.GetProperty("teacherPersonId").GetGuid());
        Assert.Equal(1, json.GetProperty("confirmedSessions").GetInt32()); // فقط جلسه ۱
        Assert.Equal(500_000, json.GetProperty("grossAmountTomans").GetInt64()); // نرخ واقعی قرارداد × ۱ جلسه تأییدشده

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var payslip = await readDb.TeacherPayslips.FirstOrDefaultAsync(p => p.TeacherPersonId == teacherPersonId && p.PayrollPeriodId == periodId);
        Assert.NotNull(payslip);
        Assert.Equal(500_000, payslip!.GrossAmount.ToTomans());
    }
}
