using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Fake SizPay route service: issues tokens, remembers amount/order per token, and answers Confirm the way the real
/// service does. <see cref="DeclineTokens"/> simulates a failed/unconfirmed payment; <see cref="AmountOverride"/> a
/// tampered amount. No real network or credentials are involved.
/// </summary>
public sealed class FakeSizPayHandler : HttpMessageHandler
{
    private int _next;
    public List<(string Path, JsonElement Body)> Requests { get; } = new();
    public Dictionary<string, (long Amount, string OrderId)> Issued { get; } = new();
    public HashSet<string> DeclineTokens { get; } = new();
    public long? AmountOverride { get; set; }
    /// <summary>Phase 7: provider outage — GetToken / Confirm fail at the network level (timeout / connection refused).</summary>
    public bool TokenUnavailable { get; set; }
    public bool ConfirmUnavailable { get; set; }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync(cancellationToken)).RootElement.Clone();
        var path = request.RequestUri!.AbsolutePath;
        if ((TokenUnavailable && path.EndsWith("/api/Payment/GetToken", StringComparison.Ordinal)) ||
            (ConfirmUnavailable && path.EndsWith("/api/Payment/Confirm", StringComparison.Ordinal)))
            throw new TaskCanceledException("simulated SizPay timeout");
        lock (Requests) Requests.Add((path, body));
        if (path.EndsWith("/api/Payment/GetToken", StringComparison.Ordinal))
        {
            var token = "TK-" + Interlocked.Increment(ref _next);
            lock (Issued) Issued[token] = (body.GetProperty("Amount").GetInt64(), body.GetProperty("OrderID").GetString()!);
            return Json(new { ResCod = 0, Message = "OK", Token = token });
        }
        if (path.EndsWith("/api/Payment/Confirm", StringComparison.Ordinal))
        {
            var token = body.GetProperty("Token").GetString()!;
            if (DeclineTokens.Contains(token) || !Issued.TryGetValue(token, out var issued))
                return Json(new { ResCod = 51, Message = "تراکنش ناموفق" });
            return Json(new
            {
                ResCod = 0, Message = "موفق", Amount = AmountOverride ?? issued.Amount, CardNo = "603799******1234", TransNo = "T" + token,
                RefNo = 123456789L, TraceNo = "TR-" + token, OrderID = issued.OrderId, Token = token
            });
        }
        return new HttpResponseMessage(HttpStatusCode.NotFound);
    }

    private static HttpResponseMessage Json(object o) => new(HttpStatusCode.OK) { Content = JsonContent.Create(o, options: new JsonSerializerOptions { PropertyNamingPolicy = null }) };
}

/// <summary>Synthetic SizPay credentials in SizPay's packed key format (NOT a real merchant key).</summary>
public static class FakeSizPayCredentials
{
    public const string Merchant = "500118980400008"; // SizPay's public sample merchant/terminal ids
    public const string Terminal = "18001507";
    public static readonly string Key = Convert.ToBase64String(Enumerable.Range(1, 32).Select(i => (byte)i).ToArray());
    public static readonly string IV = Convert.ToBase64String(Enumerable.Range(100, 16).Select(i => (byte)i).ToArray());

    public static string KeyData()
    {
        var ids = Convert.ToBase64String(Encoding.UTF8.GetBytes(Merchant + Terminal));
        return "V0" + ids.Length.ToString("000") + ids + Key.Length.ToString("000") + Key + IV.Length.ToString("000") + IV;
    }
}

/// <summary>Unit tests of the SizPay adapter (no host).</summary>
public class Phase4SizPayGatewayTests
{
    [Fact]
    public void KeyData_PackedFormat_ResolvesMerchantTerminalKeyAndIv()
    {
        var options = new SizPayOptions { KeyData = FakeSizPayCredentials.KeyData() };
        var c = options.Resolve()!;
        Assert.Equal(FakeSizPayCredentials.Merchant, c.MerchantId);
        Assert.Equal(FakeSizPayCredentials.Terminal, c.TerminalId);
        Assert.Equal(FakeSizPayCredentials.Key, c.Key);
        Assert.Equal(FakeSizPayCredentials.IV, c.IV);
        Assert.True(options.IsConfigured);
        Assert.False(new SizPayOptions { KeyData = "V0999broken" }.IsConfigured);
        Assert.False(new SizPayOptions().IsConfigured);
    }

