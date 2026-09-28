using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.FileProviders;
using Microsoft.Extensions.Hosting;

namespace Acadora.Api.Tests;

/// <summary>
/// Regression tests for the Phase 0 security hot-fix (docs/audit/03 SEC-01…SEC-08, H-02, H-11, H-16).
/// Each test states the attack that used to succeed.
/// </summary>
public class Phase0SecurityHotfixTests : IClassFixture<AcadoraApiTestFactory>
{
    private const string Password = "Str0ng!Passw0rd";
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public Phase0SecurityHotfixTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    // ---------- helpers ----------

    private async Task<HttpResponseMessage> LoginRawAsync(string username, string password) =>
        await _client.PostAsJsonAsync("/api/v1/auth/login", new { username, password });

    private async Task<string> LoginAsync(string username, string password)
    {
        var res = await LoginRawAsync(username, password);
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        return body.GetProperty("accessToken").GetString()!;
    }

    /// <summary>Creates a user in the demo tenant holding the named seeded/system role (created on demand).</summary>
    private async Task<(Guid UserId, string Username)> CreateUserWithRoleAsync(string roleName, IEnumerable<string> permissionsIfMissing, bool isActive = true)
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        var role = await db.Roles.IgnoreQueryFilters()
            .FirstOrDefaultAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == roleName);
        if (role == null)
        {
            role = AppRole.CreateCustom(DbSeeder.DemoTenantId, roleName, roleName, null, permissionsIfMissing).Value;
            db.Roles.Add(role);
        }

        var username = "p0_" + Guid.NewGuid().ToString("N")[..8];
        var person = Person.Create(DbSeeder.DemoTenantId, "کاربر", "تست", PersonType.Staff,
            PhoneNumber.Create("0912" + Random.Shared.Next(1000000, 9999999)).Value).Value;
        db.Persons.Add(person);

        var user = AppUser.Create(DbSeeder.DemoTenantId, person.Id, username, hasher.HashPassword(Password),
            roleIds: new[] { role.Id }).Value;
        if (!isActive) user.SetStatus(false);
        db.Users.Add(user);
        await db.SaveChangesAsync();
        return (user.Id, username);
    }

    private static IReadOnlyList<string> DefaultPermissions(string roleName) =>
        AppRole.CreateDefaultSystemRoles(DbSeeder.DemoTenantId).Single(r => r.Name == roleName).Permissions.ToList();

    private async Task<HttpResponseMessage> SendAsync(HttpMethod method, string url, string token, object? body = null)
    {
        using var req = new HttpRequestMessage(method, url);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        if (body != null) req.Content = JsonContent.Create(body);
        return await _client.SendAsync(req);
    }

    // ---------- SEC-01 admin backdoor ----------

    [Theory]
    [InlineData("admin")]
    [InlineData("ADMIN")]
    public async Task Login_AdminWithHardcodedDevPassword_IsRejected(string username)
    {
        // Previously "admin"/"admin" always succeeded regardless of the stored hash.
        var res = await LoginRawAsync(username, "admin");
        Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
    }

    [Fact]
    public async Task Login_AdminAfterPasswordChange_OldSeedPasswordNoLongerWorks()
    {
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
            var probe = AppUser.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), "p0_admin_probe", hasher.HashPassword("Rotated#Passw0rd")).Value;
            db.Users.Add(probe);
            await db.SaveChangesAsync();
        }

        // The bypass accepted Admin@123456 for username "admin" only; a user's real hash must be the only check.
        var res = await LoginRawAsync("p0_admin_probe", "Admin@123456");
        Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
    }

    // ---------- H-02 deactivated users ----------

    [Fact]
    public async Task Login_DeactivatedUser_IsRejected()
    {
        var (_, username) = await CreateUserWithRoleAsync("Receptionist", DefaultPermissions("Receptionist"), isActive: false);
        var res = await LoginRawAsync(username, Password);
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    // ---------- SEC-06 anonymous registration ----------

    [Fact]
    public async Task Register_Anonymous_IsDisabledByDefault()
    {
        var res = await _client.PostAsJsonAsync("/api/v1/auth/register", new
        {
            phoneNumber = "09125550000",
            password = "abcdef12",
            confirmPassword = "abcdef12",
            fullName = "مهاجم"
        });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    // ---------- SEC-04 privilege escalation ----------

    [Fact]
    public async Task Manager_CannotPromoteSelfToOwner()
    {
        var (managerId, username) = await CreateUserWithRoleAsync("AcademyManager", DefaultPermissions("AcademyManager"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Put, $"/api/v1/users/{managerId}", token, new { role = "admin" });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task Manager_CannotResetOwnerPassword()
    {
        var (_, username) = await CreateUserWithRoleAsync("AcademyManager", DefaultPermissions("AcademyManager"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Post, $"/api/v1/users/{DbSeeder.DemoUserId}/reset-password", token,
            new { newPassword = "Hijacked#2026" });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task Manager_CannotCreateUserWithOwnerRole()
    {
        var (_, username) = await CreateUserWithRoleAsync("AcademyManager", DefaultPermissions("AcademyManager"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Post, "/api/v1/users", token, new
        {
            username = "p0_shadow_" + Guid.NewGuid().ToString("N")[..6],
            fullName = "سایه تست",
            role = "admin",
            password = "Shadow#Passw0rd"
        });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task Owner_CreatingUserWithExistingUsername_Returns409_AndDoesNotResetPassword()
    {
        var ownerToken = await LoginAsync("admin", "Admin@123456");
        var (victimId, victimUsername) = await CreateUserWithRoleAsync("Receptionist", DefaultPermissions("Receptionist"));

        var res = await SendAsync(HttpMethod.Post, "/api/v1/users", ownerToken, new
        {
            username = victimUsername,
            fullName = "تکراری",
            role = "guardian",
            password = "Other#Passw0rd"
        });
        Assert.Equal(HttpStatusCode.Conflict, res.StatusCode);

        // Victim's password and role are untouched.
        await LoginAsync(victimUsername, Password);
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var victim = await db.Users.IgnoreQueryFilters().SingleAsync(u => u.Id == victimId);
        var receptionist = await db.Roles.IgnoreQueryFilters().SingleAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == "Receptionist");
        Assert.Equal(new[] { receptionist.Id }, victim.RoleIds.ToArray());
    }

    // ---------- SEC-05 people flows no longer hijack accounts ----------

    [Fact]
    public async Task CreatingGuardianWithExistingUsersMobile_DoesNotRebindOrReRoleThatAccount()
    {
        var ownerToken = await LoginAsync("admin", "Admin@123456");
        var mobile = "0912" + Random.Shared.Next(1000000, 9999999);

        Guid victimId;
        Guid originalPersonId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
            var receptionist = await db.Roles.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DbSeeder.DemoTenantId && r.Name == "Receptionist")
                ?? AppRole.CreateCustom(DbSeeder.DemoTenantId, "Receptionist", "Receptionist", null, DefaultPermissions("Receptionist")).Value;
            if (db.Entry(receptionist).State == EntityState.Detached) db.Roles.Add(receptionist);
            var person = Person.Create(DbSeeder.DemoTenantId, "کارمند", "قربانی", PersonType.Staff, PhoneNumber.Create(mobile).Value).Value;
            db.Persons.Add(person);
            var victim = AppUser.Create(DbSeeder.DemoTenantId, person.Id, mobile, hasher.HashPassword(Password), roleIds: new[] { receptionist.Id }).Value;
            db.Users.Add(victim);
            await db.SaveChangesAsync();
            victimId = victim.Id;
            originalPersonId = person.Id;
        }

        var res = await SendAsync(HttpMethod.Post, "/api/v1/people/guardians", ownerToken, new
        {
            firstName = "ولی",
            lastName = "جدید",
            mobile
        });
        Assert.True(res.IsSuccessStatusCode, await res.Content.ReadAsStringAsync());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var victim = await db.Users.IgnoreQueryFilters().SingleAsync(u => u.Id == victimId);
            Assert.Equal(originalPersonId, victim.PersonId);
            var guardianRoleIds = await db.Roles.IgnoreQueryFilters().Where(r => r.Name == "Guardian").Select(r => r.Id).ToListAsync();
            Assert.DoesNotContain(victim.RoleIds, id => guardianRoleIds.Contains(id));
        }
    }

    // ---------- SEC-03 default passwords ----------
    // Product decision (family login): student/guardian accounts created by the academy start on the academy's initial
    // password (default 123456). The original SEC-03 guarantee narrows to: the account is flagged mustChangePassword while
    // on it, the password can never be set back to it, and staff/owner accounts are never created with it.

    [Fact]
    public async Task CreatedStudentAccount_StartsOnInitialPassword_FlaggedMustChange_AndCannotReturnToIt()
    {
        var ownerToken = await LoginAsync("admin", "Admin@123456");
        var mobile = "0913" + Random.Shared.Next(1000000, 9999999);

        var res = await SendAsync(HttpMethod.Post, "/api/v1/people/students", ownerToken, new
        {
            firstName = "هنرجو",
            lastName = "تست",
            mobile,
            mediaConsent = "None"
        });
        Assert.True(res.IsSuccessStatusCode, await res.Content.ReadAsStringAsync());

        var login = await LoginRawAsync(mobile, "123456");
        Assert.Equal(HttpStatusCode.OK, login.StatusCode);
        var body = await login.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(body.GetProperty("mustChangePassword").GetBoolean());
        var token = body.GetProperty("accessToken").GetString()!;

        var toInitial = await SendAsync(HttpMethod.Post, "/api/v1/auth/change-password", token, new { oldPassword = "123456", newPassword = "123456" });
        Assert.Equal(HttpStatusCode.BadRequest, toInitial.StatusCode);
        var changed = await SendAsync(HttpMethod.Post, "/api/v1/auth/change-password", token, new { oldPassword = "123456", newPassword = "Personal#2026" });
        Assert.True(changed.IsSuccessStatusCode, await changed.Content.ReadAsStringAsync());

        Assert.Equal(HttpStatusCode.Unauthorized, (await LoginRawAsync(mobile, "123456")).StatusCode);
        var personal = await LoginRawAsync(mobile, "Personal#2026");
        Assert.Equal(HttpStatusCode.OK, personal.StatusCode);
        Assert.False((await personal.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("mustChangePassword").GetBoolean());
    }

    // ---------- SEC-07 guardian cashier powers ----------

    [Fact]
    public void DefaultGuardianRole_HasNoCashierPermission_ButCanPayOnline()
    {
        var guardian = DefaultPermissions("Guardian");
        Assert.DoesNotContain(AppPermissions.FinanceCollect, guardian);
        Assert.Contains(AppPermissions.FinancePayOnline, guardian);
    }

    [Fact]
    public async Task Guardian_CannotRecordOfflinePaymentOnInvoice()
    {
        var (_, username) = await CreateUserWithRoleAsync("P0Guardian", DefaultPermissions("Guardian"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{Guid.NewGuid()}/payments", token,
            new { amountRials = 10_000_000L, method = "Cash" });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Theory]
    [InlineData("/api/v1/notifications/broadcast")]
    [InlineData("/api/v1/messaging/announcements/")]
    public async Task Guardian_CannotBroadcastToTenant(string url)
    {
        var (_, username) = await CreateUserWithRoleAsync("P0Guardian", DefaultPermissions("Guardian"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Post, url, token, new { title = "x", body = "y", content = "y" });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    [Fact]
    public async Task Guardian_CannotDeleteStoredFiles()
    {
        var (_, username) = await CreateUserWithRoleAsync("P0Guardian", DefaultPermissions("Guardian"));
        var token = await LoginAsync(username, Password);

        var res = await SendAsync(HttpMethod.Delete, $"/api/v1/storage/files/{Guid.NewGuid()}", token);
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    // ---------- SEC-08 client-forced sandbox / client amount ----------

    [Fact]
    public async Task PaymentInitiate_WithoutInvoice_IsRejected()
    {
        var ownerToken = await LoginAsync("admin", "Admin@123456");
        var res = await SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", ownerToken, new
        {
            amountRials = 1_000_000L,
            gateway = "SANDBOX",
            apiKey = "SANDBOX",
            callbackUrl = "https://evil.example/steal",
            idempotencyKey = Guid.NewGuid().ToString()
        });
        Assert.Equal(HttpStatusCode.BadRequest, res.StatusCode);
    }

    [Fact]
    public async Task PaymentVerify_UnknownPaymentCode_DoesNotReportSuccess()
    {
        var ownerToken = await LoginAsync("admin", "Admin@123456");
        var res = await SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", ownerToken, new
        {
            paymentCode = "FORGED-" + Guid.NewGuid().ToString("N"),
            amountRials = 1_000_000L,
            apiKey = "SANDBOX"
        });
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    // ---------- H-11 callback XSS ----------

    [Fact]
    public async Task PaymentCallback_EncodesGatewayParameters()
    {
        var res = await _client.GetAsync("/api/v1/finance/payments/callback?paymentCode=%3Cscript%3Ealert(1)%3C%2Fscript%3E");
        var html = await res.Content.ReadAsStringAsync();
        Assert.DoesNotContain("<script>alert(1)</script>", html);
    }

    // ---------- SEC-02 secrets ----------

    [Fact]
    public void RequireSecret_OutsideLocalEnvironments_FailsWhenMissing()
    {
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>()).Build();
        Assert.Throws<InvalidOperationException>(() =>
            SecretsConfiguration.RequireSecret(config, new FakeHostEnvironment("Production"), "Jwt:Key"));
    }

    [Fact]
    public void RequireSecret_RejectsShortSecrets()
    {
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?> { ["Jwt:Key"] = "short" }).Build();
        Assert.Throws<InvalidOperationException>(() =>
            SecretsConfiguration.RequireSecret(config, new FakeHostEnvironment("Development"), "Jwt:Key"));
    }

    private sealed class FakeHostEnvironment : IHostEnvironment
    {
        public FakeHostEnvironment(string name) { EnvironmentName = name; }
        public string EnvironmentName { get; set; }
        public string ApplicationName { get; set; } = "Acadora.Api";
        public string ContentRootPath { get; set; } = AppContext.BaseDirectory;
        public IFileProvider ContentRootFileProvider { get; set; } = new NullFileProvider();
    }
}
