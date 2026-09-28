using System.Net;
using System.Net.Http.Json;
using Acadora.Api.Security;

namespace Acadora.Api.Tests;

/// <summary>
/// SEC-03 (audit test 1.5) with the family initial password: spraying "123456" over many usernames is throttled
/// server-wide, while logins with a personal password keep working. Own factory — the throttle is process-wide state.
/// </summary>
public sealed class FamilyLoginSprayTests : IAsyncLifetime
{
    private readonly AcadoraApiTestFactory _factory = new();

    public Task InitializeAsync() => Task.CompletedTask;
    public Task DisposeAsync() => _factory.DisposeAsync().AsTask();

    [Fact]
    public async Task InitialPasswordSpray_OverManyUsernames_IsThrottled_PersonalPasswordLoginStillWorks()
    {
        var client = _factory.CreateClient();
        for (var i = 0; i < FamilyLoginProvisioner.InitialPasswordFailureLimit; i++)
        {
            var res = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "0916" + (1000000 + i), password = "123456" });
            Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
        }

        var blocked = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "09169999999", password = "123456" });
        Assert.Equal(HttpStatusCode.TooManyRequests, blocked.StatusCode);

        var owner = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        Assert.Equal(HttpStatusCode.OK, owner.StatusCode);
    }
}