    [Fact]
    public void SignData_IsAesOfCsvPlusHmac_RoundTrips_AndEmptyWithoutSignKey()
    {
        var c = new ResolvedSizPayCredentials("m", "t", FakeSizPayCredentials.Key, FakeSizPayCredentials.IV, "sign-key", "https://rt.sizpay.ir");
        var sign = SizPayPaymentGateway.SignData(c, "m,t,1000,1405/07/04,order,ret,extra,");
        Assert.True(sign.IsSuccess);
        using var aes = Aes.Create();
        aes.Key = Convert.FromBase64String(c.Key);
        var plain = Encoding.UTF8.GetString(aes.DecryptCbc(Convert.FromBase64String(sign.Value), Convert.FromBase64String(c.IV)));
        var csv = plain[..plain.LastIndexOf(',')];
        var mac = plain[(plain.LastIndexOf(',') + 1)..];
        Assert.Equal("m,t,1000,1405/07/04,order,ret,extra,", csv);
        Assert.Equal(Convert.ToBase64String(HMACSHA256.HashData(Encoding.UTF8.GetBytes("sign-key"), Encoding.UTF8.GetBytes(csv))), mac);
        Assert.Equal(string.Empty, SizPayPaymentGateway.SignData(c with { SignKey = null }, "x").Value);
    }

    [Fact]
    public async Task GetToken_SendsServerAmountInRials_PascalCase_KeyAndIvAsUserPassword()
    {
        var handler = new FakeSizPayHandler();
        var gateway = new SizPayPaymentGateway(new HttpClient(handler), new SizPayOptions { KeyData = FakeSizPayCredentials.KeyData() });
        var order = Guid.NewGuid().ToString();
        var intent = await gateway.CreatePaymentIntentAsync(Money.FromRials(1_230_000), "https://api.test/cb", new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), ClientRefId: order), "");
        Assert.True(intent.IsSuccess);
        Assert.StartsWith("TK-", intent.Value.Authority);
        var body = handler.Requests.Single().Body;
        Assert.Equal(1_230_000, body.GetProperty("Amount").GetInt64());
        Assert.Equal(order, body.GetProperty("OrderID").GetString());
        Assert.Equal(FakeSizPayCredentials.Merchant, body.GetProperty("MerchantID").GetString());
        Assert.Equal(FakeSizPayCredentials.Key, body.GetProperty("UserName").GetString());
        Assert.Equal("https://api.test/cb", body.GetProperty("ReturnURL").GetString());
    }

    [Fact]
    public async Task Confirm_SucceedsOnlyWithResCod0_ExpectedAmount_AndExpectedOrder()
    {
        var handler = new FakeSizPayHandler();
        var gateway = new SizPayPaymentGateway(new HttpClient(handler), new SizPayOptions { KeyData = FakeSizPayCredentials.KeyData() });
        var order = Guid.NewGuid().ToString();
        var token = (await gateway.CreatePaymentIntentAsync(Money.FromRials(500_000), "https://api.test/cb", new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), ClientRefId: order), "")).Value.Authority;

        var ok = await gateway.VerifyPaymentAsync(token, Money.FromRials(500_000), "", order);
        Assert.True(ok.Value.IsSuccess);
        Assert.Equal("TR-" + token, ok.Value.TrackingCode);
        Assert.Equal("603799******1234", ok.Value.CardNumberMasked);

        Assert.False((await gateway.VerifyPaymentAsync(token, Money.FromRials(500_000), "", Guid.NewGuid().ToString())).Value.IsSuccess); // other order
        Assert.False((await gateway.VerifyPaymentAsync(token, Money.FromRials(400_000), "", order)).Value.IsSuccess);                      // other amount
        handler.DeclineTokens.Add(token);
        Assert.False((await gateway.VerifyPaymentAsync(token, Money.FromRials(500_000), "", order)).Value.IsSuccess);                      // ResCod ≠ 0
    }
}

