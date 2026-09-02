using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public sealed class RegistrationWizardAndEnrollmentAutomationTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void ValidateCourseAge_WhenStudentAgeViolatesBounds_ReturnsAppropriateDomainErrors()
    {
        // Arrange
        var service = new EnrollmentService();
        var course = Course.Create(
            _tenantId,
            "هنرهای تجسمی و تصویرسازی کودکان",
            "ART-KIDS-101",
            categoryId: null,
            description: "دوره تصویرسازی خلاق برای سنین ۸ تا ۱۲ سال",
            minAge: 8,
            maxAge: 12).Value;

        // Act
        var tooYoungResult = service.ValidateCourseAge(7, course);
        var tooOldResult = service.ValidateCourseAge(13, course);
        var validResult = service.ValidateCourseAge(10, course);

        // Assert
        Assert.True(tooYoungResult.IsFailure);
        Assert.Equal("enrollment.course_age_too_young", tooYoungResult.Error.Code);

        Assert.True(tooOldResult.IsFailure);
        Assert.Equal("enrollment.course_age_too_old", tooOldResult.Error.Code);

        Assert.True(validResult.IsSuccess);
    }

    [Fact]
    public void ValidatePrerequisites_WhenMandatoryPrereqMissing_ReturnsFailure()
    {
        // Arrange
        var service = new EnrollmentService();
        var course = Course.Create(
            _tenantId,
            "انیمیشن پیشرفته دیجیتال",
            "ANIM-201",
            categoryId: null,
            description: "دوره جامع متحرک‌سازی دیجیتال").Value;

        var prereqCourseId = Guid.NewGuid();
        course.AddPrerequisite(prereqCourseId, isMandatory: true);

        // Act: Completed list does not contain prereqCourseId
        var missingPrereqResult = service.ValidatePrerequisites(course, new[] { Guid.NewGuid() });
        var satisfiedPrereqResult = service.ValidatePrerequisites(course, new[] { prereqCourseId });

        // Assert
        Assert.True(missingPrereqResult.IsFailure);
        Assert.Equal("enrollment.missing_prerequisite", missingPrereqResult.Error.Code);

        Assert.True(satisfiedPrereqResult.IsSuccess);
    }

    [Fact]
    public void CheckStudentScheduleConflict_WhenTimeOverlaps_DetectsStudentConflict()
    {
        // Arrange
        var detector = new ScheduleConflictDetector();
        var classGroupId = Guid.NewGuid();
        var now = DateTime.UtcNow;

        var existingSession = ClassSession.Create(
            _tenantId,
            classGroupId,
            sessionNumber: 1,
            startUtc: now.AddHours(2),
            endUtc: now.AddHours(4),
            teacherPersonId: Guid.NewGuid()).Value;

        var existingSessions = new List<ClassSession> { existingSession };

        // Act 1: Overlapping time (starts 3 hours from now -> inside 2 to 4)
        var conflictResult = detector.CheckStudentScheduleConflict(
            now.AddHours(3),
            now.AddHours(5),
            existingSessions);

        // Act 2: Non-overlapping time (starts 5 hours from now)
        var noConflictResult = detector.CheckStudentScheduleConflict(
            now.AddHours(5),
            now.AddHours(7),
            existingSessions);

        // Assert
        Assert.True(conflictResult.HasConflict);
        Assert.Equal("StudentConflict", conflictResult.ConflictType);

        Assert.False(noConflictResult.HasConflict);
    }

    [Fact]
    public void GenerateInstallmentPlan_AccuratelyDistributesRialsWithoutRoundingLoss()
    {
        // Arrange
        var service = new EnrollmentService();
        var totalTuition = Money.FromRials(10_000_001);
        var firstDueDate = DateTime.UtcNow.AddDays(7);

        // Act
        var planResult = service.GenerateInstallmentPlan(totalTuition, 3, firstDueDate, intervalDays: 30);

        // Assert
        Assert.True(planResult.IsSuccess);
        var installments = planResult.Value;
        Assert.Equal(3, installments.Count);

        // Sum of all installments must exactly match totalTuition in Rials (Rule #2 & #8)
        var sumRials = installments.Sum(i => i.Amount.Rials);
        Assert.Equal(totalTuition.Rials, sumRials);

        // First installment gets the remainder
        Assert.Equal(3_333_335, installments[0].Amount.Rials);
        Assert.Equal(3_333_333, installments[1].Amount.Rials);
        Assert.Equal(3_333_333, installments[2].Amount.Rials);

        // Due dates spaced 30 days apart
        Assert.Equal(firstDueDate, installments[0].DueDateUtc);
        Assert.Equal(firstDueDate.AddDays(30), installments[1].DueDateUtc);
        Assert.Equal(firstDueDate.AddDays(60), installments[2].DueDateUtc);
    }

    [Fact]
    public void DigitalEnrollmentContract_Sha256SealAndSignWorkflow_GuaranteesIntegrity()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var contract = DigitalEnrollmentContract.CreateComprehensiveRegistration(
            _tenantId,
            studentId,
            courseId,
            studentFullName: "آرتین بهتویی",
            fatherName: "علیرضا بهتویی",
            studentNationalCode: "0077993047",
            studentBirthDateJalali: "1394/05/12",
            homeAddress: "تهران، خیابان ولیعصر",
            landlinePhone: "02188776655",
            mobilePhone: "09121234567",
            referralSources: "اینستاگرام",
            motivation: "علاقه‌مند به نقاشی دیجیتال",
            healthAndAllergies: "ندارد",
            livingSituation: "با والدین",
            livingSituationDetails: "",
            className: "نقاشی دیجیتال نوجوانان",
            teacherName: "استاد رحیمی",
            scheduleDays: "دوشنبه‌ها",
            scheduleHours: "۱۶:۰۰ تا ۱۸:۰۰",
            tuitionFeeRials: 30_000_000,
            discountRials: 5_000_000,
            finalPayableRials: 25_000_000,
            paymentMethod: "pos",
            paymentRefNumber: "REF-998877",
            parentName: "علیرضا بهتویی",
            parentNationalCode: "0077993047",
            parentSignatureBase64: null,
            studentSignatureBase64: null,
            staffSignatureBase64: null,
            rulesAccepted: true,
            conductAccepted: true);

        // Assert initial state
        Assert.False(contract.IsSigned);
        Assert.NotNull(contract.Sha256IntegrityHash);
        Assert.NotEmpty(contract.Sha256IntegrityHash);

        var initialHash = contract.Sha256IntegrityHash;

        // Act: Sign contract
        var signatureData = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==";
        var signResult = contract.SignContract(signatureData, "0077993047");

        // Assert signed state
        Assert.True(signResult.IsSuccess);
        Assert.True(contract.IsSigned);
        Assert.NotNull(contract.SignedAtUtc);
        Assert.NotEqual(initialHash, contract.Sha256IntegrityHash);
    }
}
