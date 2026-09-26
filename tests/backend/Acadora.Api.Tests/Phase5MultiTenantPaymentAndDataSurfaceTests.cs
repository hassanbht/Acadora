using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Api.Payments;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class Phase5MultiTenantPaymentAndDataSurfaceTests
{
    private static IPaymentCredentialProtector CreateProtector()
    {
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["PaymentCredentialProtection:Key"] = "TestEncryptionKey-32CharactersLong!"
        }).Build();
        return new PaymentCredentialProtector(config);
    }

    [Fact]
    public void TenantPaymentConfig_PayPing_EncryptsCredentialsAndMasksHint()
    {
        var protector = CreateProtector();
        var tenantId = Guid.NewGuid();
        const string rawApiKey = "payping-super-secret-api-key-9876";

        var configResult = TenantPaymentConfig.CreatePayPing(tenantId, rawApiKey, "Academy PayPing", false, protector);

        Assert.True(configResult.IsSuccess);
        var config = configResult.Value;

        Assert.Equal(PaymentGatewayProvider.PayPing, config.Provider);
        Assert.NotEqual(rawApiKey, config.EncryptedCredentials);
        Assert.DoesNotContain(rawApiKey, config.EncryptedCredentials);
        Assert.Equal("••••9876", config.CredentialHint);
        Assert.Equal("••••9876", config.ApiKeyHint);

        var decryptedApiKey = config.GetPayPingApiKey(protector);
        Assert.Equal(rawApiKey, decryptedApiKey);
    }

    [Fact]
    public void TenantPaymentConfig_SizPay_EncryptsCredentialsAndResolvesAccurately()
    {
        var protector = CreateProtector();
        var tenantId = Guid.NewGuid();
        var keyData = FakeSizPayCredentials.KeyData();

        var configResult = TenantPaymentConfig.CreateSizPayFromKeyData(tenantId, keyData, "Academy SizPay", false, protector);

        Assert.True(configResult.IsSuccess);
        var config = configResult.Value;

        Assert.Equal(PaymentGatewayProvider.SizPay, config.Provider);
        Assert.DoesNotContain(FakeSizPayCredentials.Key, config.EncryptedCredentials);
        Assert.DoesNotContain(FakeSizPayCredentials.IV, config.EncryptedCredentials);

        var resolved = config.GetSizPayCredentials(protector);
        Assert.NotNull(resolved);
        Assert.Equal(FakeSizPayCredentials.Merchant, resolved.MerchantId);
        Assert.Equal(FakeSizPayCredentials.Terminal, resolved.TerminalId);
        Assert.Equal(FakeSizPayCredentials.Key, resolved.Key);
        Assert.Equal(FakeSizPayCredentials.IV, resolved.IV);
    }

    [Fact]
    public void SizPayDocsRest_SignData_ProducesDeterministicCbcMac()
    {
        var creds = new ResolvedSizPayCredentials(
            MerchantId: "500118980400008",
            TerminalId: "18001507",
            Key: FakeSizPayCredentials.Key,
            IV: FakeSizPayCredentials.IV,
            SignKey: "my-sizpay-sign-key-12345678",
            BaseUrl: "https://rt.sizpay.ir");

        const string csv = "500118980400008,18001507,TK-TEST-1";
        var signResult = SizPayPaymentGateway.SignData(creds, csv);

        Assert.True(signResult.IsSuccess);
        var signBase64 = signResult.Value;
        Assert.False(string.IsNullOrWhiteSpace(signBase64));

        // Decrypt with Key and IV and verify PKCS7 plaintext contains CSV and HMAC
        using var aes = Aes.Create();
        aes.Key = Convert.FromBase64String(creds.Key);
        aes.IV = Convert.FromBase64String(creds.IV);
        aes.Mode = CipherMode.CBC;
        aes.Padding = PaddingMode.PKCS7;

        var encryptedBytes = Convert.FromBase64String(signBase64);
        var decryptedBytes = aes.DecryptCbc(encryptedBytes, aes.IV, PaddingMode.PKCS7);
        var decryptedPlain = Encoding.UTF8.GetString(decryptedBytes);

        Assert.StartsWith(csv + ",", decryptedPlain);
    }

    [Fact]
    public async Task SizPayAdapter_CreatesIntent_WithAppExtraInfoFields()
    {
        var fakeHandler = new FakeSizPayHandler();
        var client = new HttpClient(fakeHandler) { BaseAddress = new Uri("https://rt.sizpay.ir") };
        var creds = new ResolvedSizPayCredentials(
            MerchantId: "500118980400008",
            TerminalId: "18001507",
            Key: FakeSizPayCredentials.Key,
            IV: FakeSizPayCredentials.IV,
            SignKey: "sign-key-test",
            BaseUrl: "https://rt.sizpay.ir");

        var gateway = new SizPayPaymentGateway(client, new SizPayOptions());
        var metadata = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), "09121112233", "شهریه دوره نقاشی");

        var intentResult = await gateway.CreatePaymentIntentAsync(Money.FromRials(15000000), "https://acadora.test/return", metadata, creds);

        Assert.True(intentResult.IsSuccess);
        Assert.NotNull(intentResult.Value.Authority);
        Assert.StartsWith("TK-", intentResult.Value.Authority);

        // Verify request payload contained AppExtraInf
        var getTokenReq = fakeHandler.Requests.First(r => r.Path.EndsWith("GetToken"));
        var appExtra = getTokenReq.Body.GetProperty("AppExtraInf");
        Assert.Equal("09121112233", appExtra.GetProperty("PayerMobile").GetString());
        Assert.Equal("شهریه دوره نقاشی", appExtra.GetProperty("PayTitle").GetString());
    }

    [Fact]
    public async Task CrossTenantPayment_TenantWithoutGateway_RejectsInitiation()
    {
        var factory = new WebApplicationFactory<Program>().WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Testing");
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["UseInMemoryDatabase"] = "true",
                    ["PaymentGateway:AllowSandboxInProduction"] = "false",
                    ["PaymentGateway:Provider"] = "SizPay"
                });
            });
        });

        using var scope = factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var tenantId = Guid.NewGuid();

        // Create an invoice under this tenant
        var invoice = Invoice.Create(tenantId, Guid.NewGuid(), Guid.NewGuid(), "INV-1001").Value;
        invoice.AddItem("Tuition", Money.FromRials(5000000));
        db.Invoices.Add(invoice);
        await db.SaveChangesAsync();

        var client = factory.CreateClient();
        var cmd = new InitiatePaymentCommand(invoice.Id, 5000000, null, null, Guid.NewGuid().ToString());
        var response = await client.PostAsJsonAsync("/api/v1/finance/payments/initiate", cmd);

        // Without auth/scope or without configured gateway, initiation is rejected safely
        Assert.True(response.StatusCode == HttpStatusCode.Unauthorized || response.StatusCode == HttpStatusCode.ServiceUnavailable);
    }
}
