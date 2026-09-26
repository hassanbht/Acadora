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
using Xunit;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 3: this test used to drive the retired <c>POST /api/v1/academic/enrollments/wizard</c> (client-trusted
/// discount, enrollment created as PendingPayment before any payment, invoice issued even when waitlisted). The same
/// end-to-end scenario — new minor student + guardian + class + installment invoice — now runs through the single
/// Registration API, and additionally asserts the Registration → payment → Enrollment transition.
/// </summary>
public class RegistrationWizardApiTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public RegistrationWizardApiTests(AcadoraApiTestFactory factory)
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
    public async Task RegistrationWizard_CompleteFlow_ShouldCreateStudentGuardianRegistrationInvoiceAndEnrollmentAfterPayment()
    {
        var token = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        // 1. Arrange a Course, Level and ClassGroup in the DB
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var branch = await db.Branches.FirstOrDefaultAsync(b => b.TenantId == DbSeeder.DemoTenantId && b.IsActive)
                     ?? db.Branches.Add(Branch.Create(DbSeeder.DemoTenantId, "شعبه مرکزی", "BR-CENTRAL").Value).Entity;

        var teacher = await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Teacher && p.TenantId == DbSeeder.DemoTenantId)
                      ?? db.Persons.Add(Person.Create(DbSeeder.DemoTenantId, "استاد", "رحیمی", PersonType.Teacher).Value).Entity;

        var course = Course.Create(
            DbSeeder.DemoTenantId,
            "خلاقیت و نقاشی دیجیتال کودکان",
            $"DIGI-KIDS-{Guid.NewGuid():N}"[..12],
            categoryId: null,
            description: "دوره تصویرگری دیجیتال",
            minAge: 7,
            maxAge: 14).Value;
        db.Courses.Add(course);

        var level = CourseLevel.Create(
            DbSeeder.DemoTenantId,
            course.Id,
            "مقدماتی ۱",
            "LVL-101",
            levelOrder: 1,
            sessionsCount: 12,
            tuition: Money.FromTomans(3_000_000),
            minAge: 7,
            maxAge: 14).Value;
        db.CourseLevels.Add(level);

        var classGroup = ClassGroup.Create(
            DbSeeder.DemoTenantId,
            branch.Id,
            level.Id,
            teacher.Id,
            $"کلاس تصویرسازی دیجیتال {Guid.NewGuid():N}"[..25],
            $"CLS-{Guid.NewGuid():N}"[..10],
            minCapacity: 5,
            maxCapacity: 15,
            startDateUtc: DateTime.UtcNow,
            totalPlannedSessions: 12).Value;
        db.ClassGroups.Add(classGroup);
        await db.SaveChangesAsync();

        // 2. One registration command (selections only — the server prices it).
        var payload = new
        {
            newStudent = new
            {
                firstName = $"امیرعلی_{Guid.NewGuid().ToString("N")[..4]}",
                lastName = "صادقی",
                mobile = $"0912{Random.Shared.Next(1000000, 9999999)}",
                birthDateUtc = DateTime.UtcNow.AddYears(-10)
            },
            guardian = new
            {
                firstName = "محمدرضا",
                lastName = "صادقی",
                mobile = $"0912{Random.Shared.Next(1000000, 9999999)}",
                relationship = "Father"
            },
            classGroupId = classGroup.Id,
            paymentPlan = "Installments",
            installmentCount = 3
        };

        using var req = new HttpRequestMessage(HttpMethod.Post, "/api/v1/registrations") { Content = JsonContent.Create(payload) };
        req.Headers.Add("Idempotency-Key", Guid.NewGuid().ToString());
        var res = await _client.SendAsync(req);
        Assert.Equal(HttpStatusCode.Created, res.StatusCode);
        var registration = await res.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal("PendingPayment", registration.GetProperty("status").GetString());
        Assert.Equal(30_000_000, registration.GetProperty("pricing").GetProperty("finalAmountRials").GetInt64());
        Assert.NotEqual(JsonValueKind.Null, registration.GetProperty("guardian").ValueKind);
        Assert.Equal(JsonValueKind.Null, registration.GetProperty("enrollment").ValueKind);
        var invoice = registration.GetProperty("invoice");
        var installments = invoice.GetProperty("installments").EnumerateArray().ToList();
        Assert.Equal(3, installments.Count);
        Assert.Equal(30_000_000, installments.Sum(i => i.GetProperty("amountRials").GetInt64()));

        // 3. First installment paid at the counter → Approved + Enrollment.
        var pay = await _client.PostAsJsonAsync($"/api/v1/finance/invoices/{invoice.GetProperty("id").GetGuid()}/payments",
            new { amountRials = installments[0].GetProperty("amountRials").GetInt64(), idempotencyKey = Guid.NewGuid().ToString() });
        Assert.Equal(HttpStatusCode.OK, pay.StatusCode);

        var detail = await _client.GetFromJsonAsync<JsonElement>($"/api/v1/registrations/{registration.GetProperty("id").GetGuid()}");
        Assert.Equal("Approved", detail.GetProperty("status").GetString());
        var enrollmentId = detail.GetProperty("enrollment").GetProperty("id").GetGuid();

        // 4. Enrollment detail and installment schedule resolve to this registration's invoice.
        var enrollment = await _client.GetFromJsonAsync<JsonElement>($"/api/v1/academic/enrollments/{enrollmentId}");
        Assert.Equal("Confirmed", enrollment.GetProperty("status").GetString());
        Assert.Equal(3, enrollment.GetProperty("invoice").GetProperty("installmentsCount").GetInt32());
    }
}
