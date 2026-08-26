using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Xunit;

namespace Acadora.Api.Tests;

public class Phase12ProductionReadinessIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;

    public Phase12ProductionReadinessIntegrationTests(AcadoraApiTestFactory factory)
    {
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task HealthLiveProbe_Returns200Ok_AndServerDetails()
    {
        var response = await _client.GetAsync("/healthz/live");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var data = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(data.TryGetProperty("status", out var statusProp));
        Assert.Equal("Live", statusProp.GetString());

        Assert.True(data.TryGetProperty("framework", out var fwProp));
        Assert.Equal(".NET 10.0 Modular Monolith", fwProp.GetString());
    }

    [Fact]
    public async Task HealthReadyProbe_Returns200Ok_AndDatabaseConnected()
    {
        var response = await _client.GetAsync("/healthz/ready");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var data = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(data.TryGetProperty("status", out var statusProp));
        Assert.Equal("Ready", statusProp.GetString());

        Assert.True(data.TryGetProperty("database", out var dbProp));
        Assert.Equal("Connected", dbProp.GetString());
    }

    [Fact]
    public async Task HealthOutboxProbe_Returns200Ok_AndHealthyQueueStatus()
    {
        var response = await _client.GetAsync("/healthz/outbox");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var data = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(data.TryGetProperty("status", out var statusProp));
        Assert.Equal("Healthy", statusProp.GetString());
    }
}
