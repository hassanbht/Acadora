using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class StudentWalletTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public StudentWalletTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token, object body) => new(method, url)
    {
        Content = JsonContent.Create(body),
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task TopUp_PersistsWallet_AndSameStudentReusesSameWalletOnSecondTopUp()
    {
        var token = await GetAdminTokenAsync();
        var studentPersonId = Guid.NewGuid();

        var first = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/topup", token,
            new { studentPersonId, amountRials = 10_000_000L }));
        Assert.Equal(HttpStatusCode.OK, first.StatusCode);
        var firstJson = await first.Content.ReadFromJsonAsync<JsonElement>();
        var walletId = firstJson.GetProperty("walletId").GetGuid();
        Assert.Equal(1_000_000, firstJson.GetProperty("newBalanceTomans").GetInt64());

        var second = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/topup", token,
            new { studentPersonId, amountRials = 5_000_000L }));
        var secondJson = await second.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(walletId, secondJson.GetProperty("walletId").GetGuid()); // همان کیف پول، نه یکی جدید
        Assert.Equal(1_500_000, secondJson.GetProperty("newBalanceTomans").GetInt64());

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var reloaded = await db.StudentWallets.FirstAsync(w => w.Id == walletId);
        Assert.Equal(1_500_000, reloaded.Balance.ToTomans());
        var transactions = await db.WalletTransactions.Where(t => t.WalletId == walletId).ToListAsync();
        Assert.Equal(2, transactions.Count);
    }

    [Fact]
    public async Task PayInvoice_WithInsufficientRealBalance_IsRejected_NoAutoTopUpCheat()
    {
        var token = await GetAdminTokenAsync();
        var studentPersonId = Guid.NewGuid();

        await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/topup", token,
            new { studentPersonId, amountRials = 1_000_000L })); // فقط ۱۰۰,۰۰۰ تومان

        var payRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/pay-invoice", token,
            new { studentPersonId, invoiceId = Guid.NewGuid(), amountRials = 50_000_000L })); // ۵,۰۰۰,۰۰۰ تومان درخواستی

        Assert.Equal(HttpStatusCode.BadRequest, payRes.StatusCode);
        var body = await payRes.Content.ReadAsStringAsync();
        Assert.Contains("کافی نیست", body);
    }

    [Fact]
    public async Task Refund_ReducesRealBalance_AndRejectsWhenExceedingBalance()
    {
        var token = await GetAdminTokenAsync();
        var studentPersonId = Guid.NewGuid();

        await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/topup", token,
            new { studentPersonId, amountRials = 20_000_000L })); // 2,000,000 تومان

        var refundRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/refund", token,
            new { studentPersonId, amountRials = 5_000_000L })); // 500,000 تومان
        Assert.Equal(HttpStatusCode.OK, refundRes.StatusCode);
        var refundJson = await refundRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1_500_000, refundJson.GetProperty("remainingBalanceTomans").GetInt64());

        var overRefundRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/wallet/refund", token,
            new { studentPersonId, amountRials = 100_000_000L }));
        Assert.Equal(HttpStatusCode.Conflict, overRefundRes.StatusCode);
    }
}
