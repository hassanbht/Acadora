using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Modules.Finance.Domain;

namespace Acadora.Api.Tests;

public class SayadChequeTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;

    public SayadChequeTests(AcadoraApiTestFactory factory)
    {
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token, object? body = null) => new(method, url)
    {
        Content = body == null ? null : JsonContent.Create(body),
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task RegisterCheque_ThenTransitionToCollectionAndCleared_PersistsAndAppearsInList()
    {
        var token = await GetAdminTokenAsync();

        var registerRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/cheques/sayad", token, new
        {
            payerPersonId = Guid.NewGuid(),
            sayadId16Digits = "1234567890123456",
            bankName = "بانک ملی",
            amountRials = 50_000_000L,
            dueDate = DateOnly.FromDateTime(DateTime.UtcNow.AddDays(30))
        }));
        Assert.Equal(HttpStatusCode.Created, registerRes.StatusCode);
        var chequeId = (await registerRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var toCollectionRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/cheques/sayad/{chequeId}/status", token,
            new { newStatus = (int)ChequeStatus.InCollection }));
        Assert.Equal(HttpStatusCode.OK, toCollectionRes.StatusCode);

        var toClearedRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/cheques/sayad/{chequeId}/status", token,
            new { newStatus = (int)ChequeStatus.Cleared }));
        Assert.Equal(HttpStatusCode.OK, toClearedRes.StatusCode);
        var clearedJson = await toClearedRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Cleared", clearedJson.GetProperty("status").GetString());

        var listRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/cheques/sayad", token));
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        var listBody = await listRes.Content.ReadAsStringAsync();
        Assert.Contains(chequeId.ToString(), listBody);
        Assert.Contains("Cleared", listBody);
    }

    [Fact]
    public async Task TransitionToBounced_RequiresValidCheque_AndCannotBounceAlreadyCleared()
    {
        var token = await GetAdminTokenAsync();

        var registerRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/cheques/sayad", token, new
        {
            payerPersonId = Guid.NewGuid(),
            sayadId16Digits = "9876543210123456",
            bankName = "بانک ملت",
            amountRials = 20_000_000L,
            dueDate = DateOnly.FromDateTime(DateTime.UtcNow.AddDays(10))
        }));
        var chequeId = (await registerRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/cheques/sayad/{chequeId}/status", token, new { newStatus = (int)ChequeStatus.Cleared }));

        var bounceRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/cheques/sayad/{chequeId}/status", token,
            new { newStatus = (int)ChequeStatus.Bounced, reason = "موجودی ناکافی" }));

        Assert.Equal(HttpStatusCode.Conflict, bounceRes.StatusCode);
    }
}
