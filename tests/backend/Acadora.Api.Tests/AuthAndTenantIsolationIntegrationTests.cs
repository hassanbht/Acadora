using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class AuthAndTenantIsolationIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public AuthAndTenantIsolationIntegrationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task Login_WithValidCredentials_ReturnsValidJwtAndTenantId()
    {
        // Arrange
        var loginPayload = new
        {
            username = "admin",
            password = "Admin@123456",
            role = "AcademyOwner"
        };

        // Act
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);

        // Assert
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var content = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(content.TryGetProperty("accessToken", out var tokenProp));
        Assert.False(string.IsNullOrWhiteSpace(tokenProp.GetString()));

        Assert.True(content.TryGetProperty("tenantId", out var tenantProp));
        Assert.Equal("11111111-1111-1111-1111-111111111111", tenantProp.GetString());
    }

    [Fact]
    public async Task Login_WithInvalidPassword_ReturnsUnauthorized()
    {
        // Arrange
        var loginPayload = new
        {
            username = "admin",
            password = "WrongPassword!99",
            role = "AcademyOwner"
        };

        // Act
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);

        // Assert
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task GetStudents_WithValidToken_ReturnsPersistedStudents()
    {
        // Phase 6 (§50): persist the student this test reads (the demo seeder creates none since SEC-01).
        using (var seedScope = _factory.Services.CreateScope())
        {
            var seedDb = seedScope.ServiceProvider.GetRequiredService<AppDbContext>();
            await TestAcademicSeed.NewStudentAsync(seedDb, DbSeeder.DemoTenantId, "پارسا", "فهرستی");
        }

        // 1. Authenticate
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        var token = loginData.GetProperty("accessToken").GetString();

        // 2. Query students with Bearer token
        using var request = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var response = await _client.SendAsync(request);

        // Assert
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var students = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(students.GetArrayLength() > 0);
        Assert.Contains("فهرستی", students.GetRawText());
    }

    [Fact]
    public async Task CrossTenant_Isolation_StrictlySeparatesDataBetweenTenants()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        var tenantBId = Guid.NewGuid();
        var tenantB = Tenant.Create(
            "آموزشگاه البرز کرج",
            "شعبه مرکزی",
            "alborz-academy-" + Guid.NewGuid().ToString("N")[..6],
            "02633333333",
            "info@alborz.ir").Value;
        typeof(Entity<Guid>).GetProperty("Id")!.SetValue(tenantB, tenantBId);
        db.Tenants.Add(tenantB);

        var adminRoleB = AppRole.CreateCustom(tenantBId, "AcademyOwner", "مدیر", "دسترسی کامل", AppPermissions.All).Value;
        db.Roles.Add(adminRoleB);

        var passwordHash = hasher.HashPassword("Admin@123456");
        var adminPersonB = Person.Create(tenantBId, "مدیر", "البرزی", PersonType.Staff, PhoneNumber.Create("09129990001").Value).Value;
        db.Persons.Add(adminPersonB);

        var usernameB = "admin_tenant_b_" + Guid.NewGuid().ToString("N")[..6];
        var userB = AppUser.Create(tenantBId, adminPersonB.Id, usernameB, passwordHash, "admin_b@acadora.ir", new[] { adminRoleB.Id }, Array.Empty<Guid>()).Value;
        db.Users.Add(userB);

        // Add a student in Tenant B
        var studentPersonB = Person.Create(tenantBId, "سهراب", "سپهری", PersonType.Student, PhoneNumber.Create("09129990002").Value).Value;
        db.Persons.Add(studentPersonB);
        var studentProfileB = StudentProfile.Create(tenantBId, studentPersonB.Id, StudentStatus.Active, MediaConsentScope.SocialMedia).Value;
        db.StudentProfiles.Add(studentProfileB);

        // Phase 6 (§50): Tenant A's student is seeded here explicitly (it used to come from the removed demo seed).
        var studentPersonA = Person.Create(DbSeeder.DemoTenantId, "کاوه", "کاظمی", PersonType.Student, PhoneNumber.Create(TestAcademicSeed.UniqueMobile()).Value).Value;
        db.Persons.Add(studentPersonA);
        db.StudentProfiles.Add(StudentProfile.Create(DbSeeder.DemoTenantId, studentPersonA.Id, StudentStatus.Active).Value);

        await db.SaveChangesAsync();

        // 1. Authenticate as Tenant A
        var loginA = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var tokenA = (await loginA.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString();

        // 2. Authenticate as Tenant B
        var loginB = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username = usernameB, password = "Admin@123456", role = "AcademyOwner" });
        var tokenB = (await loginB.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString();

        // 3. Query Students with Token A -> Contains Tenant A student ("کاظمی"), does NOT contain Tenant B student ("سپهری")
        using var reqA = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        reqA.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenA);
        var resA = await _client.SendAsync(reqA);
        var studentsAJson = await resA.Content.ReadAsStringAsync();
        Assert.Contains("کاظمی", studentsAJson);
        Assert.DoesNotContain("سپهری", studentsAJson);

        // 4. Query Students with Token B -> Contains Tenant B student ("سپهری"), does NOT contain Tenant A student ("کاظمی")
        using var reqB = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        reqB.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenB);
        var resB = await _client.SendAsync(reqB);
        var studentsBJson = await resB.Content.ReadAsStringAsync();
        Assert.Contains("سپهری", studentsBJson);
        Assert.DoesNotContain("کاظمی", studentsBJson);
    }

    [Fact]
    public async Task GetUsers_AutoProvisionsAndReturnsExistingPersonsFromPersonTable()
    {
        // 1. Authenticate as Admin
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        var token = (await loginRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString();

        // 2. Query /api/v1/users
        using var req = new HttpRequestMessage(HttpMethod.Get, "/api/v1/users");
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var res = await _client.SendAsync(req);

        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var users = await res.Content.ReadFromJsonAsync<List<JsonElement>>();
        Assert.NotNull(users);
        Assert.True(users.Count > 0, "Users list should contain users and provisioned persons from person table");

        // Verify users contain both admin and persons from db.Persons (like teachers/students)
        Assert.Contains(users, u => u.GetProperty("role").GetString() == "admin");
        Assert.Contains(users, u => u.TryGetProperty("fullName", out var fn) && !string.IsNullOrWhiteSpace(fn.GetString()));
    }

    [Fact]
    public async Task CreateTeacher_AutomaticallyCreatesAppUser_VisibleInUsersEndpoint()
    {
        // 1. Authenticate as Admin
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        var token = (await loginRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString();

        // 2. Create a new teacher via /api/v1/people/teachers
        var uniqueMobile = "0912" + Random.Shared.Next(1000000, 9999999);
        var teacherPayload = new
        {
            firstName = "سروش",
            lastName = "صحت",
            mobile = uniqueMobile,
            paymentModel = "PerSession",
            baseSalaryRials = 0,
            perSessionRateRials = 4500000,
            revenueSharePercentage = 0,
            skills = "فیلم‌نامه‌نویسی و کارگردانی",
            contractNumber = "TCH-" + Guid.NewGuid().ToString("N")[..6].ToUpper()
        };

        using var createTeacherReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/people/teachers");
        createTeacherReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        createTeacherReq.Content = JsonContent.Create(teacherPayload);
        var createTeacherRes = await _client.SendAsync(createTeacherReq);

        Assert.Equal(HttpStatusCode.Created, createTeacherRes.StatusCode);

        // 3. Query /api/v1/users?role=teacher
        using var getUsersReq = new HttpRequestMessage(HttpMethod.Get, "/api/v1/users?role=teacher");
        getUsersReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var getUsersRes = await _client.SendAsync(getUsersReq);

        Assert.Equal(HttpStatusCode.OK, getUsersRes.StatusCode);
        var teachers = await getUsersRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        Assert.NotNull(teachers);

        var matchedTeacher = teachers.FirstOrDefault(t => t.GetProperty("fullName").GetString()?.Contains("سروش") == true);
        Assert.NotNull(matchedTeacher);
        Assert.Equal("teacher", matchedTeacher.GetProperty("role").GetString());
        Assert.Equal(uniqueMobile, matchedTeacher.GetProperty("phoneNumber").GetString());
    }
}
