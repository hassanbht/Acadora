using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase20PlacementAndBrandingTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void LevelRecommendationEngine_RecommendsAdvancedLevelForHighScores()
    {
        // Arrange
        var engine = new LevelRecommendationEngine();
        var test = OnlinePlacementQuiz.Create(_tenantId, "آزمون تعیین سطح انیمیشن ۲ بعدی", "Animation");
        test.AddQuestion("فرمت مناسب تصاویر شفاف چیست؟", new List<string> { "JPEG", "PNG", "BMP" }, correctIndex: 1, points: 10);
        test.AddQuestion("فریم ریت استاندارد انیمیشن چیست؟", new List<string> { "12", "24", "30" }, correctIndex: 1, points: 10);

        var q1 = test.Questions.First();
        var q2 = test.Questions.Last();

        var answers = new Dictionary<Guid, int>
        {
            { q1.Id, 1 }, // Correct
            { q2.Id, 1 }  // Correct
        };

        // Act
        var result = engine.EvaluateSubmission(test, answers);

        // Assert
        Assert.Equal(2, result.TotalQuestions);
        Assert.Equal(2, result.CorrectAnswers);
        Assert.Equal(20, result.TotalScoreEarned);
        Assert.Equal(100.0, result.ScorePercentage);
        Assert.Contains("پیشرفته", result.RecommendedLevel);
    }

    [Fact]
    public void LevelRecommendationEngine_RecommendsBeginnerLevelForLowScores()
    {
        // Arrange
        var engine = new LevelRecommendationEngine();
        var test = OnlinePlacementQuiz.Create(_tenantId, "آزمون تعیین سطح برنامه نویسی", "Programming");
        test.AddQuestion("متغیر عددی چیست؟", new List<string> { "int", "string", "bool" }, correctIndex: 0, points: 10);
        test.AddQuestion("حلقه تکرار چیست؟", new List<string> { "for", "if", "switch" }, correctIndex: 0, points: 10);

        var q1 = test.Questions.First();
        var q2 = test.Questions.Last();

        var wrongAnswers = new Dictionary<Guid, int>
        {
            { q1.Id, 1 }, // Wrong
            { q2.Id, 2 }  // Wrong
        };

        // Act
        var result = engine.EvaluateSubmission(test, wrongAnswers);

        // Assert
        Assert.Equal(0, result.CorrectAnswers);
        Assert.Equal(0.0, result.ScorePercentage);
        Assert.Contains("مقدماتی", result.RecommendedLevel);
    }

    [Fact]
    public void DigitalEnrollmentContract_GeneratesUniqueTrackingCodeAndSigns()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var contract = DigitalEnrollmentContract.Create(_tenantId, studentId, courseId, "شرایط و مقررات انضباطی ترم پاییز");

        Assert.False(contract.IsSigned);
        Assert.StartsWith("CTR-1405-", contract.ContractTrackingCode);

        // Act 1: Sign with valid signature and national code
        var signResult = contract.SignContract("base64-signature-blob-xyz", "0077993047");

        Assert.True(signResult.IsSuccess);
        Assert.True(contract.IsSigned);
        Assert.Equal("0077993047", contract.ParentNationalCode);
        Assert.NotNull(contract.SignedAtUtc);

        // Act 2: Fail on missing signature
        var emptyContract = DigitalEnrollmentContract.Create(_tenantId, studentId, courseId, "قوانین");
        var failResult = emptyContract.SignContract("", "0077993047");
        Assert.True(failResult.IsFailure);
        Assert.Equal("contract.signature_required", failResult.Error.Code);
    }

    [Fact]
    public void TenantBrandingConfig_ValidatesHexColorsAndCustomDomain()
    {
        // Act 1: Valid Branding
        var validResult = TenantBrandingConfig.Create(
            _tenantId,
            primaryColorHex: "#6366F1",
            secondaryColorHex: "#EC4899",
            logoUrl: "https://cdn.acadora.ir/logos/academy1.png",
            customDomain: "pooya.acadora.ir");

        Assert.True(validResult.IsSuccess);
        var config = validResult.Value;
        Assert.Equal("#6366F1", config.PrimaryColorHex);
        Assert.Equal("pooya.acadora.ir", config.CustomDomain);

        // Act 2: Invalid Primary Hex Color
        var invalidHexResult = TenantBrandingConfig.Create(
            _tenantId,
            primaryColorHex: "invalid-blue");

        Assert.True(invalidHexResult.IsFailure);
        Assert.Equal("branding.invalid_primary_color", invalidHexResult.Error.Code);
    }

    [Fact]
    public void BranchTransferManager_ExecutesTransferWorkflowWithFinancialIntegrity()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var branchSource = Guid.NewGuid();
        var branchDest = Guid.NewGuid();
        var creditBalance = Money.FromTomans(500_000); // 5,000,000 Rials

        // Act 1: Create Transfer Request
        var transferResult = BranchTransferRequest.Create(
            _tenantId,
            studentId,
            branchSource,
            branchDest,
            "تغییر محل سکونت خانواده به منطقه ۲",
            creditBalance);

        Assert.True(transferResult.IsSuccess);
        var transfer = transferResult.Value;
        Assert.Equal(BranchTransferStatus.Requested, transfer.Status);
        Assert.Equal(5_000_000L, transfer.TransferredBalance.Rials);

        // Act 2: Approve by Source Branch
        transfer.ApproveBySource();
        Assert.Equal(BranchTransferStatus.ApprovedBySource, transfer.Status);

        // Act 3: Approve by Destination and Complete
        transfer.ApproveAndComplete();
        Assert.Equal(BranchTransferStatus.Completed, transfer.Status);
        Assert.NotNull(transfer.CompletedAtUtc);

        // Act 4: Prevent transfer to the same branch
        var sameBranchResult = BranchTransferRequest.Create(
            _tenantId,
            studentId,
            branchSource,
            branchSource,
            "انتقال نامعتبر");

        Assert.True(sameBranchResult.IsFailure);
        Assert.Equal("transfer.same_branch", sameBranchResult.Error.Code);
    }
}