/// <summary>API host configured for SizPay with a fake route service.</summary>
public sealed class SizPayApiTestFactory : AcadoraApiTestFactory
{
    public FakeSizPayHandler Handler { get; } = new();
    public const string PublicBase = "https://api.acadora.test";

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        base.ConfigureWebHost(builder);
        builder.ConfigureAppConfiguration((_, config) => config.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["PaymentGateway:Provider"] = "SizPay",
            ["PaymentGateway:PublicBaseUrl"] = PublicBase,
            ["PaymentGateway:SizPay:KeyData"] = FakeSizPayCredentials.KeyData()
        }));
        builder.ConfigureTestServices(services => services.AddHttpClient<SizPayPaymentGateway>().ConfigurePrimaryHttpMessageHandler(() => Handler));
    }
}

public sealed class Phase4SizPayFixture : IAsyncLifetime
{
    public SizPayApiTestFactory Factory { get; } = new();
    public Phase4Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;
    public HttpClient Anonymous { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        Api = new Phase3Api(Factory.CreateClient());
        Anonymous = Factory.CreateClient();
        Data = await Phase4Data.SeedAsync(Factory.Services);
    }

    public Task DisposeAsync() => Factory.DisposeAsync().AsTask();
}

/// <summary>
/// Phase 4 (P1 + SizPay): the B2C checkout through the SizPay gateway — start page posts the server's token, the
/// gateway return is tied to our attempt (Token + OrderID) and settled only after a server-to-server Confirm with the
/// expected amount; repeated/duplicate callbacks settle once; a failed callback leaves the registration pending.
/// </summary>
public class Phase4SizPayFlowTests : IClassFixture<Phase4SizPayFixture>
{
    private readonly Phase4SizPayFixture _f;
    public Phase4SizPayFlowTests(Phase4SizPayFixture fixture) => _f = fixture;

