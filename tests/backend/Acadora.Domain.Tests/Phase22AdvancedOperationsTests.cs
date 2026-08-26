using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase22AdvancedOperationsTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void GeofenceValidationEngine_ValidatesLocationWithinAllowedRadius()
    {
        // Arrange
        var engine = new GeofenceValidationEngine();
        var destination = new GeoCoordinate(35.70000, 51.40000); // Home
        var teacherLocation = new GeoCoordinate(35.70040, 51.40030); // ~50 meters away

        // Act
        var result = engine.ValidateLocation(teacherLocation, destination, maxAllowedRadiusMeters: 200.0);

        // Assert
        Assert.True(result.IsWithinRadius);
        Assert.True(result.DistanceMeters < 200.0);
        Assert.Contains("تایید شد", result.Message);
    }

    [Fact]
    public void GeofenceValidationEngine_RejectsLocationOutsideRadius()
    {
        // Arrange
        var engine = new GeofenceValidationEngine();
        var destination = new GeoCoordinate(35.70000, 51.40000);
        var farTeacherLocation = new GeoCoordinate(35.71800, 51.40000); // ~2000 meters away

        // Act
        var result = engine.ValidateLocation(farTeacherLocation, destination, maxAllowedRadiusMeters: 200.0);

        // Assert
        Assert.False(result.IsWithinRadius);
        Assert.True(result.DistanceMeters > 1000.0);
        Assert.Contains("بیشتر از شعاع مجاز", result.Message);
    }

    [Fact]
    public void MultiCurrencyLedger_RecordsForeignTuitionWithRialEquivalent()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var usdAmount = 100m;
        var exchangeRate = 700_000m; // 700,000 Rials per USD

        // Act
        var entryResult = MultiCurrencyLedgerEntry.Create(
            _tenantId,
            studentId,
            CurrencyType.USD,
            usdAmount,
            exchangeRate,
            "شهریه دوره نقاشی دیجیتال — هنرجوی خارج از کشور (دبی)",
            referenceId: "PAY-STRIPE-USD-889");

        // Assert
        Assert.True(entryResult.IsSuccess);
        var entry = entryResult.Value;
        Assert.Equal(CurrencyType.USD, entry.Currency);
        Assert.Equal(100m, entry.ForeignAmount);
        Assert.Equal(70_000_000L, entry.EquivalentRials.Rials);
        Assert.Equal(7_000_000L, entry.EquivalentRials.ToTomans());
    }

    [Fact]
    public void CurrencyExchangeEngine_CalculatesAccurateConversion()
    {
        // Arrange
        var exchangeEngine = new CurrencyExchangeEngine();
        var aedAmount = 250m;
        var aedToRials = 190_000m;

        // Act
        var convertedMoney = exchangeEngine.ConvertToRials(aedAmount, aedToRials);

        // Assert
        Assert.Equal(47_500_000L, convertedMoney.Rials);
        Assert.Equal(4_750_000L, convertedMoney.ToTomans());
    }

    [Fact]
    public void StudentChurnRiskPredictor_IdentifiesHighRiskStudentsWithConsecutiveAbsences()
    {
        // Arrange
        var predictor = new StudentChurnRiskPredictor();
        var studentId = Guid.NewGuid();

        // Act 1: Student with 3 consecutive absences + overdue debt + missing homework
        var evaluation = predictor.EvaluateRisk(
            studentId,
            consecutiveAbsences: 3,
            hasOverdueDebt: true,
            unsubmittedHomeworks: 2);

        // Assert
        Assert.Equal(100, evaluation.RiskScorePercentage);
        Assert.Equal(ChurnRiskLevel.Critical, evaluation.RiskLevel);
        Assert.Contains("تماس تلفنی فوری", evaluation.RecommendedAction);

        // Act 2: Healthy student with 0 absences, 0 debt, 0 missing homework
        var healthyEval = predictor.EvaluateRisk(studentId, 0, false, 0);
        Assert.Equal(0, healthyEval.RiskScorePercentage);
        Assert.Equal(ChurnRiskLevel.Low, healthyEval.RiskLevel);
    }
}
