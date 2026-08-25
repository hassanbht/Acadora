using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase5EnrollmentTests
{
    [Fact]
    public void PlacementTest_CreateAndComplete_ValidatesScoresAndStatus()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var assessorTeacherId = Guid.NewGuid();
        var recommendedLevelId = Guid.NewGuid();

        // 1. Create Placement Test with Fee (150,000 Tomans)
        var fee = Money.FromTomans(150_000);
        var testResult = PlacementTest.Create(
            tenantId,
            studentId,
            courseId,
            assessorTeacherId,
            testDateUtc: DateTime.UtcNow.AddDays(2),
            fee: fee);

        Assert.True(testResult.IsSuccess);
        var test = testResult.Value;
        Assert.Equal(PlacementTestStatus.Scheduled, test.Status);
        Assert.Equal(1_500_000, test.Fee.Rials);

        // 2. Invalid Score (> 100 -> Must Fail)
        var invalidScore = test.Complete(recommendedLevelId, 105, "نمره نامعتبر");
        Assert.True(invalidScore.IsFailure);
        Assert.Equal("placement.invalid_score", invalidScore.Error.Code);

        // 3. Complete Test with Score 85
        var completeResult = test.Complete(recommendedLevelId, 85.5m, "تسلط عالی بر مبانی طراحی فیگور، توصیه به سطح متوسطه");
        Assert.True(completeResult.IsSuccess);
        Assert.Equal(PlacementTestStatus.Completed, test.Status);
        Assert.Equal(85.5m, test.Score);
        Assert.Equal(recommendedLevelId, test.RecommendedCourseLevelId);
    }

    [Fact]
    public void EnrollmentService_ValidatesAgeAndPrerequisites()
    {
        var service = new EnrollmentService();
        var tenantId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var level = CourseLevel.Create(
            tenantId, courseId, "سطح پیشرفته نوجوانان", "ADV-TEEN", 1, 12,
            tuition: Money.FromTomans(2_000_000),
            minAge: 12,
            maxAge: 16).Value;

        // 1. Age too young (10 years old -> Must Fail)
        var youngValidation = service.ValidateStudentAge(10, level);
        Assert.True(youngValidation.IsFailure);
        Assert.Equal("enrollment.age_too_young", youngValidation.Error.Code);

        // 2. Age too old (18 years old -> Must Fail)
        var oldValidation = service.ValidateStudentAge(18, level);
        Assert.True(oldValidation.IsFailure);
        Assert.Equal("enrollment.age_too_old", oldValidation.Error.Code);

        // 3. Valid Age (14 years old -> Success)
        var validAge = service.ValidateStudentAge(14, level);
        Assert.True(validAge.IsSuccess);

        // 4. Prerequisites Check
        var course = Course.Create(tenantId, "انیمیشن سه بعدی پیشرفته", "ANI-3D-ADV").Value;
        var prereqCourseId = Guid.NewGuid();
        course.AddPrerequisite(prereqCourseId, isMandatory: true);

        // Missing prerequisite -> Must Fail
        var missingPrereq = service.ValidatePrerequisites(course, [Guid.NewGuid()]);
        Assert.True(missingPrereq.IsFailure);
        Assert.Equal("enrollment.missing_prerequisite", missingPrereq.Error.Code);

        // Passed prerequisite -> Success
        var passedPrereq = service.ValidatePrerequisites(course, [prereqCourseId]);
        Assert.True(passedPrereq.IsSuccess);
    }

    [Fact]
    public void EnrollmentService_CapacityEnforcement_AutoWaitlistsAndPromotes()
    {
        var service = new EnrollmentService();
        var tenantId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var levelId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var student1 = Guid.NewGuid();
        var student2 = Guid.NewGuid();

        var course = Course.Create(tenantId, "طراحی مقدماتی", "DRW-101").Value;
        var level = course.AddLevel("سطح ۱", "L1", 1, 10, Money.FromTomans(1_000_000), minAge: 7, maxAge: 20).Value;

        var classGroup = ClassGroup.Create(
            tenantId, branchId, levelId, teacherId,
            "کلاس طراحی", "CLS-01", minCapacity: 2, maxCapacity: 5,
            startDateUtc: DateTime.UtcNow).Value;

        // Scenario 1: Class has available seats (3 confirmed out of 5 capacity)
        var normalEnrollment = service.ProcessEnrollment(
            tenantId, student1, studentAgeYears: 15, course, level, classGroup,
            currentConfirmedCount: 3, currentWaitlistCount: 0,
            type: EnrollmentType.FullCourse);

        Assert.True(normalEnrollment.IsSuccess);
        Assert.False(normalEnrollment.Value.IsWaitlisted);
        Assert.Null(normalEnrollment.Value.WaitlistPosition);
        Assert.Equal(EnrollmentStatus.PendingPayment, normalEnrollment.Value.Enrollment.Status);

        // Confirm enrollment
        normalEnrollment.Value.Enrollment.Confirm();
        Assert.Equal(EnrollmentStatus.Confirmed, normalEnrollment.Value.Enrollment.Status);

        // Scenario 2: Class is full (5 confirmed out of 5 capacity) -> Auto-Waitlist
        var waitlistedEnrollment = service.ProcessEnrollment(
            tenantId, student2, studentAgeYears: 15, course, level, classGroup,
            currentConfirmedCount: 5, currentWaitlistCount: 2,
            type: EnrollmentType.FullCourse);

        Assert.True(waitlistedEnrollment.IsSuccess);
        Assert.True(waitlistedEnrollment.Value.IsWaitlisted);
        Assert.Equal(3, waitlistedEnrollment.Value.WaitlistPosition); // Position 3 in queue
        Assert.Equal(EnrollmentStatus.Waitlisted, waitlistedEnrollment.Value.Enrollment.Status);

        // Promote waitlisted student
        var promoteResult = waitlistedEnrollment.Value.Enrollment.PromoteFromWaitlist();
        Assert.True(promoteResult.IsSuccess);
        Assert.Equal(EnrollmentStatus.PendingPayment, waitlistedEnrollment.Value.Enrollment.Status);
        Assert.Null(waitlistedEnrollment.Value.Enrollment.WaitlistPosition);
    }

    [Fact]
    public void ClassTransfer_And_DropRefundCalculation_EnforcesFinancialRules()
    {
        var service = new EnrollmentService();
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var class1 = Guid.NewGuid();
        var class2 = Guid.NewGuid();

        // 1. Enrollment with 2,000,000 Tomans tuition (20M Rials)
        var enrollment = Enrollment.Create(
            tenantId,
            studentId,
            class1,
            EnrollmentType.FullCourse,
            finalTuition: Money.FromTomans(2_000_000),
            totalSessions: 10).Value;

        enrollment.Confirm();

        // 2. Class Transfer to a higher-priced class (Tuition difference: +500,000 Tomans)
        var tuitionDiff = Money.FromTomans(500_000);
        var transferResult = ClassTransfer.Create(
            tenantId,
            enrollment.Id,
            studentId,
            fromClassGroupId: class1,
            toClassGroupId: class2,
            sessionsAttended: 2,
            tuitionDifference: tuitionDiff,
            reason: "انتقال به تایم بعدازظهر");

        Assert.True(transferResult.IsSuccess);
        var transfer = transferResult.Value;
        Assert.Equal(5_000_000, transfer.TuitionDifference.Rials);
        Assert.Equal(2, transfer.SessionsAttendedCount);

        enrollment.MarkTransferred();
        Assert.Equal(EnrollmentStatus.Transferred, enrollment.Status);

        // 3. Drop and Refund Calculation (Before class start: 100% refund)
        var newEnrollment = Enrollment.Create(
            tenantId, studentId, class2, EnrollmentType.FullCourse,
            finalTuition: Money.FromTomans(2_000_000), totalSessions: 10).Value;

        var fullRefund = service.CalculateDropRefund(newEnrollment, totalSessions: 10, sessionsAttended: 0, isClassStarted: false);
        Assert.Equal(20_000_000, fullRefund.RefundAmount.Rials);
        Assert.Equal(0, fullRefund.DeductedAmount.Rials);

        // 4. Drop after attending 3 out of 10 sessions (Deduction = 3 * 200k = 600k Tomans, Refund = 1.4M Tomans)
        var partialRefund = service.CalculateDropRefund(newEnrollment, totalSessions: 10, sessionsAttended: 3, isClassStarted: true);
        Assert.Equal(6_000_000, partialRefund.DeductedAmount.Rials); // 600k Tomans
        Assert.Equal(14_000_000, partialRefund.RefundAmount.Rials);   // 1.4M Tomans

        newEnrollment.Drop("مهاجرت به شهر دیگر", DateTime.UtcNow);
        Assert.Equal(EnrollmentStatus.Dropped, newEnrollment.Status);
        Assert.Equal("مهاجرت به شهر دیگر", newEnrollment.DropReason);
    }
}
