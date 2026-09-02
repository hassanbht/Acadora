using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Proves the capability-based authorization added for P0-027 actually restricts access — not just that
/// admin (who holds every permission) can still reach every endpoint.
/// </summary>
public class AuthorizationEnforcementTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public AuthorizationEnforcementTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> LoginAsync(string username, string password)
    {
        var res = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username, password });
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        return body.GetProperty("accessToken").GetString()!;
    }

    private async Task<string> CreateTeacherUserAsync()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        // Seeded "Teacher" role only holds AttendanceMark, AttendanceFinalize, ClassesRead (see DbSeeder).
        var teacherRole = await db.Roles.IgnoreQueryFilters()
            .FirstAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == "Teacher");

        var username = "authz_teacher_" + Guid.NewGuid().ToString("N")[..6];
        var person = Person.Create(DbSeeder.DemoTenantId, "معلم", "تست", PersonType.Teacher,
            PhoneNumber.Create("09121110000").Value).Value;
        db.Persons.Add(person);

        var user = AppUser.Create(DbSeeder.DemoTenantId, person.Id, username, hasher.HashPassword("Teacher@123456"),
            roleIds: new[] { teacherRole.Id }).Value;
        db.Users.Add(user);
        await db.SaveChangesAsync();

        return username;
    }

    [Fact]
    public async Task TeacherRole_CannotListAdminUsers_Returns403()
    {
        var username = await CreateTeacherUserAsync();
        var token = await LoginAsync(username, "Teacher@123456");

        using var req = new HttpRequestMessage(HttpMethod.Get, "/api/v1/admin/users");
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var res = await _client.SendAsync(req);

        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task TeacherRole_CannotIssueRefund_Returns403()
    {
        var username = await CreateTeacherUserAsync();
        var token = await LoginAsync(username, "Teacher@123456");

        using var req = new HttpRequestMessage(HttpMethod.Post, "/api/v1/finance/refunds")
        {
            Content = JsonContent.Create(new
            {
                invoiceId = Guid.NewGuid(),
                billingAccountId = Guid.NewGuid(),
                studentPersonId = Guid.NewGuid(),
                amountRials = 1_000_000L,
                reason = "test",
                approvedByStaffPersonId = Guid.NewGuid()
            })
        };
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var res = await _client.SendAsync(req);

        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task TeacherRole_CanReadOwnPermittedEndpoint_ClassesList_Returns200()
    {
        var username = await CreateTeacherUserAsync();
        var token = await LoginAsync(username, "Teacher@123456");

        using var req = new HttpRequestMessage(HttpMethod.Get, "/api/v1/academic/classes");
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var res = await _client.SendAsync(req);

        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
    }

    [Fact]
    public async Task NoToken_CannotAccessProtectedEndpoint_Returns401()
    {
        var res = await _client.GetAsync("/api/v1/people/students");
        Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
    }

    [Fact]
    public async Task AdminWithFullPermissions_CanListAdminUsers_Returns200()
    {
        var token = await LoginAsync("admin", "Admin@123456");

        using var req = new HttpRequestMessage(HttpMethod.Get, "/api/v1/admin/users");
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var res = await _client.SendAsync(req);

        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
    }
}
