using Acadora.Infrastructure.BackgroundJobs;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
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

        var tenantContext = new TenantContext();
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

        var processedCount = await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db);

        Assert.Equal(2, processedCount);

        var refreshedMsg1 = await db.OutboxMessages.FindAsync(msg1.Id);
        var refreshedMsg2 = await db.OutboxMessages.FindAsync(msg2.Id);

        Assert.NotNull(refreshedMsg1?.ProcessedAtUtc);
        Assert.Null(refreshedMsg1?.ErrorMessage);
        Assert.NotNull(refreshedMsg2?.ProcessedAtUtc);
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

        var count = await OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(db);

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
}
