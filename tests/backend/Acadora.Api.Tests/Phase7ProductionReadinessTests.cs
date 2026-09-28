using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Api.Operations;
using Acadora.Api.Payments;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.FileProviders;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;
using Testcontainers.PostgreSql;

namespace Acadora.Api.Tests;

/// <summary>Phase 7 — production configuration, payment-environment separation, secrets, SMS, probes, correlation.</summary>
public class Phase7ProductionReadinessTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;

    public Phase7ProductionReadinessTests(AcadoraApiTestFactory factory) => _factory = factory;

    private sealed class Env(string name) : IHostEnvironment
    {
        public string EnvironmentName { get; set; } = name;
        public string ApplicationName { get; set; } = "Acadora.Api";
        public string ContentRootPath { get; set; } = AppContext.BaseDirectory;
        public IFileProvider ContentRootFileProvider { get; set; } = new NullFileProvider();
    }

    private static IConfiguration Config(Dictionary<string, string?> values) =>
        new ConfigurationBuilder().AddInMemoryCollection(values).Build();

    private static Dictionary<string, string?> ValidProductionSettings() => new()
    {
        ["Sms:Provider"] = "Kavenegar",
        ["Sms:Kavenegar:ApiKey"] = "test-key",
        ["Storage:RootDirectory"] = Path.Combine(Path.GetTempPath(), "acadora-storage"),
        ["PaymentGateway:PublicBaseUrl"] = "https://api.example.test",
        ["Database:RequireRlsEnforcedRole"] = "true"
    };

    // ---------------- §15 Production configuration fails fast ----------------

    [Fact]
    public void ProductionConfiguration_ValidSettings_HasNoErrors()
    {
        Assert.Empty(ProductionConfiguration.Validate(Config(ValidProductionSettings()), new Env("Production")));
    }

    [Theory]
    [InlineData("Sms:Provider", null, "Sms:Provider")]
    [InlineData("Sms:Provider", "Mock", "Mock")]
    [InlineData("Sms:Kavenegar:ApiKey", null, "Sms:Kavenegar:ApiKey")]
    [InlineData("Storage:RootDirectory", null, "Storage:RootDirectory")]
    [InlineData("Storage:RootDirectory", "relative/dir", "absolute")]
    [InlineData("PaymentGateway:PublicBaseUrl", "http://api.example.test", "https")]
    [InlineData("Database:RequireRlsEnforcedRole", "false", "RequireRlsEnforcedRole")]
    [InlineData("Swagger:Enabled", "true", "Swagger")]
    [InlineData("Firebase:CredentialsPath", "/nonexistent/firebase.json", "Firebase")]
    public void ProductionConfiguration_MissingOrUnsafeSetting_RefusesToStart(string key, string? value, string expectedFragment)
    {
        var settings = ValidProductionSettings();
        settings[key] = value;
        var errors = ProductionConfiguration.Validate(Config(settings), new Env("Production"));
        Assert.Contains(errors, e => e.Contains(expectedFragment));
        var ex = Assert.Throws<InvalidOperationException>(() => ProductionConfiguration.EnsureValid(Config(settings), new Env("Production")));
        Assert.DoesNotContain("test-key", ex.Message);
    }

    [Fact]
    public void ProductionConfiguration_StagingMayUseMockSms_ProductionMayNot()
    {
        var settings = ValidProductionSettings();
        settings["Sms:Provider"] = "Mock";
        Assert.Empty(ProductionConfiguration.Validate(Config(settings), new Env("Staging")));
        Assert.NotEmpty(ProductionConfiguration.Validate(Config(settings), new Env("Production")));
    }

    [Theory]
    [InlineData("Development")]
    [InlineData("Testing")]
    public void ProductionConfiguration_LocalEnvironments_AreNotRestricted(string env)
    {
        Assert.Empty(ProductionConfiguration.Validate(Config(new()), new Env(env)));
    }

    // ---------------- §16 Payment environment separation ----------------

    [Theory]
    [InlineData("Production", true, false, "payment.sandbox_config_in_production")]
    [InlineData("Production", false, false, null)]
    [InlineData("Staging", false, false, "payment.live_config_outside_production")]
    [InlineData("Staging", false, true, null)]
    [InlineData("Staging", true, false, null)]
    [InlineData("Development", false, false, null)]
    [InlineData("Development", true, false, null)]
    public void PaymentEnvironmentPolicy_NeverCrossesEnvironments(string env, bool sandboxConfig, bool allowLive, string? expectedError)
    {
        var config = Config(new() { [PaymentEnvironmentPolicy.AllowLiveSetting] = allowLive.ToString() });
        var error = PaymentEnvironmentPolicy.Check(new Env(env), config, sandboxConfig);
        Assert.Equal(expectedError, error?.Code);
    }

    // ---------------- Gateway credential master key ----------------

    [Fact]
    public void PaymentCredentialProtector_WithoutKey_Throws_NoBuiltInDefault()
    {
        Assert.Throws<InvalidOperationException>(() => new PaymentCredentialProtector(Config(new())));
    }

    [Fact]
    public void PaymentCredentialProtector_Rotation_OldCiphertextReadableWithPreviousKey_NewKeyOnlyOtherwise()
    {
        var oldProtector = new PaymentCredentialProtector("old-master-key-0123456789-abcdefghij");
        var cipher = oldProtector.Protect("terminal-secret");

        var rotated = new PaymentCredentialProtector("new-master-key-0123456789-abcdefghij", "old-master-key-0123456789-abcdefghij");
        Assert.Equal("terminal-secret", rotated.Unprotect(cipher));

        var reEncrypted = rotated.Protect("terminal-secret");
        var newOnly = new PaymentCredentialProtector("new-master-key-0123456789-abcdefghij");
        Assert.Equal("terminal-secret", newOnly.Unprotect(reEncrypted));
        Assert.Null(newOnly.Unprotect(cipher));
    }

    // ---------------- SMS (Kavenegar) ----------------

    private sealed class StubHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public HttpRequestMessage? LastRequest { get; private set; }
        public string? LastBody { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            LastRequest = request;
            LastBody = request.Content == null ? null : await request.Content.ReadAsStringAsync(cancellationToken);
            return respond(request);
        }
    }

    private sealed class CapturingLogger<T> : ILogger<T>
    {
        public List<string> Lines { get; } = new();
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel logLevel) => true;
        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter) =>
            Lines.Add(formatter(state, exception));
    }

    private const string KavenegarKey = "SECRET-KAVENEGAR-KEY-123";

    [Fact]
    public async Task Kavenegar_Success_PostsPatternAndParsesMessageId_WithoutLoggingKeyOrCode()
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent("{\"return\":{\"status\":200,\"message\":\"ok\"},\"entries\":[{\"messageid\":8792343,\"cost\":1200}]}")
        });
        var logger = new CapturingLogger<KavenegarSmsGateway>();
        var gateway = new KavenegarSmsGateway(new HttpClient(handler), new KavenegarOptions { ApiKey = KavenegarKey }, logger);

        var result = await gateway.SendPatternSmsAsync("۰۹۱۲۱۱۱۲۲۳۳", "otp-login", new() { ["code"] = "48213" });

        Assert.True(result.IsSuccess);
        Assert.Equal("8792343", result.MessageId);
        Assert.Equal(1200, result.CostRials);
        Assert.EndsWith("/verify/lookup.json", handler.LastRequest!.RequestUri!.AbsolutePath);
        Assert.Contains("receptor=09121112233", handler.LastBody);
        Assert.Contains("template=otp-login", handler.LastBody);
        Assert.Contains("token=48213", handler.LastBody);
        Assert.All(logger.Lines, l => { Assert.DoesNotContain(KavenegarKey, l); Assert.DoesNotContain("48213", l); Assert.DoesNotContain("09121112233", l); });
    }

    [Fact]
    public async Task Kavenegar_ProviderRejection_IsFailure_NotFakeSuccess()
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.BadRequest)
        {
            Content = new StringContent("{\"return\":{\"status\":424,\"message\":\"template not found\"},\"entries\":null}")
        });
        var gateway = new KavenegarSmsGateway(new HttpClient(handler), new KavenegarOptions { ApiKey = KavenegarKey }, NullLogger<KavenegarSmsGateway>.Instance);

        var result = await gateway.SendPatternSmsAsync("09121112233", "missing", new() { ["token"] = "x" });

        Assert.False(result.IsSuccess);
        Assert.Equal("sms.provider_rejected:424", result.ErrorMessage);
    }

    [Fact]
    public async Task Kavenegar_NetworkFailure_IsReportedAsUnavailable_WithoutKeyInLogs()
    {
        var handler = new StubHandler(_ => throw new HttpRequestException("connection refused"));
        var logger = new CapturingLogger<KavenegarSmsGateway>();
        var gateway = new KavenegarSmsGateway(new HttpClient(handler), new KavenegarOptions { ApiKey = KavenegarKey }, logger);

        var result = await gateway.SendPatternSmsAsync("09121112233", "otp-login", new() { ["code"] = "11111" });

        Assert.False(result.IsSuccess);
        Assert.Equal("sms.provider_unavailable", result.ErrorMessage);
        Assert.All(logger.Lines, l => Assert.DoesNotContain(KavenegarKey, l));
    }

    [Fact]
    public void Kavenegar_TokenMapping_KeepsNamedSlots_FillsOthersInOrder()
    {
        var mapped = KavenegarSmsGateway.MapTokens(new Dictionary<string, string> { ["token2"] = "b", ["code"] = "a", ["name"] = "c" }).ToList();
        Assert.Contains(("token2", "b"), mapped);
        Assert.Contains(("token", "a"), mapped);
        Assert.Contains(("token3", "c"), mapped);
    }

    // ---------------- SMS (Medianasms) ----------------

    private const string MedianaKey = "SECRET-MEDIANA-KEY-456";

    private static MedianasmsOptions MedianaOptions() => new()
    {
        ApiKey = MedianaKey,
        Originator = "+983000505",
        BaseUrl = "https://rest.medianasms.test/v1",
        Patterns = new(StringComparer.OrdinalIgnoreCase) { ["otp-login"] = "p4tt3rnC0de" }
    };

    [Fact]
    public async Task Medianasms_Success_SendsPatternWithAccessKeyHeader_MapsPatternCode_WithoutLoggingSecrets()
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent("{\"status\":\"OK\",\"code\":\"200\",\"data\":{\"bulk_id\":77123}}")
        });
        var logger = new CapturingLogger<MedianasmsSmsGateway>();
        var gateway = new MedianasmsSmsGateway(new HttpClient(handler), MedianaOptions(), logger);

        var result = await gateway.SendPatternSmsAsync("۰۹۱۲۱۱۱۲۲۳۳", "otp-login", new() { ["code"] = "48213" });

        Assert.True(result.IsSuccess);
        Assert.Equal("77123", result.MessageId);
        Assert.Equal("https://rest.medianasms.test/v1/messages/patterns/send", handler.LastRequest!.RequestUri!.ToString());
        Assert.Equal(HttpMethod.Post, handler.LastRequest.Method);
        Assert.Equal("AccessKey " + MedianaKey, handler.LastRequest.Headers.GetValues("Authorization").Single());
        Assert.DoesNotContain(MedianaKey, handler.LastRequest.RequestUri.ToString());
        using var body = JsonDocument.Parse(handler.LastBody!);
        Assert.Equal("p4tt3rnC0de", body.RootElement.GetProperty("pattern_code").GetString());
        Assert.Equal("+983000505", body.RootElement.GetProperty("originator").GetString());
        Assert.Equal("989121112233", body.RootElement.GetProperty("recipient").GetString());
        Assert.Equal("48213", body.RootElement.GetProperty("values").GetProperty("code").GetString());
        Assert.All(logger.Lines, l => { Assert.DoesNotContain(MedianaKey, l); Assert.DoesNotContain("48213", l); Assert.DoesNotContain("09121112233", l); });
    }

    [Theory]
    [InlineData(HttpStatusCode.BadRequest, "{\"status\":\"ERROR\",\"code\":\"10016\",\"data\":{\"error\":\"pattern is inactive\"}}", "sms.provider_rejected:10016")]
    [InlineData(HttpStatusCode.Unauthorized, "{\"status\":\"ERROR\",\"code\":\"1402\",\"data\":{\"error\":\"key not valid\"}}", "sms.provider_rejected:1402")]
    [InlineData(HttpStatusCode.OK, "{\"status\":\"OK\",\"code\":\"200\",\"data\":{}}", "sms.provider_rejected:200")]
    [InlineData(HttpStatusCode.InternalServerError, "not json", "sms.provider_rejected:500")]
    public async Task Medianasms_ProviderRejection_IsFailure_NotFakeSuccess(HttpStatusCode status, string response, string expected)
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(status) { Content = new StringContent(response) });
        var gateway = new MedianasmsSmsGateway(new HttpClient(handler), MedianaOptions(), NullLogger<MedianasmsSmsGateway>.Instance);

        var result = await gateway.SendPatternSmsAsync("09121112233", "otp-login", new() { ["code"] = "1" });

        Assert.False(result.IsSuccess);
        Assert.Equal(expected, result.ErrorMessage);
    }

    [Fact]
    public async Task Medianasms_NetworkFailure_IsUnavailable_AndMissingConfig_IsNotConfigured()
    {
        var handler = new StubHandler(_ => throw new HttpRequestException("connection refused"));
        var logger = new CapturingLogger<MedianasmsSmsGateway>();
        var gateway = new MedianasmsSmsGateway(new HttpClient(handler), MedianaOptions(), logger);
        Assert.Equal("sms.provider_unavailable", (await gateway.SendPatternSmsAsync("09121112233", "otp-login", new() { ["code"] = "1" })).ErrorMessage);
        Assert.All(logger.Lines, l => Assert.DoesNotContain(MedianaKey, l));

        var unconfigured = new MedianasmsSmsGateway(new HttpClient(handler), new MedianasmsOptions { ApiKey = MedianaKey }, NullLogger<MedianasmsSmsGateway>.Instance);
        Assert.Equal("sms.provider_not_configured", (await unconfigured.SendPatternSmsAsync("09121112233", "otp-login", new() { ["code"] = "1" })).ErrorMessage);
    }

    [Theory]
    [InlineData("Sms:Medianasms:ApiKey", null, "Sms:Medianasms:ApiKey")]
    [InlineData("Sms:Medianasms:Originator", null, "Originator")]
    [InlineData("Sms:Medianasms:BaseUrl", "http://rest.medianasms.com/v1", "https")]
    public void ProductionConfiguration_Medianasms_RequiresKeyLineAndHttps(string key, string? value, string expectedFragment)
    {
        var settings = ValidProductionSettings();
        settings["Sms:Provider"] = "Medianasms";
        settings["Sms:Medianasms:ApiKey"] = "test-key";
        settings["Sms:Medianasms:Originator"] = "+983000505";
        Assert.Empty(ProductionConfiguration.Validate(Config(settings), new Env("Production")));

        settings[key] = value;
        Assert.Contains(ProductionConfiguration.Validate(Config(settings), new Env("Production")), e => e.Contains(expectedFragment));
    }

    // ---------------- OTP delivery failure is not reported as success ----------------

    private sealed class FailingSmsGateway : IIranSmsGateway
    {
        public Task<PatternSmsResult> SendPatternSmsAsync(string receptorPhone, string patternCode, Dictionary<string, string> tokens, CancellationToken cancellationToken = default) =>
            Task.FromResult(new PatternSmsResult(false, null, "sms.provider_unavailable"));
    }

    [Fact]
    public async Task SendOtp_WhenSmsDeliveryFails_Returns503_NotSuccess()
    {
        var client = _factory.WithWebHostBuilder(b => b.ConfigureTestServices(s => s.AddSingleton<IIranSmsGateway, FailingSmsGateway>())).CreateClient();

        var response = await client.PostAsJsonAsync("/api/v1/auth/send-otp", new { phoneNumber = "09125550101" });

        Assert.Equal(HttpStatusCode.ServiceUnavailable, response.StatusCode);
        Assert.Contains("otp.delivery_failed", await response.Content.ReadAsStringAsync());
    }

    // ---------------- §24/§25 Probes ----------------

    [Fact]
    public async Task ReadyProbe_ChecksDatabaseMigrationsStorage_AndLeaksNoTenantCountOrErrorText()
    {
        var client = _factory.CreateClient();
        foreach (var path in new[] { "/healthz/ready", "/health/ready" })
        {
            var response = await client.GetAsync(path);
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            var body = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.Equal("Ready", body.GetProperty("status").GetString());
            Assert.Equal("Connected", body.GetProperty("database").GetString());
            Assert.Equal("UpToDate", body.GetProperty("migrations").GetString());
            Assert.Equal("Writable", body.GetProperty("storage").GetString());
            Assert.False(body.TryGetProperty("activeTenants", out _));
            Assert.False(body.TryGetProperty("isPaymentGatewayActive", out _));
        }
    }

    [Fact]
    public async Task LiveProbe_ReportsBuildTraceability_WithoutEnvironmentName()
    {
        var body = await _factory.CreateClient().GetFromJsonAsync<JsonElement>("/healthz/live");
        Assert.False(string.IsNullOrWhiteSpace(body.GetProperty("version").GetString()));
        Assert.True(body.TryGetProperty("commit", out _));
        Assert.StartsWith("2026", body.GetProperty("latestMigration").GetString());
        Assert.False(body.TryGetProperty("environment", out _));
    }

    [Fact]
    public async Task OutboxProbe_ReportsDeadLetteredMessages_AsDegraded()
    {
        var factory = new AcadoraApiTestFactory();
        using (var scope = factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.OutboxMessages.Add(new OutboxMessage
            {
                Id = Guid.NewGuid(),
                TenantId = Guid.NewGuid(),
                EventType = "test.event",
                Payload = "{}",
                OccurredAtUtc = DateTime.UtcNow.AddMinutes(-10),
                RetryCount = Acadora.Infrastructure.BackgroundJobs.OutboxProcessorBackgroundService.MaxRetryLimit,
                ErrorMessage = "HttpRequestException"
            });
            await db.SaveChangesAsync();
        }

        var body = await factory.CreateClient().GetFromJsonAsync<JsonElement>("/healthz/outbox");
        Assert.Equal("Degraded", body.GetProperty("status").GetString());
        Assert.Equal(1, body.GetProperty("deadLetteredOutboxMessages").GetInt32());
    }

    // ---------------- §27 Correlation ids ----------------

    [Fact]
    public async Task CorrelationId_IsReusedWhenSafe_AndGeneratedOtherwise()
    {
        var client = _factory.CreateClient();

        var request = new HttpRequestMessage(HttpMethod.Get, "/healthz/live");
        request.Headers.Add("X-Correlation-ID", "support-ticket-42");
        var response = await client.SendAsync(request);
        Assert.Equal("support-ticket-42", response.Headers.GetValues("X-Correlation-ID").Single());

        var unsafeRequest = new HttpRequestMessage(HttpMethod.Get, "/healthz/live");
        unsafeRequest.Headers.TryAddWithoutValidation("X-Correlation-ID", "<script>alert(1)</script>");
        var unsafeResponse = await client.SendAsync(unsafeRequest);
        var generated = unsafeResponse.Headers.GetValues("X-Correlation-ID").Single();
        Assert.NotEqual("<script>alert(1)</script>", generated);
        Assert.True(Acadora.Api.Middleware.CorrelationIdMiddleware.IsSafe(generated));
    }
}

