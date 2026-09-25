using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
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

    [Fact]
    public async Task Course_GetAll_ReturnsOk()
    {
        var adminToken = await LoginAsync("admin", "Admin@123456");
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        var res = await _client.GetAsync("/api/v1/academic/courses");
        var content = await res.Content.ReadAsStringAsync();
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
    }

    [Fact]
    public async Task Course_Create_ReturnsCreated()
    {
        var adminToken = await LoginAsync("admin", "Admin@123456");
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        var res = await _client.PostAsJsonAsync("/api/v1/academic/courses", new
        {
            title = "دوره تست انیمیشن",
            code = "ANIM-" + Guid.NewGuid().ToString("N")[..4],
            description = "توضیحات تست",
            syllabus = "سرفصل تست",
            defaultDurationMinutes = 90,
            defaultSessionsCount = 12,
            certificateEnabled = true
        });
        var content = await res.Content.ReadAsStringAsync();
        Assert.Equal(HttpStatusCode.Created, res.StatusCode);
    }

    [Fact]
    public async Task Course_Capacity_PersistsAcrossCreateGetAndPut()
    {
        var adminToken = await LoginAsync("admin", "Admin@123456");
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        var code = "CAP-" + Guid.NewGuid().ToString("N")[..4];
        var createRes = await _client.PostAsJsonAsync("/api/v1/academic/courses", new
        {
            title = "دوره تست ظرفیت",
            code,
            description = "توضیحات تست ظرفیت",
            defaultDurationMinutes = 60,
            defaultSessionsCount = 15,
            capacity = 20,
            certificateEnabled = true
        });
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var created = await createRes.Content.ReadFromJsonAsync<JsonElement>();
        var courseId = created.GetProperty("id").GetGuid();
        Assert.Equal(20, created.GetProperty("capacity").GetInt32());

        var getRes = await _client.GetAsync("/api/v1/academic/courses");
        Assert.Equal(HttpStatusCode.OK, getRes.StatusCode);
        var list = await getRes.Content.ReadFromJsonAsync<JsonElement>();
        var item = list.EnumerateArray().First(x => x.GetProperty("id").GetGuid() == courseId);
        Assert.Equal(20, item.GetProperty("capacity").GetInt32());

        // PUT without defaultSessionsCount/defaultDurationMinutes must not clobber them
        var putRes = await _client.PutAsJsonAsync($"/api/v1/academic/courses/{courseId}", new
        {
            title = "دوره تست ظرفیت",
            code,
            capacity = 7
        });
        Assert.Equal(HttpStatusCode.OK, putRes.StatusCode);
        var putBody = await putRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(7, putBody.GetProperty("capacity").GetInt32());

        var getRes2 = await _client.GetAsync("/api/v1/academic/courses");
        Assert.Equal(HttpStatusCode.OK, getRes2.StatusCode);
        var list2 = await getRes2.Content.ReadFromJsonAsync<JsonElement>();
        var item2 = list2.EnumerateArray().First(x => x.GetProperty("id").GetGuid() == courseId);
        Assert.Equal(7, item2.GetProperty("capacity").GetInt32());
        Assert.Equal(15, item2.GetProperty("defaultSessions").GetInt32());
        Assert.Equal(60, item2.GetProperty("defaultDurationMinutes").GetInt32());
    }

    [Fact]
    public async Task CheckLocalCourseTable()
    {
        // SEC-02: رمز DB محلی دیگر در کد نیست. این تست تشخیصی فقط وقتی اجرا می‌شود که رشته اتصال محلی تنظیم شده باشد.
        var connStr = Environment.GetEnvironmentVariable("ACADORA_LOCAL_DB_CONNECTION");
        if (string.IsNullOrWhiteSpace(connStr))
        {
            return;
        }
        using var customFactory = _factory.WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Development");
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["UseInMemoryDatabase"] = "false",
                    ["ConnectionStrings:DefaultConnection"] = connStr
                });
            });
        });

        var client = customFactory.CreateClient();
        var loginRes = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        var loginBody = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        var token = loginBody.GetProperty("accessToken").GetString()!;

        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        // Send duplicate course with existing code
        var dupRes = await client.PostAsJsonAsync("/api/v1/academic/courses", new
        {
            title = "دوره با کد تکراری",
            code = "ART-101", // This code already exists in DB!
            description = "توضیحات",
            defaultDurationMinutes = 90,
            defaultSessionsCount = 12,
            certificateEnabled = true
        });

        var dupContent = await dupRes.Content.ReadAsStringAsync();
        throw new Exception($"DUPLICATE CODE RESPONSE: Status={dupRes.StatusCode}, Body={dupContent}");
    }
}

