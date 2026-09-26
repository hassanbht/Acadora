using System.Net;
using Acadora.Api.Payments;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 6 (§32) — gateway credentials are tenant-owned end to end. The host is configured with server-wide SizPay
/// credentials (<see cref="FakeSizPayCredentials"/> = the "platform" terminal) on purpose: no tenant other than the
/// Development/Testing demo tenant may ever be started, confirmed or tested with them — neither when it has its own row
/// (its own terminal is used) nor when it has none (the payment is refused instead of silently using the platform's).
/// </summary>
public class Phase6PaymentIsolationTests : IClassFixture<SizPayApiTestFactory>
{
    private const string MerchantX = "700000000000001", TerminalX = "70000001";
    private const string MerchantY = "800000000000002", TerminalY = "80000002";
    private readonly SizPayApiTestFactory _factory;

    public Phase6PaymentIsolationTests(SizPayApiTestFactory factory) => _factory = factory;

    private async Task<(Guid TenantX, Guid TenantY, Guid TenantNone)> SeedTenantsAsync()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var protector = scope.ServiceProvider.GetRequiredService<IPaymentCredentialProtector>();
        var (x, y, none) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        db.TenantPaymentConfigs.Add(TenantPaymentConfig.CreateSizPay(x, MerchantX, TerminalX, "key-x", "iv-x", null, null, "X", false, protector).Value);
        db.TenantPaymentConfigs.Add(TenantPaymentConfig.CreateSizPay(y, MerchantY, TerminalY, "key-y", "iv-y", null, null, "Y", false, protector).Value);
        // Tenant "none" only has a PayPing row: it must never be used for (or mistaken as) SizPay credentials.
        db.TenantPaymentConfigs.Add(TenantPaymentConfig.CreatePayPing(none, "payping-key-none", "None", false, protector).Value);
        await db.SaveChangesAsync();
        return (x, y, none);
    }

    private async Task<PaymentTransaction> NewSizPayAttemptAsync(Guid tenantId, long rials)
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var attempt = PaymentTransaction.Initiate(tenantId, Guid.NewGuid(), Money.FromRials(rials), Guid.NewGuid().ToString(), SizPayPaymentGateway.Provider).Value;
        var token = "ISO-" + Guid.NewGuid().ToString("N")[..10];
        attempt.SetAuthority(token, token);
        db.PaymentTransactions.Add(attempt);
        await db.SaveChangesAsync();
        return attempt;
    }

    private Task<HttpResponseMessage> CallbackAsync(PaymentTransaction attempt) =>
        _factory.CreateClient().PostAsync("/api/v1/finance/payments/sizpay/callback", new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["ResCod"] = "0", ["Message"] = "x", ["Token"] = attempt.PaymentCode!, ["OrderID"] = attempt.Id.ToString()
        }));

    [Fact]
    public async Task StartPage_UsesEachTenantsOwnTerminal_AndNeverThePlatformCredentials()
    {
        var (x, y, none) = await SeedTenantsAsync();
        var client = _factory.CreateClient();

        var pageX = await client.GetStringAsync($"/api/v1/finance/payments/sizpay/start?token={(await NewSizPayAttemptAsync(x, 10_000)).PaymentCode}");
        Assert.Contains($"value=\"{MerchantX}\"", pageX);
        Assert.Contains($"value=\"{TerminalX}\"", pageX);
        Assert.DoesNotContain(MerchantY, pageX);
        Assert.DoesNotContain(FakeSizPayCredentials.Merchant, pageX);

        var pageY = await client.GetStringAsync($"/api/v1/finance/payments/sizpay/start?token={(await NewSizPayAttemptAsync(y, 10_000)).PaymentCode}");
        Assert.Contains($"value=\"{MerchantY}\"", pageY);
        Assert.DoesNotContain(MerchantX, pageY);

        // No SizPay row (only PayPing): refused — the platform terminal is not a fallback.
        var pageNone = await client.GetStringAsync($"/api/v1/finance/payments/sizpay/start?token={(await NewSizPayAttemptAsync(none, 10_000)).PaymentCode}");
        Assert.DoesNotContain(FakeSizPayCredentials.Merchant, pageNone);
        Assert.DoesNotContain("<form", pageNone);
    }

    [Fact]
    public async Task Callback_ConfirmsWithTheAttemptTenantsCredentials_NoPlatformFallback()
    {
        var (x, y, none) = await SeedTenantsAsync();

        var attemptX = await NewSizPayAttemptAsync(x, 25_000);
        lock (_factory.Handler.Issued) _factory.Handler.Issued[attemptX.PaymentCode!] = (25_000, attemptX.Id.ToString());
        Assert.Equal(HttpStatusCode.OK, (await CallbackAsync(attemptX)).StatusCode);
        var confirmX = _factory.Handler.Requests.Last(r => r.Path.EndsWith("/Confirm") && r.Body.GetProperty("Token").GetString() == attemptX.PaymentCode);
        Assert.Equal(MerchantX, confirmX.Body.GetProperty("MerchantID").GetString());
        Assert.Equal(TerminalX, confirmX.Body.GetProperty("TerminalID").GetString());
        Assert.Equal("key-x", confirmX.Body.GetProperty("UserName").GetString());

        var attemptY = await NewSizPayAttemptAsync(y, 30_000);
        lock (_factory.Handler.Issued) _factory.Handler.Issued[attemptY.PaymentCode!] = (30_000, attemptY.Id.ToString());
        await CallbackAsync(attemptY);
        var confirmY = _factory.Handler.Requests.Last(r => r.Path.EndsWith("/Confirm") && r.Body.GetProperty("Token").GetString() == attemptY.PaymentCode);
        Assert.Equal(MerchantY, confirmY.Body.GetProperty("MerchantID").GetString());

        // A tenant without its own SizPay row: no Confirm is sent at all (not with the platform terminal, not with
        // another tenant's), and the attempt is not settled.
        var attemptNone = await NewSizPayAttemptAsync(none, 40_000);
        lock (_factory.Handler.Issued) _factory.Handler.Issued[attemptNone.PaymentCode!] = (40_000, attemptNone.Id.ToString());
        var page = await (await CallbackAsync(attemptNone)).Content.ReadAsStringAsync();
        Assert.DoesNotContain("پرداخت تأیید شد", page);
        Assert.DoesNotContain(_factory.Handler.Requests, r => r.Path.EndsWith("/Confirm") && r.Body.GetProperty("Token").GetString() == attemptNone.PaymentCode);
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var stored = await db.PaymentTransactions.IgnoreQueryFilters().SingleAsync(t => t.Id == attemptNone.Id);
        Assert.NotEqual(PaymentStatus.Verified, stored.Status);
    }

    [Fact]
    public void Resolver_ServerCredentials_OnlyForDemoTenantInLocalEnvironment_AndOnlyMatchingRows()
    {
        using var scope = _factory.Services.CreateScope();
        var registry = scope.ServiceProvider.GetRequiredService<PaymentGatewayRegistry>();
        var protector = scope.ServiceProvider.GetRequiredService<IPaymentCredentialProtector>();
        var (a, b) = (Guid.NewGuid(), Guid.NewGuid());
        var configA = TenantPaymentConfig.CreateSizPay(a, MerchantX, TerminalX, "k", "v", null, null, "A", false, protector).Value;
        var payPingA = TenantPaymentConfig.CreatePayPing(a, "pp-key-a", "A", false, protector).Value;

        Assert.Equal(MerchantX, registry.SizPayCredentialsFor(configA, a, localEnvironment: false)!.MerchantId);
        Assert.Null(registry.SizPayCredentialsFor(configA, b, localEnvironment: true));      // A's row is never B's credentials
        Assert.Null(registry.SizPayCredentialsFor(payPingA, a, localEnvironment: true));     // another provider's row is not SizPay's
        Assert.Null(registry.SizPayCredentialsFor(null, a, localEnvironment: true));         // no row → no platform fallback
        Assert.Null(registry.SizPayCredentialsFor(null, DbSeeder.DemoTenantId, localEnvironment: false)); // production: never
        Assert.Equal(FakeSizPayCredentials.Merchant, registry.SizPayCredentialsFor(null, DbSeeder.DemoTenantId, localEnvironment: true)!.MerchantId);

        Assert.Equal("pp-key-a", registry.PayPingApiKeyFor(payPingA, a, localEnvironment: false));
        Assert.Null(registry.PayPingApiKeyFor(payPingA, b, localEnvironment: true));
        Assert.Null(registry.PayPingApiKeyFor(configA, a, localEnvironment: true));
        Assert.False(PaymentGatewayRegistry.AllowsServerCredentials(DbSeeder.DemoTenantId, localEnvironment: false));
    }
}
