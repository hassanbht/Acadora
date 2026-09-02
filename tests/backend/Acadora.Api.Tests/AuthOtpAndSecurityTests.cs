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

public class AuthOtpAndSecurityTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public AuthOtpAndSecurityTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task Diagnostic_AppUser_RoleIds_SurviveReloadFromNewDbContextScope()
    {
        Guid userId;
        Guid roleId;
        using (var writeScope = _factory.Services.CreateScope())
        {
            var db = writeScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var hasher = writeScope.ServiceProvider.GetRequiredService<IPasswordHasher>();
            var role = AppRole.CreateCustom(DbSeeder.DemoTenantId, "Probe_" + Guid.NewGuid().ToString("N")[..6], "Probe").Value;
            db.Roles.Add(role);
            var person = Person.Create(DbSeeder.DemoTenantId, "پ", "روب", PersonType.Staff,
                PhoneNumber.Create("09120000111").Value).Value;
            db.Persons.Add(person);
            var user = AppUser.Create(DbSeeder.DemoTenantId, person.Id, "probe_" + Guid.NewGuid().ToString("N")[..6],
                hasher.HashPassword("x"), roleIds: new[] { role.Id }).Value;
            db.Users.Add(user);
            await db.SaveChangesAsync();
            userId = user.Id;
            roleId = role.Id;
            Assert.Contains(roleId, user.RoleIds); // sanity: in-memory object itself has it pre-reload
        }

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var reloaded = await readDb.Users.IgnoreQueryFilters().FirstAsync(u => u.Id == userId);
        Assert.Contains(roleId, reloaded.RoleIds);
    }

    [Fact]
    public async Task Login_ClientSuppliedRole_DoesNotGrantUnearnedPermissions()
    {
        // Seeded "admin" user actually holds the Teacher role in this test's own tenant setup below,
        // but the request body claims role=AcademyOwner. The server must derive permissions from the
        // user's real assigned role in the DB, never from client input.
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        var teacherRole = await db.Roles.IgnoreQueryFilters()
            .FirstAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == "Teacher");

        var passwordHash = hasher.HashPassword("Teacher@123456");
        var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "زهرا", "محمدی", PersonType.Teacher,
            PhoneNumber.Create("09121230099").Value).Value;
        db.Persons.Add(teacherPerson);

        var username = "teacher_spoof_" + Guid.NewGuid().ToString("N")[..6];
        var teacherUser = AppUser.Create(DbSeeder.DemoTenantId, teacherPerson.Id, username, passwordHash,
            roleIds: new[] { teacherRole.Id }).Value;
        db.Users.Add(teacherUser);
        await db.SaveChangesAsync();

        var response = await _client.PostAsJsonAsync("/api/v1/auth/login", new
        {
            username,
            password = "Teacher@123456",
            role = "AcademyOwner" // spoofed — must be ignored server-side
        });

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var permissions = body.GetProperty("permissions").EnumerateArray().Select(p => p.GetString()).ToList();

        Assert.DoesNotContain(AppPermissions.FinanceRefund, permissions);
        Assert.DoesNotContain(AppPermissions.UsersManage, permissions);
        Assert.Contains(AppPermissions.AttendanceMark, permissions);
    }

    [Fact]
    public async Task SendOtp_ThenVerifyOtp_WithCorrectCode_LogsInSeededUser()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var sendResponse = await _client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = "09123456789" });
        Assert.Equal(HttpStatusCode.OK, sendResponse.StatusCode);

        var challenge = await db.OtpChallenges.OrderByDescending(o => o.CreatedAtUtc).FirstAsync(o => o.Phone == "09123456789");
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        // Reconstruct the plaintext code by brute-forcing is not feasible (hashed); instead expose it via
        // the sandbox SMS gateway's captured outbound message, which the endpoint must use for delivery.
        var smsGateway = (Acadora.Infrastructure.Adapters.MockIranSmsGateway)
            scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Adapters.IIranSmsGateway>();
        var sentCode = smsGateway.SentMessages.Last(m => m.Receptor == "09123456789").Tokens["code"];

        var verifyResponse = await _client.PostAsJsonAsync("/api/v1/auth/verify-otp",
            new { phoneNumber = "09123456789", code = sentCode });

        Assert.Equal(HttpStatusCode.OK, verifyResponse.StatusCode);
        var body = await verifyResponse.Content.ReadFromJsonAsync<JsonElement>();
        Assert.False(string.IsNullOrWhiteSpace(body.GetProperty("accessToken").GetString()));
        Assert.False(string.IsNullOrWhiteSpace(body.GetProperty("refreshToken").GetString()));
    }

    [Fact]
    public async Task VerifyOtp_WithWrongCode_ReturnsUnauthorized()
    {
        await _client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = "09129998877" });

        var response = await _client.PostAsJsonAsync("/api/v1/auth/verify-otp",
            new { phoneNumber = "09129998877", code = "00000" });

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task VerifyOtp_SameCodeTwice_SecondAttemptFails()
    {
        using var scope = _factory.Services.CreateScope();
        var smsGateway = (Acadora.Infrastructure.Adapters.MockIranSmsGateway)
            scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Adapters.IIranSmsGateway>();

        // 09123456789 = تلفن admin که واقعاً به یک AppUser متصل است (پیش‌نیاز موفقیت verify)
        await _client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = "09123456789" });
        var code = smsGateway.SentMessages.Last(m => m.Receptor == "09123456789").Tokens["code"];

        var first = await _client.PostAsJsonAsync("/api/v1/auth/verify-otp", new { phoneNumber = "09123456789", code });
        Assert.Equal(HttpStatusCode.OK, first.StatusCode);

        var second = await _client.PostAsJsonAsync("/api/v1/auth/verify-otp", new { phoneNumber = "09123456789", code });
        Assert.Equal(HttpStatusCode.Unauthorized, second.StatusCode);
    }

    [Fact]
    public async Task Refresh_RotatesToken_AndOldTokenCannotBeReused()
    {
        var login = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginBody = await login.Content.ReadFromJsonAsync<JsonElement>();
        var oldRefreshToken = loginBody.GetProperty("refreshToken").GetString();

        var firstRefresh = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new { refreshToken = oldRefreshToken });
        Assert.Equal(HttpStatusCode.OK, firstRefresh.StatusCode);
        var firstBody = await firstRefresh.Content.ReadFromJsonAsync<JsonElement>();
        Assert.False(string.IsNullOrWhiteSpace(firstBody.GetProperty("accessToken").GetString()));
        var newRefreshToken = firstBody.GetProperty("refreshToken").GetString();
        Assert.NotEqual(oldRefreshToken, newRefreshToken);

        // Reusing the already-rotated (revoked) old token must be rejected — reuse detection.
        var reuseAttempt = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new { refreshToken = oldRefreshToken });
        Assert.Equal(HttpStatusCode.Unauthorized, reuseAttempt.StatusCode);

        // Reuse detection must also revoke the new token that came from the same family.
        var newTokenAfterReuse = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new { refreshToken = newRefreshToken });
        Assert.Equal(HttpStatusCode.Unauthorized, newTokenAfterReuse.StatusCode);
    }
}
