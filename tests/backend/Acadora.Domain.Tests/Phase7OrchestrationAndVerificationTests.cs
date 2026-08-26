using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase7OrchestrationAndVerificationTests
{
    [Fact]
    public void StudentHealthEngine_CalculatesAccurateHealthScoreAndRiskLevel()
    {
        var studentId = Guid.NewGuid();

        // 1. Model student (Active, 10/10 sessions, no overdue invoices, 3 assignments)
        var highReport = StudentHealthAndRiskEngine.EvaluateStudentHealth(
            studentPersonId: studentId,
            totalPlannedSessions: 10,
            attendedSessions: 10,
            unexcusedAbsences: 0,
            hasOverdueInvoices: false,
            overdueInstallmentsCount: 0,
            submittedAssignmentsCount: 3
        );

        Assert.True(highReport.OverallHealthScore >= 80);
        Assert.Equal(ChurnRiskLevel.Low, highReport.RiskLevel);
        Assert.Equal(100.0, highReport.AttendancePercentage);
        Assert.False(highReport.HasOverduePayments);

        // 2. Struggling student (5/10 sessions, 3 unexcused absences, overdue invoice, 0 assignments)
        var atRiskReport = StudentHealthAndRiskEngine.EvaluateStudentHealth(
            studentPersonId: studentId,
            totalPlannedSessions: 10,
            attendedSessions: 5,
            unexcusedAbsences: 3,
            hasOverdueInvoices: true,
            overdueInstallmentsCount: 2,
            submittedAssignmentsCount: 0
        );

        Assert.True(atRiskReport.OverallHealthScore < 40);
        Assert.True(atRiskReport.RiskLevel is ChurnRiskLevel.High or ChurnRiskLevel.Critical);
        Assert.True(atRiskReport.HasOverduePayments);
        Assert.NotEmpty(atRiskReport.RetentionRecommendations);
        Assert.Contains(atRiskReport.RetentionRecommendations, r => r.Contains("مشاوره تلفنی"));
    }

    [Fact]
    public void CertificateVerificationGateway_GeneratesAndVerifiesBilingualCertificates()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var jalaliYear = 1405;

        var certCode = CertificateVerificationGateway.GenerateCertificateCode(tenantId, studentId, courseId, jalaliYear);

        Assert.StartsWith("ACD-CERT-1405-", certCode);
        Assert.Equal(22, certCode.Length); // ACD-CERT-1405-XXXXXXXX

        // Successful verification
        var successResult = CertificateVerificationGateway.VerifyCertificate(
            certificateCode: certCode,
            expectedCode: certCode,
            studentFa: "آوا کاظمی",
            studentEn: "Ava Kazemi",
            courseFa: "انیمیشن دو بعدی پیشرفته",
            courseEn: "Advanced 2D Animation",
            level: "پیشرفته (سطح ۳)",
            honor: "عالی (با تقدیر ویژه)",
            teacher: "استاد سهیلا نوری",
            issueDateUtc: DateTime.UtcNow
        );

        Assert.True(successResult.IsValid);
        Assert.Equal(certCode, successResult.CertificateCode);
        Assert.Equal("آوا کاظمی", successResult.StudentFullNameFa);
        Assert.Equal("Ava Kazemi", successResult.StudentFullNameEn);
        Assert.Equal("Advanced 2D Animation", successResult.CourseTitleEn);
        Assert.Contains($"/verify/{certCode}", successResult.PublicVerificationUrl);

        // Failed verification (wrong code)
        var failedResult = CertificateVerificationGateway.VerifyCertificate(
            certificateCode: "ACD-CERT-FAKE-1234",
            expectedCode: certCode,
            studentFa: "آوا کاظمی",
            studentEn: "Ava Kazemi",
            courseFa: "انیمیشن",
            courseEn: "Animation",
            level: "سطح ۱",
            honor: "خوب",
            teacher: "استاد نوری",
            issueDateUtc: DateTime.UtcNow
        );

        Assert.False(failedResult.IsValid);
        Assert.NotNull(failedResult.ErrorMessage);
    }
}
