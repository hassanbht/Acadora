using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase2DigitalOperationsTests
{
    [Fact]
    public void FormTemplateEngine_ValidatesSchema_AndComputesSha256Hash()
    {
        var engine = new FormTemplateEngine();
        var schema = new FormTemplateSchema("CONSENT_TEST", "فرم رضایت‌نامه", 1, new List<FormFieldDefinition>
        {
            new() { Key = "StudentName", LabelFa = "نام هنرجو", FieldType = FormFieldType.Text, IsRequired = true },
            new() { Key = "Age", LabelFa = "سن هنرجو", FieldType = FormFieldType.Number, IsRequired = true },
            new() { Key = "Signature", LabelFa = "امضا", FieldType = FormFieldType.Signature, IsRequired = true }
        });

        // 1. Invalid payload (missing age and signature)
        var invalidPayload = new FormSubmissionPayload(
            TemplateId: Guid.NewGuid(),
            SubmitterPersonId: Guid.NewGuid(),
            FieldValues: new Dictionary<string, object> { ["StudentName"] = "آوا کاظمی" },
            SignatureBase64: null
        );

        var invalidRes = engine.ValidateAndHashSubmission(schema, invalidPayload);
        Assert.False(invalidRes.IsValid);
        Assert.NotEmpty(invalidRes.Errors);

        // 2. Valid payload
        var validPayload = new FormSubmissionPayload(
            TemplateId: Guid.NewGuid(),
            SubmitterPersonId: Guid.NewGuid(),
            FieldValues: new Dictionary<string, object>
            {
                ["StudentName"] = "آوا کاظمی",
                ["Age"] = 14
            },
            SignatureBase64: "BASE64_SIGNATURE_BYTES_SAMPLE"
        );

        var validRes = engine.ValidateAndHashSubmission(schema, validPayload);
        Assert.True(validRes.IsValid);
        Assert.NotNull(validRes.DocumentHash);
        Assert.Equal(64, validRes.DocumentHash.Length); // 256-bit hex hash
    }

    [Fact]
    public void TeacherPayroll_CalculatesPayout_OnlyFromConfirmedSessions()
    {
        var payrollEngine = new TeacherPayrollAuditEngine();
        var teacherId = Guid.NewGuid();

        var sessions = new List<TeacherSessionPayoutItem>
        {
            new(Guid.NewGuid(), 1, DateTime.UtcNow.AddDays(-10), IsFinalized: true, IsTeacherConfirmed: true, Money.FromTomans(300000), 12),
            new(Guid.NewGuid(), 2, DateTime.UtcNow.AddDays(-8), IsFinalized: true, IsTeacherConfirmed: true, Money.FromTomans(300000), 10),
            new(Guid.NewGuid(), 3, DateTime.UtcNow.AddDays(-5), IsFinalized: true, IsTeacherConfirmed: false, Money.FromTomans(300000), 11), // Suspended!
            new(Guid.NewGuid(), 4, DateTime.UtcNow.AddDays(-2), IsFinalized: false, IsTeacherConfirmed: false, Money.FromTomans(300000), 0) // Planned
        };

        var result = payrollEngine.CalculatePayroll(
            teacherPersonId: teacherId,
            baseSalary: Money.FromTomans(5000000),
            perSessionRate: Money.FromTomans(300000),
            sessions: sessions
        );

        Assert.Equal(3, result.TotalFinalizedSessions);
        Assert.Equal(2, result.PayableConfirmedSessionsCount);
        Assert.Equal(1, result.SuspendedUnconfirmedSessionsCount); // Session #3 flagged as suspended

        // Earnings from 2 confirmed sessions = 600,000 Tomans
        Assert.Equal(Money.FromTomans(600000).Rials, result.SessionsEarnings.Rials);
        Assert.True(result.NetPayableAmount.Rials > 0);
    }

    [Fact]
    public void KioskSecurity_GeneratesAndVerifiesTotpQr_AndPreventsReplayFraud()
    {
        var kioskEngine = new KioskSecurityEngine();
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var secret = "SECRET_KIOSK_KEY_ACADORA_2026";

        var guardians = new List<AuthorizedGuardianInfo>
        {
            new(Guid.NewGuid(), "حسین کاظمی", "پدر", "0011223344", PhoneNumber.Create("09121112233").Value, IsAuthorizedForPickup: true),
            new(Guid.NewGuid(), "راننده سرویس", "راننده", "0099887766", PhoneNumber.Create("09129998877").Value, IsAuthorizedForPickup: false)
        };

        // Generate dynamic 30s token
        var token = kioskEngine.GenerateDynamicQrToken(tenantId, studentId, secret);
        Assert.NotEmpty(token);

        // First verification -> Success with authorized pickup person
        var verifyRes1 = kioskEngine.VerifyQrScan(tenantId, studentId, token, secret, "آوا کاظمی", guardians);
        Assert.True(verifyRes1.IsValid);
        Assert.NotNull(verifyRes1.AuthorizedGuardians);
        Assert.Single(verifyRes1.AuthorizedGuardians);
        Assert.Equal("حسین کاظمی", verifyRes1.AuthorizedGuardians[0].FullName);

        // Second verification with identical token -> Replay protection failure!
        var verifyRes2 = kioskEngine.VerifyQrScan(tenantId, studentId, token, secret, "آوا کاظمی", guardians);
        Assert.False(verifyRes2.IsValid);
        Assert.Contains("منقضی", verifyRes2.Message);
    }

    [Fact]
    public void PlacementAndGrowthEngine_EvaluatesScores_AndGeneratesCertificateHash()
    {
        var engine = new PlacementAssessmentAndGrowthEngine();

        var answers = new List<PlacementQuestionAnswerItem>
        {
            new(1, SelectedOption: 2, CorrectOption: 2, Points: 20),
            new(2, SelectedOption: 1, CorrectOption: 1, Points: 20),
            new(3, SelectedOption: 3, CorrectOption: 3, Points: 20),
            new(4, SelectedOption: 2, CorrectOption: 2, Points: 20),
            new(5, SelectedOption: 4, CorrectOption: 4, Points: 20)
        };

        var result = engine.EvaluatePlacementTest(answers);

        Assert.Equal(100, result.TotalScore);
        Assert.Equal("ADVANCED-3", result.RecommendedLevelCode);
        Assert.Contains("پیشرفته", result.RecommendedLevelTitleFa);

        var certCode = engine.GenerateCertificateVerificationHash(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), DateTime.UtcNow);
        Assert.StartsWith("ACAD-", certCode);
    }
}
