using Acadora.Infrastructure.Services;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase16AutomationAndEnterpriseTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void AutomationEngine_EvaluatesConditionAndExecutesAction()
    {
        // Arrange
        var engine = new AutomationEngine();
        var rule = AutomationRule.Create(
            _tenantId,
            "ارسال پیامک خوش‌آمد به کلاس هنر",
            "StudentEnrolled",
            AutomationActionType.SendSms,
            "{\"templateCode\": \"welcome_art\"}",
            "{\"courseType\":\"Art\"}");

        // Act 1: Condition matches (courseType = Art)
        var payloadMatching = new Dictionary<string, object>
        {
            { "studentName", "آراد بهتویی" },
            { "courseType", "Art" }
        };

        var result1 = engine.EvaluateAndExecute(rule, "StudentEnrolled", payloadMatching);

        Assert.True(result1.IsSuccess);
        Assert.True(result1.Value.IsSuccess);
        Assert.Contains("پیامک", result1.Value.ExecutionResult);

        // Act 2: Condition does not match (courseType = Robotics)
        var payloadNonMatching = new Dictionary<string, object>
        {
            { "studentName", "سارا راد" },
            { "courseType", "Robotics" }
        };

        var result2 = engine.EvaluateAndExecute(rule, "StudentEnrolled", payloadNonMatching);

        Assert.True(result2.IsSuccess);
        Assert.False(result2.Value.IsSuccess);
        Assert.Contains("شرط قانون اتوماسیون برقرار نبود", result2.Value.ExecutionResult);
    }

    [Fact]
    public void WebhookDispatcherEngine_ComputesValidHmacSignature()
    {
        // Arrange
        var secretKey = "super-secret-hmac-key";
        var payloadJson = "{\"eventId\":\"123\",\"eventName\":\"invoice.paid\"}";

        // Act
        var sig1 = WebhookDispatcherEngine.ComputeHmacSignature(payloadJson, secretKey);
        var sig2 = WebhookDispatcherEngine.ComputeHmacSignature(payloadJson, secretKey);
        var sigDifferentKey = WebhookDispatcherEngine.ComputeHmacSignature(payloadJson, "other-key");

        // Assert
        Assert.NotEmpty(sig1);
        Assert.Equal(64, sig1.Length); // 64 hex characters for SHA-256
        Assert.Equal(sig1, sig2); // Deterministic
        Assert.NotEqual(sig1, sigDifferentKey);
    }

    [Fact]
    public void TenantFeatureFlagManager_EnforcesPlanRestrictions()
    {
        // Arrange
        var flagManager = new TenantFeatureFlagManager();

        // 1. Starter Plan
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Starter, "CoreAcademic"));
        Assert.False(flagManager.IsFeatureEnabled(SubscriptionPlan.Starter, "BiAnalytics"));
        Assert.False(flagManager.IsFeatureEnabled(SubscriptionPlan.Starter, "KioskAttendance"));

        // 2. Professional Plan
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Professional, "BiAnalytics"));
        Assert.False(flagManager.IsFeatureEnabled(SubscriptionPlan.Professional, "KioskAttendance"));
        Assert.False(flagManager.IsFeatureEnabled(SubscriptionPlan.Professional, "Webhooks"));

        // 3. Enterprise Plan
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Enterprise, "CoreAcademic"));
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Enterprise, "BiAnalytics"));
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Enterprise, "KioskAttendance"));
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Enterprise, "Webhooks"));
        Assert.True(flagManager.IsFeatureEnabled(SubscriptionPlan.Enterprise, "B2BPortals"));
    }

    [Fact]
    public void CorporateContract_CalculatesEmployerAndEmployeeSplitAccurately()
    {
        // Arrange
        var orgId = Guid.NewGuid();
        var contractResult = CorporateContract.Create(
            _tenantId,
            orgId,
            "قرارداد آموزش انیمیشن پرسنل بانک",
            employerSharePercentage: 70m,
            employeeSharePercentage: 30m,
            maxStudentsQuota: 50,
            DateTime.UtcNow,
            DateTime.UtcNow.AddMonths(6));

        Assert.True(contractResult.IsSuccess);
        var contract = contractResult.Value;

        // Act: 20,000,000 Rials Tuition (2,000,000 Tomans)
        var totalTuition = 20_000_000L;
        var (employerShare, employeeShare) = contract.CalculateShares(totalTuition);

        // Assert
        Assert.Equal(14_000_000L, employerShare.Rials); // 70%
        Assert.Equal(6_000_000L, employeeShare.Rials);  // 30%
        Assert.Equal(1_400_000L, employerShare.ToTomans());
        Assert.Equal(600_000L, employeeShare.ToTomans());
    }

    [Fact]
    public void CorporateContract_Create_Validates100PercentShareSum()
    {
        // Arrange: Sum of shares is 60 + 30 = 90% (Invalid)
        var invalidResult = CorporateContract.Create(
            _tenantId,
            Guid.NewGuid(),
            "قرارداد نامعتبر",
            employerSharePercentage: 60m,
            employeeSharePercentage: 30m,
            maxStudentsQuota: 20,
            DateTime.UtcNow,
            DateTime.UtcNow.AddMonths(3));

        Assert.True(invalidResult.IsFailure);
        Assert.Equal("contract.invalid_shares", invalidResult.Error.Code);
    }

    [Fact]
    public void TenantDataExportService_GeneratesSanitizedExport()
    {
        // Arrange — شمارش‌های واقعی از endpoint می‌آیند؛ اینجا ورودی سرویس را شبیه‌سازی می‌کنیم.
        var exportService = new TenantDataExportService();
        var counts = new TenantExportCounts(
            TotalCourses: 3,
            TotalClasses: 7,
            TotalStudents: 42,
            TotalInvoices: 61,
            AuditLogCount: 128,
            LedgerIntegrityVerified: true);

        // Act
        var json = exportService.GenerateExportJson(_tenantId, "آکادمی هنر و انیمیشن پویا", counts);

        // Assert
        Assert.NotNull(json);
        Assert.Contains(_tenantId.ToString(), json);
        Assert.Contains("آکادمی هنر و انیمیشن پویا", json);
        Assert.Contains("academic", json);
        Assert.Contains("finance", json);
        Assert.Contains("privacySanitized", json);
        // خروجی باید دقیقاً همان شمارش‌های واقعی ورودی را داشته باشد، نه مقدار نمونه.
        Assert.Contains("\"totalStudents\": 42", json);
        Assert.Contains("\"totalInvoices\": 61", json);
        Assert.Contains("\"auditLogCount\": 128", json);
        Assert.DoesNotContain("\"totalStudents\": 140", json);
    }
}