    private async Task<(JsonElement Registration, JsonElement Start)> StartCheckoutAsync(string last)
    {
        var (reg, _) = await CreateRegistrationAsync(last);
        var start = await Phase3Api.JsonAsync(await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_b",
            new { invoiceId = Phase4Api.Id(reg, "invoice", "id"), amountRials = 1, idempotencyKey = Guid.NewGuid().ToString() }));
        return (reg, start);
    }

    private async Task<(JsonElement Registration, Guid Student)> CreateRegistrationAsync(string last)
    {
        var p3 = _f.Data.P3;
        Guid student;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Persistence.AppDbContext>();
            var p = Acadora.Modules.Core.Domain.Person.Create(p3.TenantA, "سیزپی", last, Acadora.Modules.Core.Domain.PersonType.Student,
                PhoneNumber.Create("0918" + Random.Shared.Next(1000000, 9999999)).Value, birthDateUtc: DateTime.UtcNow.AddYears(-20)).Value;
            var profile = Acadora.Modules.Core.Domain.StudentProfile.Create(p3.TenantA, p.Id, Acadora.Modules.Core.Domain.StudentStatus.Active).Value;
            profile.AssignHomeBranch(p3.BranchA);
            db.Persons.Add(p);
            db.StudentProfiles.Add(profile);
            db.GuardianStudentLinks.Add(Acadora.Modules.Core.Domain.GuardianStudentLink.Create(p3.TenantA, p3.GuardianB, p.Id));
            await db.SaveChangesAsync();
            student = p.Id;
        }
        var reg = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(student, _f.Data.ClassP4)), HttpStatusCode.Created);
        return (reg, student);
    }

    private Task<HttpResponseMessage> CallbackAsync(string token, string orderId, int resCod = 0) =>
        _f.Anonymous.PostAsync("/api/v1/finance/payments/sizpay/callback", new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["ResCod"] = resCod.ToString(), ["Message"] = "x", ["Token"] = token, ["OrderID"] = orderId,
            ["MerchantID"] = FakeSizPayCredentials.Merchant, ["TerminalID"] = FakeSizPayCredentials.Terminal
        }));

    [Fact]
    public async Task Checkout_StartPage_Callback_ConfirmSettlesOnce_RegistrationApproved()
    {
        var (reg, start) = await StartCheckoutAsync("موفق");
        Assert.Equal("SizPay", Phase4Api.Str(start, "gateway"));
        var final = Phase4Api.Long(reg, "pricing", "finalAmountRials");
        Assert.Equal(final, Phase4Api.Long(start, "amountRials")); // client asked for 1 rial; server charges the due amount
        var token = Phase4Api.Str(start, "paymentCode");
        var orderId = Phase4Api.Str(start, "transactionId");
        Assert.Equal(final, _f.Factory.Handler.Issued[token].Amount);
        Assert.StartsWith(SizPayApiTestFactory.PublicBase + "/api/v1/finance/payments/sizpay/start?token=", Phase4Api.Str(start, "redirectUrl"));

        // Before the gateway return, verify reports Pending (never a premature failure).
        var early = await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", "p3_guardian_b", new { paymentCode = token });
        Assert.Equal(HttpStatusCode.Accepted, early.StatusCode);

        var page = await _f.Anonymous.GetStringAsync($"/api/v1/finance/payments/sizpay/start?token={Uri.EscapeDataString(token)}");
        Assert.Contains("https://rt.sizpay.ir/Route/Payment", page);
        Assert.Contains($"value=\"{token}\"", page);

        for (var i = 0; i < 3; i++)
        {
            var cb = await CallbackAsync(token, orderId);
            Assert.Equal(HttpStatusCode.OK, cb.StatusCode);
            Assert.Contains("پرداخت تأیید شد", await cb.Content.ReadAsStringAsync());
        }
        var verify = await Phase3Api.JsonAsync(await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", "p3_guardian_b", new { paymentCode = token }));
        Assert.Equal("PaymentSucceeded", Phase4Api.Str(verify, "paymentState"));
        Assert.Equal("Approved", Phase4Api.Str(verify, "registrationStatus"));

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Persistence.AppDbContext>();
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        Assert.Equal(final, (await db.Invoices.SingleAsync(i => i.Id == invoiceId)).PaidAmount.Rials); // one financial effect
        Assert.Equal(1, _f.Factory.Handler.Requests.Count(r => r.Path.EndsWith("/Confirm") && r.Body.GetProperty("Token").GetString() == token));
    }

    [Fact]
    public async Task Callback_ForeignOrForgedOrder_Invalid_FailedResult_LeavesRegistrationPending()
    {
        var (reg, start) = await StartCheckoutAsync("ناموفق");
        var token = Phase4Api.Str(start, "paymentCode");
        var forged = await CallbackAsync(token, Guid.NewGuid().ToString());
        Assert.Contains("درخواست نامعتبر", await forged.Content.ReadAsStringAsync());

        var failed = await CallbackAsync(token, Phase4Api.Str(start, "transactionId"), resCod: 17);
        Assert.Contains("پرداخت ناموفق", await failed.Content.ReadAsStringAsync());
        var detail = await Phase3Api.JsonAsync(await _f.Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_guardian_b"));
        Assert.Equal("PendingPayment", Phase4Api.Str(detail, "status"));
        // A forged "success" callback after the failure cannot resurrect the attempt: the result comes only from the
        // server-to-server Confirm, which does not confirm a failed payment.
        _f.Factory.Handler.DeclineTokens.Add(token);
        var late = await CallbackAsync(token, Phase4Api.Str(start, "transactionId"));
        Assert.DoesNotContain("پرداخت تأیید شد", await late.Content.ReadAsStringAsync());
        Assert.Equal("PendingPayment", Phase4Api.Str(await Phase3Api.JsonAsync(await _f.Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_guardian_b")), "status"));
    }

    [Fact]
    public async Task Callback_Success_ButGatewayConfirmsOtherAmount_NotSettled()
    {
        var (reg, start) = await StartCheckoutAsync("مبلغ‌دیگر");
        _f.Factory.Handler.AmountOverride = 1_000;
        try
        {
            var cb = await CallbackAsync(Phase4Api.Str(start, "paymentCode"), Phase4Api.Str(start, "transactionId"));
            Assert.Contains("پرداخت ناموفق", await cb.Content.ReadAsStringAsync());
        }
        finally
        {
            _f.Factory.Handler.AmountOverride = null;
        }
        Assert.Equal("PendingPayment", Phase4Api.Str(await Phase3Api.JsonAsync(await _f.Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_guardian_b")), "status"));
    }

    // ---------------- Phase 7 (§42/§63): provider outage never settles, never blocks a later retry ----------------

    [Fact]
    public async Task ProviderUnavailableAtInitiate_FailsSafely_NoSettlement_RetryLaterSucceeds()
    {
        var (reg, _) = await CreateRegistrationAsync("قطعی");
        var invoice = Phase4Api.Id(reg, "invoice", "id");
        _f.Factory.Handler.TokenUnavailable = true;
        try
        {
            var down = await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_b",
                new { invoiceId = invoice, amountRials = 1, idempotencyKey = Guid.NewGuid().ToString() });
            Assert.True((int)down.StatusCode >= 400, $"initiate during outage returned {(int)down.StatusCode}");
        }
        finally
        {
            _f.Factory.Handler.TokenUnavailable = false;
        }

        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Persistence.AppDbContext>();
            Assert.Equal(0, (await db.Invoices.SingleAsync(i => i.Id == invoice)).PaidAmount.Rials);
            Assert.DoesNotContain(await db.PaymentTransactions.Where(t => t.InvoiceId == invoice).ToListAsync(),
                t => t.Status == Acadora.Modules.Finance.Domain.PaymentStatus.Verified);
        }

        // After the outage a new attempt is possible (the failed one does not hold the invoice).
        var retry = await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_b",
            new { invoiceId = invoice, amountRials = 1, idempotencyKey = Guid.NewGuid().ToString() });
        Assert.Equal(HttpStatusCode.OK, retry.StatusCode);
    }

    [Fact]
    public async Task ProviderTimeoutAtConfirm_NotSettled_DelayedCallbackAfterRecovery_SettlesExactlyOnce()
    {
        var (reg, student) = await CreateRegistrationAsync("تاخیر");
        var start = await Phase3Api.JsonAsync(await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_b",
            new { invoiceId = Phase4Api.Id(reg, "invoice", "id"), amountRials = 1, idempotencyKey = Guid.NewGuid().ToString() }));
        var token = Phase4Api.Str(start, "paymentCode");
        var orderId = Phase4Api.Str(start, "transactionId");
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        var final = Phase4Api.Long(reg, "pricing", "finalAmountRials");

        _f.Factory.Handler.ConfirmUnavailable = true;
        try
        {
            var during = await CallbackAsync(token, orderId);
            Assert.DoesNotContain("پرداخت تأیید شد", await during.Content.ReadAsStringAsync());
        }
        finally
        {
            _f.Factory.Handler.ConfirmUnavailable = false;
        }

        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Persistence.AppDbContext>();
            Assert.Equal(0, (await db.Invoices.SingleAsync(i => i.Id == invoiceId)).PaidAmount.Rials);
        }

        // The gateway retries its return (or the customer refreshes): settled once, never twice.
        for (var i = 0; i < 2; i++) await CallbackAsync(token, orderId);
        var verify = await Phase3Api.JsonAsync(await _f.Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", "p3_guardian_b", new { paymentCode = token }));
        Assert.Equal("PaymentSucceeded", Phase4Api.Str(verify, "paymentState"));

        using var check = _f.Factory.Services.CreateScope();
        var db2 = check.ServiceProvider.GetRequiredService<Acadora.Infrastructure.Persistence.AppDbContext>();
        Assert.Equal(final, (await db2.Invoices.SingleAsync(i => i.Id == invoiceId)).PaidAmount.Rials);
        Assert.Equal(1, await db2.Enrollments.CountAsync(e => e.StudentPersonId == student));
    }
}
