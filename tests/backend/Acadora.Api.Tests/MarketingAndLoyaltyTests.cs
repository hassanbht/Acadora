using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class MarketingAndLoyaltyTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public MarketingAndLoyaltyTests(AcadoraApiTestFactory factory)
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

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token) => new(method, url)
    {
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task LandingPage_CreateThenSubmitLead_PersistsBothAndUpdatesCounters()
    {
        var token = await GetAdminTokenAsync();
        var slug = "landing-test-" + Guid.NewGuid().ToString("N")[..8];

        var createRequest = Authorized(HttpMethod.Post, "/api/v1/marketing/landing-pages", token);
        createRequest.Content = JsonContent.Create(new
        {
            slug,
            title = "کمپین تست ثبت‌نام پاییز",
            courseId = Guid.NewGuid(),
            heroHeadline = "ثبت‌نام پاییزه با ۲۰٪ تخفیف"
        });
        var createRes = await _client.SendAsync(createRequest);
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var createJson = await createRes.Content.ReadFromJsonAsync<JsonElement>();
        var landingPageId = createJson.GetProperty("id").GetGuid();

        // Public, anonymous — no auth header — mirrors a real visitor hitting the campaign page.
        var leadRes = await _client.PostAsJsonAsync("/api/v1/marketing/landing-leads", new
        {
            landingPageId,
            studentName = "علی محمدی",
            phoneNumber = "09121234567",
            utmSource = "instagram",
            utmMedium = "cpc",
            utmCampaign = "fall-2025"
        });
        Assert.Equal(HttpStatusCode.Created, leadRes.StatusCode);

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var landing = await db.CampaignLandingPages.FirstAsync(x => x.Id == landingPageId);
            Assert.Equal(1, landing.TotalLeads);

            var lead = await db.LandingLeadConversions.FirstOrDefaultAsync(x => x.LandingPageId == landingPageId);
            Assert.NotNull(lead);
            Assert.Equal("علی محمدی", lead!.StudentName);
            Assert.Equal("instagram", lead.UtmSource);
        }

        var perfRes = await _client.SendAsync(
            Authorized(HttpMethod.Get, $"/api/v1/marketing/landing-pages/{landingPageId}/performance", token));
        Assert.Equal(HttpStatusCode.OK, perfRes.StatusCode);
        var perfJson = await perfRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1, perfJson.GetProperty("totalLeads").GetInt32());
        Assert.Equal(1, perfJson.GetProperty("leadsBySource").GetProperty("instagram").GetInt32());
    }

    [Fact]
    public async Task LandingLeads_UnknownLandingPageId_ReturnsNotFound()
    {
        var res = await _client.PostAsJsonAsync("/api/v1/marketing/landing-leads", new
        {
            landingPageId = Guid.NewGuid(),
            studentName = "تست",
            phoneNumber = "09120000000"
        });

        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    [Fact]
    public async Task LoyaltyPointsSummary_ReflectsRealLedgerBalance_NotHardcodedSample()
    {
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            // Phase 1 (L-10): the ledger is keyed by the student's PERSON id. This test used to seed it with the
            // admin's USER id, which only matched because the endpoint compared StudentPersonId to UserId.
            var adminPersonId = await db.Users.IgnoreQueryFilters()
                .Where(u => u.Id == DbSeeder.DemoUserId).Select(u => u.PersonId).SingleAsync();
            var entry1 = LoyaltyPointLedgerEntry.Record(DbSeeder.DemoTenantId, adminPersonId,
                LoyaltyPointTransactionType.EarnedForAttendance, 150, currentBalance: 0, description: "حضور مستمر");
            db.LoyaltyPointLedgerEntries.Add(entry1);
            await db.SaveChangesAsync();

            var entry2 = LoyaltyPointLedgerEntry.Record(DbSeeder.DemoTenantId, adminPersonId,
                LoyaltyPointTransactionType.EarnedForEvent, 130, currentBalance: entry1.BalanceAfter, description: "شرکت در رویداد");
            db.LoyaltyPointLedgerEntries.Add(entry2);
            await db.SaveChangesAsync();
        }

        var token = await GetAdminTokenAsync();
        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/crm/loyalty/points-summary", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var json = await res.Content.ReadFromJsonAsync<JsonElement>();

        // Real ledger balance must drive the response — never the old hardcoded 450/Gold sample.
        var availablePoints = json.GetProperty("availablePoints").GetInt32();
        Assert.True(availablePoints >= 280, $"expected at least the 280 points just seeded, got {availablePoints}");
        Assert.NotEqual(450, availablePoints);
    }
}
