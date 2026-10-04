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

public class SpecializedFeaturesTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public SpecializedFeaturesTests(AcadoraApiTestFactory factory)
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
    public async Task AcademyShowcase_ReflectsRealTenantCoursesAndInstructors_NotHardcodedSample()
    {
        Guid tenantId;
        var slug = "showcase-test-" + Guid.NewGuid().ToString("N")[..8];

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var tenant = Tenant.Create("آموزشگاه تست ویترین", slug, "ویترین تست").Value;
            db.Tenants.Add(tenant);
            tenantId = tenant.Id;

            var branch = Branch.Create(tenantId, "شعبه تست ویترین", "BR-SHOW", "آدرس", "02100000040").Value;
            db.Branches.Add(branch);

            var teacherPerson = Person.Create(tenantId, "استاد", "تست‌ویترین", PersonType.Teacher,
                PhoneNumber.Create("09121230200").Value).Value;
            db.Persons.Add(teacherPerson);
            var teacherProfile = TeacherProfile.Create(tenantId, teacherPerson.Id, null, "مدرس تخصصی تست ویترین").Value;
            db.TeacherProfiles.Add(teacherProfile);

            var category = CourseCategory.Create(tenantId, "دسته تست ویترین", "cat-showcase-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(tenantId, "دوره تست ویترین عمومی", "CRS-SHOW", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var courseLevel = CourseLevel.Create(tenantId, course.Id, "سطح تست ویترین", "LVL-SHOW", 1, 10,
                Money.FromTomans(2_200_000), minAge: 8, maxAge: 14).Value;
            db.CourseLevels.Add(courseLevel);

            await db.SaveChangesAsync();
        }

        var res = await _client.GetAsync($"/api/v1/public/{slug}/academy-showcase");
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(1, json.GetProperty("branchesCount").GetInt32());
        var courses = json.GetProperty("featuredCourses").EnumerateArray().ToList();
        Assert.Contains(courses, c => c.GetProperty("title").GetString() == "دوره تست ویترین عمومی"
            && c.GetProperty("tuitionTomans").GetInt64() == 2_200_000);
        var instructors = json.GetProperty("topInstructors").EnumerateArray().ToList();
        Assert.Contains(instructors, i => i.GetProperty("name").GetString() == "استاد تست‌ویترین");

        // اعداد و نام‌های hardcode قدیمی نباید در پاسخ باشند
        Assert.DoesNotContain("آکادمی هنر و فناوری‌های نوین آکادورا", body);
        Assert.DoesNotContain("استاد علیرضا بهرامی", body);
    }

    [Fact]
    public async Task AcademyShowcase_UnknownTenantSlug_ReturnsNotFound()
    {
        var res = await _client.GetAsync("/api/v1/public/does-not-exist-slug/academy-showcase");
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    [Fact]
    public async Task CertificateVerify_ReflectsRealIssuedCertificate_NotHardcodedSample()
    {
        var code = "CERT-TEST-" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var cert = Certificate.Issue(
                DbSeeder.DemoTenantId,
                Guid.NewGuid(),
                "هنرجوی تست گواهی",
                Guid.NewGuid(),
                "دوره تست گواهی",
                "عالی (A+)",
                scorePercent: 88.0,
                customCode: code).Value;
            db.Certificates.Add(cert);
            await db.SaveChangesAsync();
        }

        var res = await _client.GetAsync($"/api/v1/certificates/verify/{code}");
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal("هنرجوی تست گواهی", json.GetProperty("studentFullName").GetString());
        Assert.Equal("دوره تست گواهی", json.GetProperty("courseTitle").GetString());
        Assert.True(json.GetProperty("isValid").GetBoolean());

        // نام hardcode قدیمی نباید در پاسخ ظاهر شود
        Assert.DoesNotContain("سارا راد", body);
    }

    [Fact]
    public async Task CertificateVerify_UnknownCode_ReturnsNotFound()
    {
        var res = await _client.GetAsync("/api/v1/certificates/verify/NOPE-DOES-NOT-EXIST");
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    [Fact]
    public async Task GalleryFeatured_OnlyReturnsTeacherApprovedArtworks()
    {
        var token = await GetAdminTokenAsync();
        Guid approvedId, unapprovedId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var studentPerson = Person.Create(DbSeeder.DemoTenantId, "هنرجو", "تست‌گالری", PersonType.Student,
                PhoneNumber.Create("09121230201").Value).Value;
            db.Persons.Add(studentPerson);
            await db.SaveChangesAsync();

            var approved = ExhibitionArtwork.Create(DbSeeder.DemoTenantId, studentPerson.Id, Guid.NewGuid(),
                "اثر تایید شده", "توضیح", "آبرنگ", "https://cdn.test/approved.jpg").Value;
            approved.Approve(Guid.NewGuid());
            approvedId = approved.Id;

            var unapproved = ExhibitionArtwork.Create(DbSeeder.DemoTenantId, studentPerson.Id, Guid.NewGuid(),
                "اثر تایید نشده", "توضیح", "آبرنگ", "https://cdn.test/unapproved.jpg").Value;
            unapprovedId = unapproved.Id;

            db.ExhibitionArtworks.AddRange(approved, unapproved);
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/academic/gallery/featured", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);
        var ids = json.EnumerateArray().Select(a => a.GetProperty("id").GetGuid()).ToList();

        Assert.Contains(approvedId, ids);
        Assert.DoesNotContain(unapprovedId, ids);
    }

    [Fact]
    public async Task ExhibitionPublicArtworks_OnlyReturnsApprovedAndConsentedArtworks()
    {
        var slug = "exhibit-test-" + Guid.NewGuid().ToString("N")[..8];
        Guid tenantId, visibleArtworkId, hiddenArtworkId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var tenant = Tenant.Create("آموزشگاه تست نمایشگاه", slug).Value;
            db.Tenants.Add(tenant);
            tenantId = tenant.Id;

            var visibleStudent = Person.Create(tenantId, "هنرجو", "قابل‌نمایش", PersonType.Student,
                PhoneNumber.Create("09121230202").Value).Value;
            var hiddenStudent = Person.Create(tenantId, "هنرجو", "غیرقابل‌نمایش", PersonType.Student,
                PhoneNumber.Create("09121230203").Value).Value;
            db.Persons.AddRange(visibleStudent, hiddenStudent);

            var visibleProfile = StudentProfile.Create(tenantId, visibleStudent.Id, StudentStatus.Active, MediaConsentScope.FullMarketing).Value;
            var hiddenProfile = StudentProfile.Create(tenantId, hiddenStudent.Id, StudentStatus.Active, MediaConsentScope.None).Value;
            db.StudentProfiles.AddRange(visibleProfile, hiddenProfile);
            await db.SaveChangesAsync();

            var visibleArtwork = ExhibitionArtwork.Create(tenantId, visibleStudent.Id, Guid.NewGuid(),
                "اثر قابل‌نمایش عمومی", "توضیح", "آبرنگ", "https://cdn.test/visible.jpg").Value;
            visibleArtwork.Approve(Guid.NewGuid());
            visibleArtworkId = visibleArtwork.Id;

            // Approved by teacher but no valid media consent from guardian — must stay hidden
            var hiddenArtwork = ExhibitionArtwork.Create(tenantId, hiddenStudent.Id, Guid.NewGuid(),
                "اثر بدون رضایت رسانه‌ای", "توضیح", "آبرنگ", "https://cdn.test/hidden.jpg").Value;
            hiddenArtwork.Approve(Guid.NewGuid());
            hiddenArtworkId = hiddenArtwork.Id;

            db.ExhibitionArtworks.AddRange(visibleArtwork, hiddenArtwork);
            await db.SaveChangesAsync();
        }

        var res = await _client.GetAsync($"/api/v1/exhibition/{slug}/public-artworks");
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(1, json.GetProperty("totalPublicArtworks").GetInt32());
        Assert.Contains("اثر قابل‌نمایش عمومی", body);
        Assert.DoesNotContain("اثر بدون رضایت رسانه‌ای", body);

        // نمونه hardcode قدیمی نباید در پاسخ باشد
        Assert.DoesNotContain("آراد بهتویی", body);
    }

    [Fact]
    public async Task B2BCalculateShares_PersistsCorporateContract()
    {
        var token = await GetAdminTokenAsync();
        Guid organizationId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var org = CorporateOrganization.Create(DbSeeder.DemoTenantId, "شرکت تست B2B", "REG-B2B-001", "02100000050");
            db.CorporateOrganizations.Add(org);
            organizationId = org.Id;
            await db.SaveChangesAsync();
        }

        var request = Authorized(HttpMethod.Post, "/api/v1/b2b/contracts/calculate-shares", token);
        request.Content = JsonContent.Create(new
        {
            organizationId,
            contractTitle = "قرارداد تست سهم‌بندی",
            employerSharePercentage = 70m,
            employeeSharePercentage = 30m,
            maxStudentsQuota = 20,
            totalTuitionRials = 100_000_000L
        });

        var res = await _client.SendAsync(request);
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);
        var contractId = json.GetProperty("contractId").GetGuid();

        Assert.Equal(7_000_000, json.GetProperty("employerShareTomans").GetInt64());
        Assert.Equal(3_000_000, json.GetProperty("employeeShareTomans").GetInt64());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var persisted = await db.CorporateContracts.FirstOrDefaultAsync(c => c.Id == contractId);
            Assert.NotNull(persisted);
            Assert.Equal("قرارداد تست سهم‌بندی", persisted!.ContractTitle);
            Assert.Equal(organizationId, persisted.OrganizationId);
        }
    }

    [Fact]
    public async Task B2BBulkEnroll_IsRetired_AndCreatesNothing()
    {
        var token = await GetAdminTokenAsync();
        Guid organizationId, contractId, classGroupId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var org = CorporateOrganization.Create(DbSeeder.DemoTenantId, "شرکت تست ثبت‌نام گروهی", "REG-B2B-002", "02100000051");
            db.CorporateOrganizations.Add(org);
            organizationId = org.Id;

            var contract = CorporateContract.Create(DbSeeder.DemoTenantId, org.Id, "قرارداد تست ثبت‌نام گروهی",
                60m, 40m, 50, DateTime.UtcNow, DateTime.UtcNow.AddYears(1)).Value;
            db.CorporateContracts.Add(contract);
            contractId = contract.Id;

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست B2B", "BR-B2B", "آدرس", "02100000052").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌ B2B", PersonType.Teacher,
                PhoneNumber.Create("09121230204").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست B2B", "cat-b2b-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست B2B", "CRS-B2B", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست B2B", "LVL-B2B", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست B2B", "CLS-B2B", 5, 30, DateTime.UtcNow.AddDays(5)).Value;
            db.ClassGroups.Add(classGroup);
            classGroupId = classGroup.Id;

            await db.SaveChangesAsync();
        }

        var enrollRequest = Authorized(HttpMethod.Post, "/api/v1/academic/b2b/bulk-enroll", token);
        enrollRequest.Content = JsonContent.Create(new
        {
            corporateContractId = contractId,
            classGroupId,
            employeeNames = new[] { "رضا احمدی", "مریم کریمی" },
            totalAmountTomans = 4_000_000
        });

        // Phase 4 (§55 security check): bulk-enroll took the per-employee price from the client and confirmed
        // enrollments without payment/capacity/idempotency, so it was retired (410). The test now asserts that the
        // retired path creates nothing — no person, enrollment, invoice or corporate-employee link.
        var enrollRes = await _client.SendAsync(enrollRequest);
        Assert.Equal(HttpStatusCode.Gone, enrollRes.StatusCode);
        var enrollJson = JsonSerializer.Deserialize<JsonElement>(await enrollRes.Content.ReadAsStringAsync());
        Assert.Equal("b2b.bulk_enroll_retired", enrollJson.GetProperty("error").GetString());

        var reportRes = await _client.SendAsync(
            Authorized(HttpMethod.Get, $"/api/v1/academic/b2b/corporate-accounts/{organizationId}/report", token));
        Assert.Equal(HttpStatusCode.OK, reportRes.StatusCode);
        var reportJson = JsonSerializer.Deserialize<JsonElement>(await reportRes.Content.ReadAsStringAsync());
        Assert.Equal(0, reportJson.GetProperty("sponsoredEmployeeCount").GetInt32());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            Assert.Equal(0, await db.CorporateEmployees.CountAsync(e => e.OrganizationId == organizationId));
            Assert.Equal(0, await db.Enrollments.CountAsync(e => e.ClassGroupId == classGroupId));
        }
    }

    [Fact]
    public async Task CertificateRevoke_PersistsOnExistingRow_AndVerifyReflectsIt()
    {
        var token = await GetAdminTokenAsync();
        var code = "CERT-REV-" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
        Guid certId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var cert = Certificate.Issue(
                DbSeeder.DemoTenantId,
                Guid.NewGuid(),
                "هنرجوی تست ابطال",
                Guid.NewGuid(),
                "دوره تست ابطال",
                "خوب (B)",
                scorePercent: 75.0,
                customCode: code).Value;
            db.Certificates.Add(cert);
            await db.SaveChangesAsync();
            certId = cert.Id;
        }

        // ابطال روی ردیف واقعی باید persist شود (قبلاً فقط 200 جعلی برمی‌گشت)
        var revokeRes = await _client.SendAsync(new HttpRequestMessage(HttpMethod.Post, $"/api/v1/certificates/{certId}/revoke")
        {
            Content = JsonContent.Create(new { reason = "ابطال تستی" }),
            Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
        });
        var revokeBody = await revokeRes.Content.ReadAsStringAsync();
        Assert.True(revokeRes.StatusCode == HttpStatusCode.OK, $"Status={revokeRes.StatusCode} Body={revokeBody}");

        var revokeJson = JsonSerializer.Deserialize<JsonElement>(revokeBody);
        Assert.Equal("Revoked", revokeJson.GetProperty("status").GetString());
        Assert.Equal("ابطال تستی", revokeJson.GetProperty("revocationReason").GetString());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var stored = await db.Certificates.AsNoTracking().FirstOrDefaultAsync(c => c.Id == certId);
            Assert.NotNull(stored);
            Assert.Equal(CertificateStatus.Revoked, stored!.Status);
            Assert.Equal("ابطال تستی", stored.RevocationReason);
            Assert.NotNull(stored.RevokedAtUtc);
        }

        // استعلام عمومی هم باید وضعیت باطل‌شده را بازتاب دهد
        var verifyRes = await _client.GetAsync($"/api/v1/certificates/verify/{code}");
        Assert.Equal(HttpStatusCode.OK, verifyRes.StatusCode);
        var verifyJson = JsonSerializer.Deserialize<JsonElement>(await verifyRes.Content.ReadAsStringAsync());
        Assert.False(verifyJson.GetProperty("isValid").GetBoolean());
        Assert.Equal("Revoked", verifyJson.GetProperty("status").GetString());
    }

    [Fact]
    public async Task CertificateRevoke_UnknownId_ReturnsNotFound_NotFakeOk()
    {
        var token = await GetAdminTokenAsync();
        var res = await _client.SendAsync(new HttpRequestMessage(HttpMethod.Post, $"/api/v1/certificates/{Guid.NewGuid()}/revoke")
        {
            Content = JsonContent.Create(new { reason = "هیچ" }),
            Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
        });
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }
}
