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
}
