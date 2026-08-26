using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase15SecurityAndAuditTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void AuditSanitizer_MasksSensitiveFieldsAccurately()
    {
        // Arrange
        var rawJson = "{\"username\": \"admin\", \"password\": \"SuperSecret123\", \"otp\": \"987654\", \"token\": \"jwt-abc-xyz\", \"cardNumber\": \"6037991827364512\"}";

        // Act
        var sanitized = AuditSanitizer.Sanitize(rawJson);

        // Assert
        Assert.NotNull(sanitized);
        Assert.Contains("\"username\": \"admin\"", sanitized);
        Assert.Contains("\"password\": \"[REDACTED]\"", sanitized);
        Assert.Contains("\"otp\": \"[REDACTED]\"", sanitized);
        Assert.Contains("\"token\": \"[REDACTED]\"", sanitized);
        Assert.DoesNotContain("SuperSecret123", sanitized);
        Assert.DoesNotContain("987654", sanitized);
        Assert.DoesNotContain("jwt-abc-xyz", sanitized);
    }

    [Fact]
    public void AuditLogEntry_Create_AppliesSanitizerToOldAndNewValues()
    {
        // Arrange
        var oldJson = "{\"status\": \"Pending\", \"otp\": \"123456\"}";
        var newJson = "{\"status\": \"Paid\", \"cardNumber\": \"5022291087654321\", \"cvv2\": \"321\"}";

        // Act
        var entry = AuditLogEntry.Create(
            _tenantId,
            Guid.NewGuid(),
            "Cashier",
            "Update",
            "Invoice",
            "INV-1405-001",
            oldJson,
            newJson,
            reason: null,
            clientIp: "192.168.1.100",
            actionType: AuditActionType.FinancialTransaction,
            userAgent: "Mozilla/5.0");

        // Assert
        Assert.DoesNotContain("123456", entry.OldValuesJson);
        Assert.DoesNotContain("5022291087654321", entry.NewValuesJson);
        Assert.DoesNotContain("321", entry.NewValuesJson);
        Assert.Contains("[REDACTED]", entry.NewValuesJson);
        Assert.Equal("Invoice", entry.EntityName);
    }

    [Fact]
    public void RlsSecurityGuard_AllowsSameTenantAndBlocksCrossTenantAccess()
    {
        // Arrange
        var guard = new RlsSecurityGuard();
        var tenantA = Guid.NewGuid();
        var tenantB = Guid.NewGuid();

        // Act 1: Same tenant access
        var validResult = guard.ValidateTenantAccess(tenantA, tenantA);
        Assert.True(validResult.IsSuccess);

        // Act 2: Cross-tenant access attempt
        var crossTenantResult = guard.ValidateTenantAccess(tenantB, tenantA);
        Assert.True(crossTenantResult.IsFailure);
        Assert.Equal("rls.cross_tenant_violation", crossTenantResult.Error.Code);

        // Act 3: Empty tenant ID
        var emptyTenantResult = guard.ValidateTenantAccess(Guid.Empty, tenantA);
        Assert.True(emptyTenantResult.IsFailure);
        Assert.Equal("rls.missing_tenant_id", emptyTenantResult.Error.Code);
    }

    [Fact]
    public void RateLimitingEngine_EnforcesLimitAndLocksOutAfterMaxAttempts()
    {
        // Arrange
        var engine = new RateLimitingEngine();
        var clientIp = "192.168.1.99";

        // Act & Assert: 3 attempts allowed in window
        var r1 = engine.CheckAndRecordAttempt(clientIp, maxAttemptsPerWindow: 3, windowSeconds: 60);
        Assert.True(r1.IsAllowed);
        Assert.Equal(2, r1.RemainingAttempts);

        var r2 = engine.CheckAndRecordAttempt(clientIp, maxAttemptsPerWindow: 3, windowSeconds: 60);
        Assert.True(r2.IsAllowed);
        Assert.Equal(1, r2.RemainingAttempts);

        var r3 = engine.CheckAndRecordAttempt(clientIp, maxAttemptsPerWindow: 3, windowSeconds: 60);
        Assert.True(r3.IsAllowed);
        Assert.Equal(0, r3.RemainingAttempts);

        // 4th attempt exceeds limit -> blocked
        var r4 = engine.CheckAndRecordAttempt(clientIp, maxAttemptsPerWindow: 3, windowSeconds: 60);
        Assert.False(r4.IsAllowed);
        Assert.True(r4.LockoutSecondsRemaining > 0);

        // Reset clears lockout
        engine.Reset(clientIp);
        var r5 = engine.CheckAndRecordAttempt(clientIp, maxAttemptsPerWindow: 3, windowSeconds: 60);
        Assert.True(r5.IsAllowed);
    }

    [Fact]
    public void SystemHealthService_AggregatesHealthStatusAccurately()
    {
        // Arrange
        var healthService = new SystemHealthService();

        // 1. Liveness check
        var (isLive, liveStatus, uptime, timestamp) = healthService.GetLivenessStatus();
        Assert.True(isLive);
        Assert.Equal("Healthy", liveStatus);

        // 2. Readiness check - All Healthy
        var reportHealthy = healthService.GetReadinessStatus(isDatabaseConnected: true, isPaymentGatewayActive: true, isSmsGatewayActive: true);
        Assert.Equal(HealthStatus.Healthy, reportHealthy.OverallStatus);
        Assert.True(reportHealthy.IsReady);

        // 3. Readiness check - DB disconnected -> Unhealthy & Not Ready
        var reportUnhealthy = healthService.GetReadinessStatus(isDatabaseConnected: false, isPaymentGatewayActive: true, isSmsGatewayActive: true);
        Assert.Equal(HealthStatus.Unhealthy, reportUnhealthy.OverallStatus);
        Assert.False(reportUnhealthy.IsReady);

        // 4. Readiness check - Degraded external gateway -> Still Ready
        var reportDegraded = healthService.GetReadinessStatus(isDatabaseConnected: true, isPaymentGatewayActive: false, isSmsGatewayActive: true);
        Assert.Equal(HealthStatus.Degraded, reportDegraded.OverallStatus);
        Assert.True(reportDegraded.IsReady);
    }
}
