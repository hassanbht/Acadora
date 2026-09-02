using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class EducationalHierarchyApiTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public EducationalHierarchyApiTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> LoginAsync(string username, string password)
    {
        var res = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username, password });
        res.EnsureSuccessStatusCode();
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        return body.GetProperty("accessToken").GetString()!;
    }

    private async Task<string> CreateTeacherUserAsync()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        var teacherRole = await db.Roles.IgnoreQueryFilters()
            .FirstAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == "Teacher");

        var username = "teacher_hier_" + Guid.NewGuid().ToString("N")[..6];
        var person = Person.Create(DbSeeder.DemoTenantId, "مربی", "آزمایشی", PersonType.Teacher,
            PhoneNumber.Create("09121110000").Value).Value;
        db.Persons.Add(person);

        var user = AppUser.Create(DbSeeder.DemoTenantId, person.Id, username, hasher.HashPassword("Teacher@123456"),
            roleIds: new[] { teacherRole.Id }).Value;
        db.Users.Add(user);
        await db.SaveChangesAsync();

        return username;
    }

    [Fact]
    public async Task Department_FullCrudLifecycle_AndAuthorizationEnforced()
    {
        var adminToken = await LoginAsync("admin", "Admin@123456");

        // 1. Teacher cannot create department (403 Forbidden)
        var teacherUsername = await CreateTeacherUserAsync();
        var teacherToken = await LoginAsync(teacherUsername, "Teacher@123456");

        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", teacherToken);
        var teacherCreateRes = await _client.PostAsJsonAsync("/api/v1/academic/departments", new
        {
            Name = "دپارتمان غیرمجاز",
            Code = "UNAUTH"
        });
        Assert.Equal(HttpStatusCode.Forbidden, teacherCreateRes.StatusCode);

        // 2. Admin creates department (201 Created)
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);
        var createRes = await _client.PostAsJsonAsync("/api/v1/academic/departments", new
        {
            Name = "دپارتمان هنرهای تجسمی و صنایع دستی",
            Code = "ART-CRAFT",
            Description = "آموزش تخصصی نگارگری، قلم‌زنی و سفال‌گری",
            IsActive = true
        });
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var createdBody = await createRes.Content.ReadFromJsonAsync<JsonElement>();
        var departmentId = createdBody.GetProperty("id").GetString()!;
        Assert.NotEmpty(departmentId);

        // 3. Admin lists departments (200 OK)
        var listRes = await _client.GetAsync("/api/v1/academic/departments?search=نگارگری");
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);

        // 4. Admin updates department (200 OK)
        var updateRes = await _client.PutAsJsonAsync($"/api/v1/academic/departments/{departmentId}", new
        {
            Name = "دپارتمان جامع هنرهای تجسمی",
            Code = "ART-MAIN",
            Description = "توضیحات تکمیلی",
            IsActive = true
        });
        Assert.Equal(HttpStatusCode.OK, updateRes.StatusCode);

        // 5. Admin soft-deletes department (200 OK)
        var deleteRes = await _client.DeleteAsync($"/api/v1/academic/departments/{departmentId}");
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);
    }

    [Fact]
    public async Task CourseOffering_FullLifecycle_AndTotalBasePriceCalculated()
    {
        var adminToken = await LoginAsync("admin", "Admin@123456");

        // Obtain an existing course and branch from seeded database
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var course = await db.Courses.IgnoreQueryFilters().FirstAsync(c => c.TenantId == DbSeeder.DemoTenantId);
        var branch = await db.Branches.IgnoreQueryFilters().FirstAsync(b => b.TenantId == DbSeeder.DemoTenantId);

        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        // 1. Create Course Offering
        var basePriceRials = 30000000L;    // 3,000,000 Tomans
        var regFeeRials = 2000000L;        // 200,000 Tomans
        var matFeeRials = 5000000L;        // 500,000 Tomans

        var createRes = await _client.PostAsJsonAsync("/api/v1/academic/course-offerings", new
        {
            CourseId = course.Id,
            BranchId = branch.Id,
            SessionCount = 12,
            SessionDurationMinutes = 90,
            Capacity = 15,
            BasePriceRials = basePriceRials,
            RegistrationFeeRials = regFeeRials,
            MaterialFeeRials = matFeeRials,
            Notes = "دوره تابستان با لوازم تحریر",
            IsActive = true
        });

        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var createdBody = await createRes.Content.ReadFromJsonAsync<JsonElement>();
        var offeringId = createdBody.GetProperty("id").GetString()!;

        // TotalBasePrice = BasePrice + RegistrationFee + MaterialFee = 37,000,000 Rials (3,700,000 Tomans)
        Assert.Equal(37000000L, createdBody.GetProperty("totalBasePriceRials").GetInt64());
        Assert.Equal(3700000L, createdBody.GetProperty("totalBasePriceTomans").GetInt64());

        // 2. Get offering detail
        var detailRes = await _client.GetAsync($"/api/v1/academic/course-offerings/{offeringId}");
        Assert.Equal(HttpStatusCode.OK, detailRes.StatusCode);
        var detailBody = await detailRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(15, detailBody.GetProperty("capacity").GetInt32());

        // 3. Update offering
        var updateRes = await _client.PutAsJsonAsync($"/api/v1/academic/course-offerings/{offeringId}", new
        {
            SessionCount = 14,
            SessionDurationMinutes = 100,
            Capacity = 18,
            BasePriceRials = 40000000L,
            RegistrationFeeRials = 0L,
            MaterialFeeRials = 5000000L,
            Notes = "به‌روزرسانی",
            IsActive = true
        });
        Assert.Equal(HttpStatusCode.OK, updateRes.StatusCode);
        var updateBody = await updateRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(45000000L, updateBody.GetProperty("totalBasePriceRials").GetInt64());

        // 4. Delete offering
        var deleteRes = await _client.DeleteAsync($"/api/v1/academic/course-offerings/{offeringId}");
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);
    }
}
