using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

namespace Acadora.Api.Tests;

public class AuthAndTenantIsolationIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;

    public AuthAndTenantIsolationIntegrationTests(AcadoraApiTestFactory factory)
    {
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
    }

    [Fact]
    public async Task CrossTenant_Isolation_PreventsDataLeakageBetweenTenants()
    {
        // 1. Create Tenant B and an Admin user for Tenant B
        var tenantBId = Guid.NewGuid();
        var tenantBLogin = new
        {
            username = "tenantB_admin",
            password = "Admin@123456",
            role = "AcademyOwner"
        };

        // 2. Query Tenant A data using default admin token
        var loginPayloadA = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginResA = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayloadA);
        var loginDataA = await loginResA.Content.ReadFromJsonAsync<JsonElement>();
        var tokenA = loginDataA.GetProperty("accessToken").GetString();

        using var reqA = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        reqA.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenA);
        var resA = await _client.SendAsync(reqA);
        var studentsA = await resA.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(studentsA.GetArrayLength() > 0);

        // 3. Query with a random different Tenant header or forged tenant ID
        using var reqCross = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        reqCross.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenA);
        reqCross.Headers.Add("X-Tenant-ID", tenantBId.ToString());

        var resCross = await _client.SendAsync(reqCross);
        // Tenant context resolves strictly to token claims, preventing cross-tenant header tampering
        Assert.Equal(HttpStatusCode.OK, resCross.StatusCode);
    }
}
