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
    public async Task RegistrationWizard_CompleteFlow_ShouldCreateStudentGuardianClassEnrollmentInvoiceAndContract()
    {
        var token = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        // 1. Arrange a Course, Level and ClassGroup in the DB
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var branch = await db.Branches.FirstOrDefaultAsync(b => b.TenantId == DbSeeder.DemoTenantId)
                     ?? db.Branches.Add(Branch.Create(DbSeeder.DemoTenantId, "شعبه مرکزی", "BR-CENTRAL").Value).Entity;

        var teacher = await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Teacher && p.TenantId == DbSeeder.DemoTenantId)
                      ?? db.Persons.Add(Person.Create(DbSeeder.DemoTenantId, "استاد", "رحیمی", PersonType.Teacher).Value).Entity;

        var course = Course.Create(
            DbSeeder.DemoTenantId,
            "خلاقیت و نقاشی دیجیتال کودکان",
            $"DIGI-KIDS-{Guid.NewGuid():N}"[..12],
            categoryId: null,
            description: "دوره تصویرگری دیجیتال").Value;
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

        // 2. Prepare EnrollmentWizardDto payload
        var uniqueSuffix = Guid.NewGuid().ToString("N")[..4];
        var nationalCode = "0077993047"; // Valid Iran Modulo 11 National Code
        var mobile = $"0912{Random.Shared.Next(1000000, 9999999)}";

        var wizardPayload = new
        {
            student = new
            {
                firstName = $"امیرعلی_{uniqueSuffix}",
                lastName = "صادقی",
                mobile = mobile,
                nationalCode = nationalCode,
                birthDateUtc = DateTime.UtcNow.AddYears(-10),
                schoolName = "دبستان رشد نو",
                gradeLevel = "چهارم ابتدایی",
                allergies = "ندارد",
                specialNeeds = "نیاز به توجه ویژه در آموزش کار با قلم نوری"
            },
            guardian = new
            {
                firstName = "محمدرضا",
                lastName = "صادقی",
                mobile = $"0912{Random.Shared.Next(1000000, 9999999)}",
                nationalCode = "۰۰۷۷۹۹۳۰۴۷",
                relationship = "پدر",
                hasFinancialAccess = true,
                hasEducationalAccess = true,
                canPickup = true,
                isEmergencyContact = true,
                canConsentMedia = true,
                priorityOrder = 1
            },
            classGroupId = classGroup.Id,
            payment = new
            {
                isInstallment = true,
                installmentCount = 3,
                discountRials = 2_000_000, // 200,000 Tomans discount
                paymentMethod = "pos",
                paymentRefNumber = "REF-1405-POS-01"
            },
            contract = new
            {
                rulesAccepted = true,
                conductAccepted = true,
                parentSignatureBase64 = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
                studentSignatureBase64 = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
            }
        };

        // 3. Act: Post to /wizard
        var wizardRes = await _client.PostAsJsonAsync("/api/v1/academic/enrollments/wizard", wizardPayload);
        Assert.Equal(HttpStatusCode.Created, wizardRes.StatusCode);

        var wizardResult = await wizardRes.Content.ReadFromJsonAsync<JsonElement>();
        var enrollmentId = wizardResult.GetProperty("enrollmentId").GetGuid();
        var contractTrackingCode = wizardResult.GetProperty("contractTrackingCode").GetString();
        var sha256Seal = wizardResult.GetProperty("sha256Seal").GetString();
        var isContractSigned = wizardResult.GetProperty("isContractSigned").GetBoolean();
        var installmentsCount = wizardResult.GetProperty("installmentsCount").GetInt32();

        Assert.NotEqual(Guid.Empty, enrollmentId);
        Assert.StartsWith("REG-1405-", contractTrackingCode);
        Assert.NotEmpty(sha256Seal!);
        Assert.True(isContractSigned);
        Assert.Equal(3, installmentsCount);

        // 4. Query Enrollment Details
        var getEnrollmentRes = await _client.GetAsync($"/api/v1/academic/enrollments/{enrollmentId}");
        Assert.Equal(HttpStatusCode.OK, getEnrollmentRes.StatusCode);
        var enrollmentData = await getEnrollmentRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("PendingPayment", enrollmentData.GetProperty("status").GetString());
        Assert.Equal(3, enrollmentData.GetProperty("invoice").GetProperty("installmentsCount").GetInt32());

        // 5. Query Digital Contract
        var getContractRes = await _client.GetAsync($"/api/v1/academic/enrollments/{enrollmentId}/contract");
        Assert.Equal(HttpStatusCode.OK, getContractRes.StatusCode);
        var contractData = await getContractRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(contractTrackingCode, contractData.GetProperty("trackingCode").GetString());
        Assert.True(contractData.GetProperty("isSigned").GetBoolean());
        Assert.Equal(sha256Seal, contractData.GetProperty("sha256Seal").GetString());

        // 6. Query Installments Schedule
        var getInstallmentsRes = await _client.GetAsync($"/api/v1/academic/enrollments/{enrollmentId}/installments");
        Assert.Equal(HttpStatusCode.OK, getInstallmentsRes.StatusCode);
        var installmentsData = await getInstallmentsRes.Content.ReadFromJsonAsync<JsonElement>();
        var installmentsArray = installmentsData.GetProperty("installments");
        Assert.Equal(3, installmentsArray.GetArrayLength());

        var firstInstallment = installmentsArray[0];
        Assert.Equal(1, firstInstallment.GetProperty("installmentNumber").GetInt32());
        Assert.NotEmpty(firstInstallment.GetProperty("dueDateJalali").GetString()!);
    }
}
