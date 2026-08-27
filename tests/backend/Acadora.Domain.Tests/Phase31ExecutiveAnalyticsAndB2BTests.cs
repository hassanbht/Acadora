using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase31ExecutiveAnalyticsAndB2BTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void EquipmentLoan_CheckoutAndOverdueReturn_CalculatesFinesCorrectly()
    {
        var asset = EquipmentAsset.Create(
            _tenantId,
            "EQ-WAC-99",
            "قلم نوری وکام",
            "DrawingTablet",
            Money.FromTomans(25_000),
            "SN-998877"
        );

        Assert.True(asset.IsAvailable);

        var borrowerId = Guid.NewGuid();
        var borrowDate = new DateOnly(2026, 8, 1);
        var dueDate = new DateOnly(2026, 8, 8);

        var loanRes = EquipmentLoanRecord.Create(
            _tenantId,
            asset.Id,
            borrowerId,
            borrowDate,
            dueDate,
            Money.FromTomans(500_000)
        );

        Assert.True(loanRes.IsSuccess);
        var loan = loanRes.Value;
        Assert.Equal(AssetLoanStatus.Active, loan.Status);

        asset.MarkBorrowed();
        Assert.False(asset.IsAvailable);

        // Return 3 days late (August 11)
        var returnDate = new DateOnly(2026, 8, 11);
        var completeRes = loan.CompleteReturn(returnDate, asset.DailyOverdueFine);

        Assert.True(completeRes.IsSuccess);
        Assert.Equal(AssetLoanStatus.Returned, loan.Status);
        Assert.Equal(75_000, loan.OverdueFinePaid.ToTomans()); // 3 days * 25,000 = 75,000

        asset.MarkReturned();
        Assert.True(asset.IsAvailable);
    }

    [Fact]
    public void CorporateOrganization_Create_SetsFieldsProperly()
    {
        var org = CorporateOrganization.Create(
            _tenantId,
            "شرکت فناوران همراه پویا",
            "10103456789",
            "09121112233",
            "info@fanavaran.ir"
        );

        Assert.NotNull(org);
        Assert.Equal("شرکت فناوران همراه پویا", org.OrgName);
        Assert.Equal("10103456789", org.RegistrationNumber);
        Assert.True(org.IsActive);
    }

    [Fact]
    public void ChurnPredictionEngine_EvaluatesRiskLevels_Appropriately()
    {
        var engine = new ChurnPredictionEngine();
        var studentId = Guid.NewGuid();

        // Critical risk: 3 consecutive absences, 30 overdue days, missing homeworks
        var assessmentCritical = engine.AssessStudentRisk(
            studentId,
            "کیان رضایی",
            attendanceRatePercent: 40,
            consecutiveAbsencesCount: 3,
            overdueInstallmentDays: 30,
            npsScore: 4,
            missingHomeworksCount: 3
        );

        Assert.Equal(ChurnRiskLevel.Critical, assessmentCritical.RiskLevel);
        Assert.False(string.IsNullOrWhiteSpace(assessmentCritical.RecommendedAction));
        Assert.True(assessmentCritical.RiskScore >= 80);

        // Low risk: 95% attendance, 0 absences, 0 overdue days
        var assessmentLow = engine.AssessStudentRisk(
            studentId,
            "آرتین بهتویی",
            attendanceRatePercent: 95,
            consecutiveAbsencesCount: 0,
            overdueInstallmentDays: 0,
            npsScore: 10
        );

        Assert.Equal(ChurnRiskLevel.Low, assessmentLow.RiskLevel);
    }
}
