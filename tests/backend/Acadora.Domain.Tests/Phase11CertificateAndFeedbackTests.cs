using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase11CertificateAndFeedbackTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void Certificate_IssueAndPublicVerification_ReturnsValidDetails()
    {
        // Arrange
        var service = new AcademicAssessmentService();
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        // Act
        var cert = Certificate.Issue(
            _tenantId,
            studentId,
            "سارا راد",
            courseId,
            "دوره جامع انیمیشن دوبعدی",
            "عالی (A+)",
            scorePercent: 96.5,
            teacherFullName: "استاد حسینی",
            customCode: "CERT-1405-ANIM-99").Value;

        var verification = service.VerifyCertificate(cert);

        // Assert
        Assert.Equal("CERT-1405-ANIM-99", cert.VerificationCode);
        Assert.Equal("https://acadora.ir/verify/CERT-1405-ANIM-99", cert.QrCodeData);
        Assert.Equal(CertificateStatus.Valid, cert.Status);

        Assert.True(verification.IsValid);
        Assert.Equal("سارا راد", verification.StudentFullName);
        Assert.Equal("دوره جامع انیمیشن دوبعدی", verification.CourseTitle);
        Assert.Equal("عالی (A+)", verification.FinalGrade);
        Assert.Equal(96.5, verification.ScorePercent);
    }

    [Fact]
    public void Certificate_Revocation_MarksStatusAsRevokedAndFailsValidation()
    {
        // Arrange
        var service = new AcademicAssessmentService();
        var cert = Certificate.Issue(
            _tenantId,
            Guid.NewGuid(),
            "امیر قاسمی",
            Guid.NewGuid(),
            "طراحی کاراکتر",
            "خوب (B)").Value;

        // Act
        var revokeResult = cert.Revoke("ثبت‌نام ابطال شده و گواهی اشتباه صادر گردیده بود", DateTime.UtcNow);
        var verification = service.VerifyCertificate(cert);

        // Assert
        Assert.True(revokeResult.IsSuccess);
        Assert.Equal(CertificateStatus.Revoked, cert.Status);
        Assert.NotNull(cert.RevocationReason);
        Assert.False(verification.IsValid);
        Assert.Equal("Revoked", verification.Status);
        Assert.Equal("ثبت‌نام ابطال شده و گواهی اشتباه صادر گردیده بود", verification.RevocationReason);
    }

    [Fact]
    public void AcademyEvent_Registration_DeductsCapacityAndClosesWhenFull()
    {
        // Arrange
        var evt = AcademyEvent.Create(
            _tenantId,
            "کارگاه مجسمه‌سازی و سفالگری",
            "کارگاه تخصصی ۳ روزه",
            EventType.Workshop,
            DateTime.UtcNow.AddDays(5),
            DateTime.UtcNow.AddDays(8),
            capacity: 2,
            ticketPrice: Money.FromTomans(300_000)).Value;

        Assert.Equal(2, evt.Capacity);
        Assert.Equal(2, evt.RemainingCapacity);
        Assert.Equal(EventStatus.Published, evt.Status);

        // Act 1: Register 1st attendee
        var reg1 = evt.RegisterAttendee(Guid.NewGuid(), "مریم کریمی", "09121112233", Money.FromTomans(300_000));
        Assert.True(reg1.IsSuccess);
        Assert.Equal(1, evt.RegisteredCount);
        Assert.Equal(1, evt.RemainingCapacity);
        Assert.Equal(EventStatus.Published, evt.Status);

        // Act 2: Register 2nd attendee (Capacity reaches full)
        var reg2 = evt.RegisterAttendee(Guid.NewGuid(), "پویان نوری", "09351112233", Money.FromTomans(300_000));
        Assert.True(reg2.IsSuccess);
        Assert.Equal(2, evt.RegisteredCount);
        Assert.Equal(0, evt.RemainingCapacity);
        Assert.Equal(EventStatus.RegistrationClosed, evt.Status);

        // Act 3: 3rd registration attempt should fail
        var reg3 = evt.RegisterAttendee(Guid.NewGuid(), "سروش امینی", "09191112233", Money.FromTomans(300_000));
        Assert.True(reg3.IsFailure);
        Assert.Equal("event.registration_closed", reg3.Error.Code);
    }

    [Fact]
    public void AcademicAssessmentService_GenerateReportCard_CalculatesAverageGradePercent()
    {
        // Arrange
        var service = new AcademicAssessmentService();
        var studentId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var assessment1 = StudentAssessment.Create(
            _tenantId, studentId, classGroupId, courseId,
            "میان‌ترم تئوری رنگ", AssessmentType.MidtermExam,
            score: 18, maxScore: 20, assessedByTeacherPersonId: teacherId).Value; // 90%

        var assessment2 = StudentAssessment.Create(
            _tenantId, studentId, classGroupId, courseId,
            "پروژه نهایی نقاشی پرتره", AssessmentType.PracticalProject,
            score: 95, maxScore: 100, assessedByTeacherPersonId: teacherId).Value; // 95%

        var assessments = new[] { assessment1, assessment2 };

        // Act
        var reportCard = service.GenerateReportCard(
            _tenantId,
            studentId,
            classGroupId,
            "ترم پاییز ۱۴۰۵",
            attendancePercentage: 100.0,
            assessments,
            teacherNotes: "هنرجوی کوشا و خلاق در پروژه‌های عملی");

        // Assert
        Assert.Equal(2, reportCard.TotalAssessmentsCount);
        Assert.Equal(100.0, reportCard.AttendancePercentage);
        Assert.Equal(92.5, reportCard.AverageGradePercent); // (90 + 95) / 2 = 92.5%
        Assert.Equal("هنرجوی کوشا و خلاق در پروژه‌های عملی", reportCard.TeacherSummaryNotes);
    }

    [Fact]
    public void TeacherPrivateFeedback_AverageScoreAndRatingSummary()
    {
        // Arrange
        var service = new AcademicAssessmentService();
        var teacherId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();

        // Act 1: Submit valid feedback
        var feedback1 = TeacherPrivateFeedback.Submit(
            _tenantId, teacherId, courseId, classGroupId, Guid.NewGuid(),
            masteryScore: 5, teachingDeliveryScore: 4, ethicsAndCommunicationScore: 5,
            punctualityScore: 4, homeworkFollowUpScore: 5, privateNotes: "تدریس عالی بود").Value;

        Assert.Equal(4.6, feedback1.AverageScore); // (5+4+5+4+5)/5 = 4.6

        var feedback2 = TeacherPrivateFeedback.Submit(
            _tenantId, teacherId, courseId, classGroupId, Guid.NewGuid(),
            masteryScore: 4, teachingDeliveryScore: 4, ethicsAndCommunicationScore: 4,
            punctualityScore: 5, homeworkFollowUpScore: 4).Value;

        var ratingSummary = service.CalculateTeacherRating(new[] { feedback1, feedback2 });

        // Assert
        Assert.Equal(2, ratingSummary.TotalFeedbacksCount);
        Assert.Equal(4.4, ratingSummary.OverallAverage);
        Assert.Equal(4.5, ratingSummary.MasteryAverage);
        Assert.Equal(4.5, ratingSummary.PunctualityAverage);

        // Act 2: Invalid score range should fail
        var badFeedback = TeacherPrivateFeedback.Submit(
            _tenantId, teacherId, courseId, classGroupId, Guid.NewGuid(),
            masteryScore: 6, teachingDeliveryScore: 3, ethicsAndCommunicationScore: 4,
            punctualityScore: 5, homeworkFollowUpScore: 2);

        Assert.True(badFeedback.IsFailure);
        Assert.Equal("feedback.invalid_score_range", badFeedback.Error.Code);
    }

    [Fact]
    public void CourseNpsSurvey_CalculatesNetPromoterScoreAccurately()
    {
        // Arrange
        var service = new AcademicAssessmentService();
        var courseId = Guid.NewGuid();

        // 6 Promoters (score 9-10)
        // 2 Passives (score 7-8)
        // 2 Detractors (score 0-6)
        var surveys = new List<CourseNpsSurvey>
        {
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 10).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 10).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 9).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 9).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 9).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 10).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 8).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 7).Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 5, "سرعت تدریس بالا بود").Value,
            CourseNpsSurvey.Submit(_tenantId, courseId, Guid.NewGuid(), 4, "امکانات سیستم نیاز به ارتقا دارد").Value
        };

        // Act
        var npsSummary = service.CalculateNetPromoterScore(surveys);

        // Assert
        // Total = 10
        // Promoters = 6 (60%)
        // Passives = 2 (20%)
        // Detractors = 2 (20%)
        // NPS = 60 - 20 = +40
        Assert.Equal(10, npsSummary.TotalResponsesCount);
        Assert.Equal(60.0, npsSummary.PromoterPercentage);
        Assert.Equal(20.0, npsSummary.PassivePercentage);
        Assert.Equal(20.0, npsSummary.DetractorPercentage);
        Assert.Equal(40.0, npsSummary.NetPromoterScore);
    }
}
