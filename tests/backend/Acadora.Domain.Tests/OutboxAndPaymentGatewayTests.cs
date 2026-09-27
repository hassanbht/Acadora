using Acadora.Infrastructure.BackgroundJobs;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Acadora.Domain.Tests;

public class OutboxAndPaymentGatewayTests
{
    private AppDbContext CreateInMemoryDbContext()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;

        var tenantContext = new TenantContext { IsSystemContext = true }; // Phase 1: bypass صریح (TenantId خالی دیگر fail-open نیست)
        var clock = new SystemClock();
        return new AppDbContext(options, tenantContext, clock);
    }

    [Fact]
    public async Task OutboxProcessor_ProcessesPendingMessagesAndSetsProcessedAtUtc()
    {
        using var db = CreateInMemoryDbContext();
        var tenantId = Guid.NewGuid();

        var msg1 = new OutboxMessage
        {
            TenantId = tenantId,
            EventType = "AttendanceFinalizedDomainEvent",
            Payload = "{\"sessionId\":\"123\"}",
            OccurredAtUtc = DateTime.UtcNow.AddMinutes(-5)
        };

        var msg2 = new OutboxMessage
        {
            TenantId = tenantId,
            EventType = "PaymentSettledDomainEvent",
            Payload = "{\"invoiceId\":\"456\"}",
            OccurredAtUtc = DateTime.UtcNow.AddMinutes(-2)
        };

        db.OutboxMessages.AddRange(msg1, msg2);
        await db.SaveChangesAsync();

        var processedCount = await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, new WebhookDispatcherEngine());

        Assert.Equal(2, processedCount);

        var refreshedMsg1 = await db.OutboxMessages.FindAsync(msg1.Id);
        var refreshedMsg2 = await db.OutboxMessages.FindAsync(msg2.Id);

        Assert.NotNull(refreshedMsg1?.ProcessedAtUtc);
        Assert.Null(refreshedMsg1?.ErrorMessage);
        Assert.NotNull(refreshedMsg2?.ProcessedAtUtc);
    }

    [Fact]
    public async Task OutboxProcessor_DeliversMessageToSubscribedWebhook_NotJustMarksProcessed()
    {
        using var db = CreateInMemoryDbContext();
        var tenantId = Guid.NewGuid();

        db.WebhookSubscriptions.Add(WebhookSubscription.Create(tenantId, "https://partner.example.test/outbox-hook", "SessionFinalizedDomainEvent", "outbox-secret"));

        var message = new OutboxMessage
        {
            TenantId = tenantId,
            EventType = "SessionFinalizedDomainEvent",
            Payload = "{\"sessionId\":\"abc-123\"}",
            OccurredAtUtc = DateTime.UtcNow.AddMinutes(-1)
        };
        db.OutboxMessages.Add(message);
        await db.SaveChangesAsync();

        HttpRequestMessage? capturedRequest = null;
        string? capturedBody = null;
        var handler = new MockHttpMessageHandler(req =>
        {
            capturedRequest = req;
            capturedBody = req.Content?.ReadAsStringAsync().GetAwaiter().GetResult();
            return new HttpResponseMessage(System.Net.HttpStatusCode.OK) { Content = new StringContent("{}") };
        });
        var webhooks = new WebhookDispatcherEngine(new HttpClient(handler));

        var processedCount = await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, webhooks);

        Assert.Equal(1, processedCount);
        Assert.NotNull(capturedRequest);
        Assert.Equal("https://partner.example.test/outbox-hook", capturedRequest!.RequestUri!.ToString());
        Assert.Equal("SessionFinalizedDomainEvent", capturedRequest.Headers.GetValues("X-Acadora-Event").Single());
        Assert.True(WebhookDispatcherEngine.VerifyHmacSignature(capturedBody!, capturedRequest.Headers.GetValues("X-Acadora-Signature").Single(), "outbox-secret"));
        Assert.Contains("abc-123", capturedBody);

        var refreshed = await db.OutboxMessages.FindAsync(message.Id);
        Assert.NotNull(refreshed?.ProcessedAtUtc);
    }

    [Fact]
    public async Task OutboxProcessor_FailedWebhookDelivery_IsRetriedThenDeadLettered_NeverMarkedProcessed()
    {
        // Phase 7 (§32): a 500 / unreachable receiver used to be marked "processed" (DispatchAsync reports failure in
        // its result and the result was ignored), so failed webhooks disappeared silently.
        using var db = CreateInMemoryDbContext();
        var tenantId = Guid.NewGuid();
        var subscription = WebhookSubscription.Create(tenantId, "https://partner.example.test/down", "SessionFinalizedDomainEvent", "s3cret");
        db.WebhookSubscriptions.Add(subscription);
        var message = new OutboxMessage { TenantId = tenantId, EventType = "SessionFinalizedDomainEvent", Payload = "{}", OccurredAtUtc = DateTime.UtcNow.AddMinutes(-1) };
        db.OutboxMessages.Add(message);
        await db.SaveChangesAsync();

        var deliveryIds = new List<string>();
        var status = System.Net.HttpStatusCode.InternalServerError;
        var webhooks = new WebhookDispatcherEngine(new HttpClient(new MockHttpMessageHandler(req =>
        {
            deliveryIds.Add(req.Headers.GetValues("X-Acadora-Delivery-Id").Single());
            return new HttpResponseMessage(status);
        })));

        for (var attempt = 1; attempt <= OutboxProcessorBackgroundService.MaxRetryLimit; attempt++)
        {
            Assert.Equal(0, await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, webhooks));
            var current = await db.OutboxMessages.FindAsync(message.Id);
            Assert.Null(current!.ProcessedAtUtc);
            Assert.Equal(attempt, current.RetryCount);
            Assert.Contains("HTTP 500", current.ErrorMessage);
            Assert.DoesNotContain("partner.example.test", current.ErrorMessage); // no target URL in stored errors
        }

        // Dead-lettered: retries exhausted, not picked up again even if the receiver recovers.
        status = System.Net.HttpStatusCode.OK;
        Assert.Equal(0, await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, webhooks));
        Assert.Equal(OutboxProcessorBackgroundService.MaxRetryLimit, deliveryIds.Count);
        // Same delivery id on every retry, so a receiver can de-duplicate.
        Assert.Single(deliveryIds.Distinct());
        Assert.Equal($"{message.Id:N}-{subscription.Id:N}", deliveryIds[0]);
    }

    [Fact]
    public async Task OutboxProcessor_TransientWebhookFailure_SucceedsOnRetry()
    {
        using var db = CreateInMemoryDbContext();
        var tenantId = Guid.NewGuid();
        db.WebhookSubscriptions.Add(WebhookSubscription.Create(tenantId, "https://partner.example.test/flaky", "StudentEnrolledDomainEvent", "s3cret"));
        var message = new OutboxMessage { TenantId = tenantId, EventType = "StudentEnrolledDomainEvent", Payload = "{}", OccurredAtUtc = DateTime.UtcNow };
        db.OutboxMessages.Add(message);
        await db.SaveChangesAsync();

        var calls = 0;
        var webhooks = new WebhookDispatcherEngine(new HttpClient(new MockHttpMessageHandler(_ =>
            ++calls == 1 ? throw new HttpRequestException("connection reset") : new HttpResponseMessage(System.Net.HttpStatusCode.OK))));

        Assert.Equal(0, await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, webhooks));
        Assert.Contains("unreachable", (await db.OutboxMessages.FindAsync(message.Id))!.ErrorMessage);
        Assert.Equal(1, await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, webhooks));
        var done = await db.OutboxMessages.FindAsync(message.Id);
        Assert.NotNull(done!.ProcessedAtUtc);
        Assert.Null(done.ErrorMessage);
    }

    [Fact]
    public async Task OutboxProcessor_IgnoresExceededRetries()
    {
        using var db = CreateInMemoryDbContext();

        var exceededMsg = new OutboxMessage
        {
            TenantId = Guid.NewGuid(),
            EventType = "StudentEnrolledDomainEvent",
            Payload = "{}",
            OccurredAtUtc = DateTime.UtcNow.AddDays(-1),
            RetryCount = OutboxProcessorBackgroundService.MaxRetryLimit
        };

        db.OutboxMessages.Add(exceededMsg);
        await db.SaveChangesAsync();

        var count = await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db, new WebhookDispatcherEngine());

        Assert.Equal(0, count);
        var item = await db.OutboxMessages.FindAsync(exceededMsg.Id);
        Assert.Null(item?.ProcessedAtUtc);
    }

    [Fact]
    public async Task ZarinPalGateway_ValidatesZeroAmountAndMissingApiKey()
    {
        var gateway = new ZarinPalPaymentGateway();
        var metadata = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), "09123456789", "پرداخت تستی");

        var zeroResult = await gateway.CreatePaymentIntentAsync(Money.Zero, "https://callback.com", metadata, "merchant-123");
        Assert.True(zeroResult.IsFailure);
        Assert.Equal("zarinpal.invalid_amount", zeroResult.Error.Code);

        var missingKeyResult = await gateway.CreatePaymentIntentAsync(Money.FromTomans(10000), "https://callback.com", metadata, "");
        Assert.True(missingKeyResult.IsFailure);
        Assert.Equal("zarinpal.missing_merchant_id", missingKeyResult.Error.Code);
    }

    [Fact]
    public async Task PayPingGateway_ValidatesZeroAmountAndMissingToken()
    {
        var gateway = new PayPingPaymentGateway();
        var metadata = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), "09123456789", "پرداخت تستی پی‌پینگ");

        var zeroResult = await gateway.CreatePaymentIntentAsync(Money.Zero, "https://callback.com", metadata, "token-123");
        Assert.True(zeroResult.IsFailure);
        Assert.Equal("payping.invalid_amount", zeroResult.Error.Code);

        var missingKeyResult = await gateway.CreatePaymentIntentAsync(Money.FromTomans(25000), "https://callback.com", metadata, "   ");
        Assert.True(missingKeyResult.IsFailure);
        Assert.Equal("payping.missing_token", missingKeyResult.Error.Code);
    }

    private sealed class MockHttpMessageHandler : HttpMessageHandler
    {
        private readonly Func<HttpRequestMessage, HttpResponseMessage> _handler;

        public MockHttpMessageHandler(Func<HttpRequestMessage, HttpResponseMessage> handler)
        {
            _handler = handler;
        }

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            return Task.FromResult(_handler(request));
        }
    }

    [Fact]
    public async Task PayPingGateway_V3_CreatePaymentIntent_BuildsCorrectPayloadAndParsesResponse()
    {
        HttpRequestMessage? capturedRequest = null;
        string? capturedBody = null;

        var handler = new MockHttpMessageHandler(req =>
        {
            capturedRequest = req;
            capturedBody = req.Content?.ReadAsStringAsync().GetAwaiter().GetResult();

            var responseJson = "{\"paymentCode\":\"PAYPING-V3-CODE-001\",\"url\":\"https://api.payping.ir/v3/pay/start/PAYPING-V3-CODE-001\",\"amount\":15000}";
            return new HttpResponseMessage(System.Net.HttpStatusCode.OK)
            {
                Content = new StringContent(responseJson, System.Text.Encoding.UTF8, "application/json")
            };
        });

        var httpClient = new HttpClient(handler);
        var gateway = new PayPingPaymentGateway(httpClient);

        var amountRials = Money.FromTomans(15000); // 15,000 Tomans
        var meta = new PaymentMetadata(Guid.NewGuid(), Guid.NewGuid(), "09121112233", "پرداخت کارگاه انیمیشن", "CLIENT-REF-99");

        var result = await gateway.CreatePaymentIntentAsync(amountRials, "https://acadora.ir/cb", meta, "TEST-TOKEN-V3");

        Assert.True(result.IsSuccess);
        Assert.Equal("PAYPING-V3-CODE-001", result.Value.Authority);
        Assert.Equal("https://api.payping.ir/v3/pay/start/PAYPING-V3-CODE-001", result.Value.RedirectUrl);
        Assert.Equal("PayPing", result.Value.GatewayProvider);

        Assert.NotNull(capturedRequest);
        Assert.Equal("https://api.payping.ir/v3/pay", capturedRequest!.RequestUri!.ToString());
        Assert.Equal("Bearer", capturedRequest.Headers.Authorization!.Scheme);
        Assert.Equal("TEST-TOKEN-V3", capturedRequest.Headers.Authorization!.Parameter);

        Assert.NotNull(capturedBody);
        Assert.Contains("\"amount\":15000", capturedBody);
        Assert.Contains("09121112233", capturedBody);
        Assert.Contains("CLIENT-REF-99", capturedBody);
    }

    [Fact]
    public async Task PayPingGateway_V3_VerifyPayment_BuildsCorrectPayloadAndExtractsCard()
    {
        HttpRequestMessage? capturedRequest = null;
        string? capturedBody = null;

        var handler = new MockHttpMessageHandler(req =>
        {
            capturedRequest = req;
            capturedBody = req.Content?.ReadAsStringAsync().GetAwaiter().GetResult();

            var responseJson = "{\"amount\":15000,\"cardNumber\":\"603799******1234\",\"cardHashPan\":\"abcdef123\",\"payedDate\":\"2026-08-30T10:00:00Z\"}";
            return new HttpResponseMessage(System.Net.HttpStatusCode.OK)
            {
                Content = new StringContent(responseJson, System.Text.Encoding.UTF8, "application/json")
            };
        });

        var httpClient = new HttpClient(handler);
        var gateway = new PayPingPaymentGateway(httpClient);

        var amountRials = Money.FromTomans(15000);
        var result = await gateway.VerifyPaymentAsync("PAYPING-V3-CODE-001", amountRials, "TEST-TOKEN-V3", refId: "TRK-100200");

        Assert.True(result.IsSuccess);
        Assert.True(result.Value.IsSuccess);
        Assert.Equal("TRK-100200", result.Value.TrackingCode);
        Assert.Equal("603799******1234", result.Value.CardNumberMasked);
        Assert.Equal(15000, result.Value.PaidAmount.ToTomans());

        Assert.NotNull(capturedRequest);
        Assert.Equal("https://api.payping.ir/v3/pay/verify", capturedRequest!.RequestUri!.ToString());
        Assert.NotNull(capturedBody);
        Assert.Contains("\"paymentCode\":\"PAYPING-V3-CODE-001\"", capturedBody);
        Assert.Contains("\"refId\":\"TRK-100200\"", capturedBody);
        Assert.Contains("\"amount\":15000", capturedBody);
    }

    [Fact]
    public async Task PayPingGateway_V3_VerifyPayment_Handles409Code110AlreadyVerified()
    {
        var handler = new MockHttpMessageHandler(req =>
        {
            var conflictJson = "{\"status\":409,\"metaData\":{\"code\":110,\"message\":{\"Amount\":15000,\"CardNumber\":\"502229******4321\",\"PaymentRefId\":998877}}}";
            return new HttpResponseMessage(System.Net.HttpStatusCode.Conflict)
            {
                Content = new StringContent(conflictJson, System.Text.Encoding.UTF8, "application/json")
            };
        });

        var httpClient = new HttpClient(handler);
        var gateway = new PayPingPaymentGateway(httpClient);

        var amountRials = Money.FromTomans(15000);
        var result = await gateway.VerifyPaymentAsync("PAYPING-V3-CODE-001", amountRials, "TEST-TOKEN-V3", refId: "998877");

        Assert.True(result.IsSuccess);
        Assert.True(result.Value.IsSuccess);
        Assert.Equal("502229******4321", result.Value.CardNumberMasked);
        Assert.Equal("998877", result.Value.TrackingCode);
    }
}