/// <summary>
/// Phase 7 (§19/§20) against a clean PostgreSQL 16: the full migration chain applies, a normal non-local start never
/// changes the schema and refuses to run with pending migrations, and after the explicit migration step it starts.
/// </summary>
public sealed class Phase7MigrationDeploymentTests : IAsyncLifetime
{
    private readonly PostgreSqlContainer _container = new PostgreSqlBuilder("postgres:16-alpine").Build();

    public Task InitializeAsync() => _container.StartAsync();
    public Task DisposeAsync() => _container.DisposeAsync().AsTask();

    private sealed class StagingFactory(string connectionString, bool applyMigrations) : WebApplicationFactory<Program>
    {
        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            builder.UseEnvironment("Staging");
            // UseSetting (not ConfigureAppConfiguration): minimal hosting only sees factory configuration at Build(),
            // but Program.cs reads secrets while registering services — exactly as a real deployment's env vars.
            var settings = new Dictionary<string, string>
            {
                ["ConnectionStrings:DefaultConnection"] = connectionString,
                ["Database:ApplyMigrationsOnStartup"] = applyMigrations.ToString(),
                ["Jwt:Key"] = "staging-test-jwt-key-0123456789-abcdefghijklmnop",
                ["Storage:SigningSecret"] = "staging-test-storage-secret-0123456789-abcdef",
                ["Security:QrSecret"] = "staging-test-qr-secret-0123456789-abcdefghijk",
                ["PaymentGateway:EncryptionKey"] = "staging-test-payment-key-0123456789-abcdefg",
                ["PaymentGateway:PublicBaseUrl"] = "https://staging.example.test",
                ["Sms:Provider"] = "Mock",
                ["Storage:RootDirectory"] = Path.Combine(Path.GetTempPath(), "acadora-phase7-" + Guid.NewGuid().ToString("N"))
            };
            foreach (var (key, value) in settings) builder.UseSetting(key, value);
            builder.ConfigureTestServices(AcadoraApiTestFactory.UseSystemContextOutsideHttpRequests);
        }
    }

    [Fact]
    public async Task CleanDatabase_NormalStartRefuses_ExplicitMigrationApplies_ThenStartsReady()
    {
        // 1. A normal Staging start on an empty database must not migrate it and must not start.
        await using (var noMigrate = new StagingFactory(_container.GetConnectionString(), applyMigrations: false))
        {
            var ex = Assert.ThrowsAny<Exception>(() => noMigrate.CreateClient());
            Assert.Contains("pending database migration", ex.ToString());
        }

        await using (var check = new AppDbContext(new DbContextOptionsBuilder<AppDbContext>().UseNpgsql(_container.GetConnectionString()).Options,
                         new Acadora.SharedKernel.TenantContext { IsSystemContext = true }, new Acadora.SharedKernel.SystemClock()))
        {
            Assert.Empty(await check.Database.GetAppliedMigrationsAsync());
        }

        // 2. The deliberate migration step applies the whole chain to a clean PostgreSQL 16 database.
        await using (var migrate = new StagingFactory(_container.GetConnectionString(), applyMigrations: true))
        {
            var ready = await migrate.CreateClient().GetAsync("/healthz/ready");
            Assert.Equal(HttpStatusCode.OK, ready.StatusCode);
        }

        // 3. The next normal start finds nothing pending, changes nothing, and is ready; no demo data was seeded.
        await using var normal = new StagingFactory(_container.GetConnectionString(), applyMigrations: false);
        var client = normal.CreateClient();
        var body = await client.GetFromJsonAsync<JsonElement>("/healthz/ready");
        Assert.Equal("UpToDate", body.GetProperty("migrations").GetString());

        using var scope = normal.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Empty(await db.Database.GetPendingMigrationsAsync());
        Assert.Equal(0, await db.Tenants.IgnoreQueryFilters().CountAsync());
        Assert.Equal(0, await db.Users.IgnoreQueryFilters().CountAsync());

        // 4. Swagger is not exposed outside Development/Testing by default.
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/swagger/v1/swagger.json")).StatusCode);
    }
}
