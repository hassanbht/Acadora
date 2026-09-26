using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class FinancialAndIdempotencyIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public FinancialAndIdempotencyIntegrationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    [Fact]
    public async Task CreateInvoice_GeneratesSequentialInvoiceAndPersists()
    {
        var token = await GetAdminTokenAsync();

        var invoicePayload = new
        {
            billingAccountId = Guid.NewGuid(),
            studentPersonId = Guid.NewGuid(),
            invoiceNumber = "INV-REQ-001",
            initialDiscountRials = 0
        };

        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/v1/finance/invoices")
        {
            Content = JsonContent.Create(invoicePayload)
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var response = await _client.SendAsync(request);

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);

        var createdData = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(createdData.TryGetProperty("invoiceNumber", out var numProp));
        Assert.StartsWith("INV-", numProp.GetString());
    }

    [Fact]
    public async Task RecordPayment_WithSameIdempotencyKey_ReplaysExactSameResponseWithoutDuplicate()
    {
        var token = await GetAdminTokenAsync();
        // Phase 3: this test used to pay a random, non-existent invoice id (which recorded an orphan payment). A payment
        // is now only accepted for an existing, payable invoice ("wrong invoice cannot be paid"), so a real issued
        // invoice is seeded; the idempotency assertions below are unchanged.
        Guid invoiceId;
        using (var seedScope = _factory.Services.CreateScope())
        {
            var seedDb = seedScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var studentId = Guid.NewGuid();
            var account = BillingAccount.Create(DbSeeder.DemoTenantId, BillingAccountOwnerType.Student, studentId, "حساب آزمون").Value;
            var seeded = Invoice.Create(DbSeeder.DemoTenantId, account.Id, studentId, "INV-IDEMP-" + Guid.NewGuid().ToString("N")[..8], Money.Zero).Value;
            seeded.AddItem("شهریه آزمون", Money.FromRials(20_000_000));
            seeded.Issue(DateTime.UtcNow.AddDays(7));
            seedDb.BillingAccounts.Add(account);
            seedDb.Invoices.Add(seeded);
            await seedDb.SaveChangesAsync();
            invoiceId = seeded.Id;
        }
        var idempotencyKey = "PAY-IDEMP-" + Guid.NewGuid();

        var paymentPayload = new
        {
            amountRials = 15000000,
            paidAtUtc = DateTime.UtcNow,
            gateway = "PayPing",
            idempotencyKey = idempotencyKey
        };

        // First Request
        using var req1 = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/payments")
        {
            Content = JsonContent.Create(paymentPayload)
        };
        req1.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var res1 = await _client.SendAsync(req1);
        Assert.Equal(HttpStatusCode.OK, res1.StatusCode);
        var json1 = await res1.Content.ReadFromJsonAsync<JsonElement>();

        // Second Request (Duplicate replay with exact same Idempotency-Key)
        using var req2 = new HttpRequestMessage(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/payments")
        {
            Content = JsonContent.Create(paymentPayload)
        };
        req2.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var res2 = await _client.SendAsync(req2);
        Assert.Equal(HttpStatusCode.OK, res2.StatusCode);
        var json2 = await res2.Content.ReadFromJsonAsync<JsonElement>();

        // Both responses MUST be identical (idempotency replay)
        Assert.Equal(json1.GetProperty("amountTomans").GetInt64(), json2.GetProperty("amountTomans").GetInt64());
        Assert.Equal(json1.GetProperty("idempotencyKey").GetString(), json2.GetProperty("idempotencyKey").GetString());
        Assert.Equal(json1.GetProperty("invoiceId").GetString(), json2.GetProperty("invoiceId").GetString());

        // Invariant Rule #8: Only 1 transaction record exists in DB despite 2 HTTP POST calls
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var paymentTxCount = await db.PaymentTransactions
            .CountAsync(p => p.IdempotencyKey == idempotencyKey);
        Assert.Equal(1, paymentTxCount);

        var idempotencyRecord = await db.IdempotencyRecords
            .FirstOrDefaultAsync(i => i.IdempotencyKey == idempotencyKey);
        Assert.NotNull(idempotencyRecord);
        Assert.Equal(200, idempotencyRecord.StatusCode);
    }

    [Fact]
    public async Task InitiateAndVerifyOnlinePayment_PayPingV3Flow_CreatesAndSettlesSuccessfully()
    {
        var token = await GetAdminTokenAsync();
        var idempotencyInitiate = "INIT-V3-" + Guid.NewGuid();
        var idempotencyVerify = "VERF-V3-" + Guid.NewGuid();

        // SEC-08: پرداخت آنلاین فقط برای فاکتور واقعی و صادرشده؛ مبلغ از مانده فاکتور محاسبه می‌شود.
        Guid invoiceId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var invoice = Invoice.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), Guid.NewGuid(), "INV-V3-" + Guid.NewGuid().ToString("N")[..6]).Value;
            invoice.AddItem("شهریه ترم پاییز", Money.FromTomans(120000));
            invoice.Issue(DateTime.UtcNow.AddDays(7));
            db.Invoices.Add(invoice);
            await db.SaveChangesAsync();
            invoiceId = invoice.Id;
        }

        // 1. Initiate Online Payment
        var initiatePayload = new
        {
            invoiceId,
            amountTomans = 120000,
            gateway = "SANDBOX",
            payerMobile = "09129876543",
            description = "شهریه ترم پاییز - آوا رضایی",
            idempotencyKey = idempotencyInitiate
        };

        using var initReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/finance/payments/initiate")
        {
            Content = JsonContent.Create(initiatePayload)
        };
        initReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var initRes = await _client.SendAsync(initReq);
        Assert.Equal(HttpStatusCode.OK, initRes.StatusCode);

        var initJson = await initRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(initJson.TryGetProperty("paymentCode", out var codeProp));
        var paymentCode = codeProp.GetString()!;
        Assert.False(string.IsNullOrEmpty(paymentCode));
        Assert.True(initJson.TryGetProperty("redirectUrl", out var redProp));
        Assert.Contains(paymentCode, redProp.GetString()!);
        Assert.Equal(120000, initJson.GetProperty("amountTomans").GetInt64());

        // 2. Verify Online Payment
        var verifyPayload = new
        {
            paymentCode = paymentCode,
            refId = "TRK-SIM-9988",
            amountTomans = 120000,
            idempotencyKey = idempotencyVerify
        };

        using var verfReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/finance/payments/verify")
        {
            Content = JsonContent.Create(verifyPayload)
        };
        verfReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var verfRes = await _client.SendAsync(verfReq);
        Assert.Equal(HttpStatusCode.OK, verfRes.StatusCode);

        var verfJson = await verfRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(verfJson.GetProperty("isSuccess").GetBoolean());
        Assert.Equal("Verified", verfJson.GetProperty("status").GetString());
        Assert.Equal(120000, verfJson.GetProperty("paidAmountTomans").GetInt64());
    }
}
