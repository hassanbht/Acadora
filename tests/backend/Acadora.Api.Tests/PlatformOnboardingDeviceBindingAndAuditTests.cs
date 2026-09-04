using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// P0-028 (seed نقش‌های سیستمی روی onboarding تننت جدید), P0-029 (device binding واقعی)
/// و P0-030 (audit interceptor سیستماتیک) — هر سه قبلاً کد داشتند ولی به هیچ endpoint/جریانی وصل نبودند.
/// </summary>
public class PlatformOnboardingDeviceBindingAndAuditTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public PlatformOnboardingDeviceBindingAndAuditTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token) => new(method, url)
    {
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task OnboardTenant_ThenOwnerLogsInViaOtp_WithSeededOwnerRoleAndFullPermissions()
    {
        var slug = "onboard-test-" + Guid.NewGuid().ToString("N")[..8];
        var ownerMobile = "0912" + Random.Shared.Next(1000000, 9999999);

        var onboardRes = await _client.PostAsJsonAsync("/api/v1/platform/tenants/onboard", new
        {
            name = "آموزشگاه تست راه‌اندازی",
            slug,
            ownerFullName = "زهرا محمدی",
            ownerMobile,
            ownerEmail = "owner@onboard-test.ir"
        });
        Assert.Equal(HttpStatusCode.Created, onboardRes.StatusCode);
        var onboardJson = await onboardRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(8, onboardJson.GetProperty("seededRolesCount").GetInt32());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var tenant = await db.Tenants.FirstOrDefaultAsync(t => t.Slug == slug);
            Assert.NotNull(tenant);
        }

        // Owner must be able to log in immediately via OTP — no manual setup step.
        var sendRes = await _client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = ownerMobile });
        Assert.Equal(HttpStatusCode.OK, sendRes.StatusCode);

        using var otpScope = _factory.Services.CreateScope();
        var smsGateway = (MockIranSmsGateway)otpScope.ServiceProvider.GetRequiredService<IIranSmsGateway>();
        var sentCode = smsGateway.SentMessages.Last(m => m.Receptor == ownerMobile).Tokens["code"];

        var verifyRes = await _client.PostAsJsonAsync("/api/v1/auth/verify-otp", new { phoneNumber = ownerMobile, code = sentCode });
        Assert.Equal(HttpStatusCode.OK, verifyRes.StatusCode);
        var verifyJson = await verifyRes.Content.ReadFromJsonAsync<JsonElement>();

        Assert.Equal("AcademyOwner", verifyJson.GetProperty("user").GetProperty("role").GetString());
        // AcademyOwner is seeded with the "*" wildcard, which the token issuer expands into the
        // full permission set — assert broad real access rather than the literal wildcard string.
        var capabilities = verifyJson.GetProperty("user").GetProperty("capabilities").EnumerateArray()
            .Select(c => c.GetString()).ToList();
        Assert.True(capabilities.Count > 10, $"expected AcademyOwner to have broad permissions, got {capabilities.Count}");
        Assert.Contains("academy.settings", capabilities);
    }

    [Fact]
    public async Task OnboardTenant_DuplicateSlug_ReturnsConflict()
    {
        var slug = "onboard-dup-" + Guid.NewGuid().ToString("N")[..8];
        var payload = new
        {
            name = "آموزشگاه اول",
            slug,
            ownerFullName = "علی رضایی",
            ownerMobile = "0912" + Random.Shared.Next(1000000, 9999999),
            ownerEmail = "a@dup-test.ir"
        };

        var first = await _client.PostAsJsonAsync("/api/v1/platform/tenants/onboard", payload);
        Assert.Equal(HttpStatusCode.Created, first.StatusCode);

        var second = await _client.PostAsJsonAsync("/api/v1/platform/tenants/onboard", payload with
        {
            ownerMobile = "0912" + Random.Shared.Next(1000000, 9999999)
        });
        Assert.Equal(HttpStatusCode.Conflict, second.StatusCode);
    }

    [Fact]
    public async Task Refresh_FromDifferentDeviceThanLogin_IsRejectedAndRevokesFamily()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", new
        {
            username = "admin",
            password = "Admin@123456",
            role = "AcademyOwner",
            deviceId = "device-A"
        });
        Assert.Equal(HttpStatusCode.OK, loginRes.StatusCode);
        var loginJson = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        var refreshToken = loginJson.GetProperty("refreshToken").GetString()!;

        var mismatchedRefresh = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new
        {
            refreshToken,
            deviceId = "device-B"
        });
        Assert.Equal(HttpStatusCode.Unauthorized, mismatchedRefresh.StatusCode);
        var errorBody = await mismatchedRefresh.Content.ReadAsStringAsync();
        Assert.Contains("auth.device_mismatch", errorBody);

        // Whole token family must now be revoked — even a retry with the correct device fails.
        var retryWithCorrectDevice = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new
        {
            refreshToken,
            deviceId = "device-A"
        });
        Assert.Equal(HttpStatusCode.Unauthorized, retryWithCorrectDevice.StatusCode);
    }

    [Fact]
    public async Task Refresh_FromSameDeviceAsLogin_Succeeds()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", new
        {
            username = "admin",
            password = "Admin@123456",
            role = "AcademyOwner",
            deviceId = "device-same-1"
        });
        var loginJson = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        var refreshToken = loginJson.GetProperty("refreshToken").GetString()!;

        var refreshRes = await _client.PostAsJsonAsync("/api/v1/auth/refresh", new
        {
            refreshToken,
            deviceId = "device-same-1"
        });
        Assert.Equal(HttpStatusCode.OK, refreshRes.StatusCode);
    }

    [Fact]
    public async Task CreatingStudent_WritesRealAuditLogEntry_NotEmptyAuditTable()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var token = (await loginRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;

        var uniqueName = "دانش‌آموز-حسابرسی-" + Guid.NewGuid().ToString("N")[..8];
        var createReq = Authorized(HttpMethod.Post, "/api/v1/people/students", token);
        createReq.Content = JsonContent.Create(new { firstName = uniqueName, lastName = "تست" });
        var createRes = await _client.SendAsync(createReq);
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var createdId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("personId").GetGuid();

        var logsRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/audit/logs?entityName=Person", token));
        Assert.Equal(HttpStatusCode.OK, logsRes.StatusCode);
        var logsBody = await logsRes.Content.ReadAsStringAsync();
        var logs = JsonSerializer.Deserialize<JsonElement>(logsBody).EnumerateArray().ToList();

        var matching = logs.FirstOrDefault(l => l.GetProperty("entityId").GetString() == createdId.ToString());
        Assert.True(matching.ValueKind != JsonValueKind.Undefined, "expected an audit log entry for the newly created student");
        Assert.Equal("Create", matching.GetProperty("actionType").GetString());
        var newValues = JsonSerializer.Deserialize<JsonElement>(matching.GetProperty("newValues").GetString()!);
        Assert.Equal(uniqueName, newValues.GetProperty("FirstName").GetString());
    }
}
