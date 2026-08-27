using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase26PracticalFeaturesTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void CoursePackage_CreateAndAddAddons_CalculatesCorrectly()
    {
        var courseLevelId = Guid.NewGuid();
        var pkg = CoursePackage.Create(
            _tenantId,
            courseLevelId,
            "پکیج جامع نقاشی دیجیتال تابستانه",
            sessionCount: 16,
            validityDays: 120,
            price: Money.FromTomans(1_500_000),
            discount: Money.FromTomans(200_000)
        );

        Assert.True(pkg.IsSuccess);
        Assert.Equal(16, pkg.Value.SessionCount);
        Assert.Equal(120, pkg.Value.ValidityDays);
        Assert.True(pkg.Value.IsActive);

        var addon1 = pkg.Value.AddAddon("قلم نوری و پد لمسی", Money.FromTomans(350_000), isMandatory: false);
        var addon2 = pkg.Value.AddAddon("جزوه تخصصی کاراکترسازی", Money.FromTomans(100_000), isMandatory: true);

        Assert.True(addon1.IsSuccess);
        Assert.True(addon2.IsSuccess);
        Assert.Equal(2, pkg.Value.Addons.Count);
    }

    [Fact]
    public void Installment_RecordPayment_UpdatesStatusToPaid()
    {
        var invoiceId = Guid.NewGuid();
        var dueDate = DateTime.UtcNow.AddDays(30);
        var installment = new Installment(_tenantId, invoiceId, 1, dueDate, Money.FromTomans(500_000));

        Assert.Equal(InstallmentStatus.Pending, installment.Status);
        Assert.Equal(Money.Zero, installment.PaidAmount);

        // Partial pay
        installment.RecordPayment(Money.FromTomans(200_000), DateTime.UtcNow);
        Assert.Equal(InstallmentStatus.PartiallyPaid, installment.Status);

        // Full pay
        installment.RecordPayment(Money.FromTomans(300_000), DateTime.UtcNow);
        Assert.Equal(InstallmentStatus.Paid, installment.Status);
        Assert.NotNull(installment.PaidAtUtc);
    }

    [Fact]
    public void MakeupSessionRequest_CreateAndApprove_SetsApprovedStatus()
    {
        var studentId = Guid.NewGuid();
        var originalSessionId = Guid.NewGuid();
        var targetSessionId = Guid.NewGuid();
        var approverId = Guid.NewGuid();

        var req = MakeupSessionRequest.Create(_tenantId, studentId, originalSessionId, validityDays: 30, "غیبت موجه با گواهی پزشکی");
        Assert.True(req.IsSuccess);
        Assert.Equal(MakeupSessionStatus.Requested, req.Value.Status);

        var appRes = req.Value.Approve(approverId, targetSessionId);
        Assert.True(appRes.IsSuccess);
        Assert.Equal(MakeupSessionStatus.Approved, req.Value.Status);
        Assert.Equal(targetSessionId, req.Value.TargetClassSessionId);
    }

    [Fact]
    public void CourseRenewal_Engine_CalculatesRetentionAndAcceptsOffer()
    {
        var studentId = Guid.NewGuid();
        var currentClassId = Guid.NewGuid();
        var targetCourseId = Guid.NewGuid();

        var offer = RenewalOffer.Create(
            _tenantId,
            studentId,
            currentClassId,
            targetCourseId,
            targetClassGroupId: null,
            discountPercentage: 15.0m,
            specialPrice: Money.FromTomans(1_200_000),
            validityDays: 14,
            notes: "پیشنهاد تمدید ترم پیشرفته با تخفیف ویژه"
        );

        Assert.True(offer.IsSuccess);
        Assert.Equal(RenewalOfferStatus.Pending, offer.Value.Status);

        var acceptRes = offer.Value.Accept(DateTime.UtcNow);
        Assert.True(acceptRes.IsSuccess);
        Assert.Equal(RenewalOfferStatus.Accepted, offer.Value.Status);

        var isEligible = CourseRenewalEngine.IsEligibleForRenewal(totalSessions: 12, completedSessions: 10, classEndDateUtc: DateTime.UtcNow.AddDays(10), nowUtc: DateTime.UtcNow);
        Assert.True(isEligible);
    }

    [Fact]
    public void FeedbackAndNps_SubmitScores_CorrectlyCalculatesAveragesAndCategories()
    {
        var teacherPersonId = Guid.NewGuid();
        var studentPersonId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();

        var fb = TeacherPrivateFeedback.Submit(
            _tenantId,
            teacherPersonId,
            courseId,
            classGroupId,
            studentPersonId,
            masteryScore: 5,
            teachingDeliveryScore: 5,
            ethicsAndCommunicationScore: 4,
            punctualityScore: 5,
            homeworkFollowUpScore: 4,
            privateNotes: "تسلط عالی و برخورد بسیار حرفه‌ای با کودکان"
        );

        Assert.True(fb.IsSuccess);
        Assert.Equal(4.6, fb.Value.AverageScore);

        var promoterSurvey = CourseNpsSurvey.Submit(_tenantId, courseId, studentPersonId, 10, "دوره بسیار عالی و کاربردی");
        Assert.True(promoterSurvey.IsSuccess);
        Assert.Equal(NpsCategory.Promoter, promoterSurvey.Value.Category);

        var detractorSurvey = CourseNpsSurvey.Submit(_tenantId, courseId, studentPersonId, 5, "سرعت تدریس بالا بود");
        Assert.True(detractorSurvey.IsSuccess);
        Assert.Equal(NpsCategory.Detractor, detractorSurvey.Value.Category);
    }
}
