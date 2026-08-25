using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record EnrollmentProcessResult(
    Enrollment Enrollment,
    bool IsWaitlisted,
    int? WaitlistPosition,
    string Message);

public sealed record DropRefundCalculation(
    Money OriginalPaidAmount,
    int SessionsAttended,
    int TotalSessions,
    Money DeductedAmount,
    Money RefundAmount,
    string PolicyApplied);

public sealed class EnrollmentService
{
    public Result ValidateStudentAge(int studentAgeYears, CourseLevel level)
    {
        if (studentAgeYears < level.MinAgeYears)
        {
            return Error.Validation(
                "enrollment.age_too_young",
                $"سن هنرجو ({studentAgeYears} سال) کمتر از حداقل سن مجاز این سطح ({level.MinAgeYears} سال) است.");
        }

        if (studentAgeYears > level.MaxAgeYears)
        {
            return Error.Validation(
                "enrollment.age_too_old",
                $"سن هنرجو ({studentAgeYears} سال) بیشتر از حداکثر سن مجاز این سطح ({level.MaxAgeYears} سال) است.");
        }

        return Result.Success();
    }

    public Result ValidatePrerequisites(Course course, IEnumerable<Guid> completedCourseIds)
    {
        var completedSet = completedCourseIds.ToHashSet();

        foreach (var prereq in course.Prerequisites.Where(p => p.IsMandatory))
        {
            if (!completedSet.Contains(prereq.PrerequisiteCourseId))
            {
                return Error.Validation(
                    "enrollment.missing_prerequisite",
                    "هنرجو پیش‌نیازهای اجباری این دوره آموزشی را تکمیل نکرده است.");
            }
        }

        return Result.Success();
    }

    public Result<EnrollmentProcessResult> ProcessEnrollment(
        Guid tenantId,
        Guid studentPersonId,
        int studentAgeYears,
        Course course,
        CourseLevel level,
        ClassGroup classGroup,
        int currentConfirmedCount,
        int currentWaitlistCount,
        EnrollmentType type,
        Money? customTuition = null,
        Money? discount = null,
        Guid? packageId = null)
    {
        // 1. Validate Age
        var ageValidation = ValidateStudentAge(studentAgeYears, level);
        if (ageValidation.IsFailure)
            return ageValidation.Error;

        // 2. Determine capacity and waitlist
        var isFull = currentConfirmedCount >= classGroup.MaxCapacity;
        var isWaitlisted = isFull;
        var waitlistPosition = isWaitlisted ? currentWaitlistCount + 1 : (int?)null;

        var tuition = customTuition ?? level.Tuition;
        var finalTuition = (discount != null && discount.Value.Rials > 0) ? (tuition - discount.Value) : tuition;

        var enrollmentResult = Enrollment.Create(
            tenantId,
            studentPersonId,
            classGroup.Id,
            type,
            finalTuition,
            classGroup.TotalPlannedSessions,
            discount,
            packageId,
            isWaitlisted,
            waitlistPosition);

        if (enrollmentResult.IsFailure)
            return enrollmentResult.Error;

        var message = isWaitlisted
            ? $"ظرفیت کلاس تکمیل است. هنرجو در نوبت {waitlistPosition} لیست انتظار قرار گرفت."
            : "ثبت‌نام اولیه با موفقیت ثبت شد و در انتظار پرداخت است.";

        return new EnrollmentProcessResult(enrollmentResult.Value, isWaitlisted, waitlistPosition, message);
    }

    public DropRefundCalculation CalculateDropRefund(
        Enrollment enrollment,
        int totalSessions,
        int sessionsAttended,
        bool isClassStarted)
    {
        if (totalSessions <= 0)
            totalSessions = 1;

        if (!isClassStarted || sessionsAttended == 0)
        {
            return new DropRefundCalculation(
                OriginalPaidAmount: enrollment.FinalTuitionAmount,
                SessionsAttended: 0,
                TotalSessions: totalSessions,
                DeductedAmount: Money.Zero,
                RefundAmount: enrollment.FinalTuitionAmount,
                PolicyApplied: "استرداد ۱۰۰٪ شهریه (قبل از شروع کلاس/بدون حضور)");
        }

        var perSessionCostRials = enrollment.FinalTuitionAmount.Rials / totalSessions;
        var deductedRials = Math.Min(perSessionCostRials * sessionsAttended, enrollment.FinalTuitionAmount.Rials);
        var refundRials = Math.Max(0, enrollment.FinalTuitionAmount.Rials - deductedRials);

        return new DropRefundCalculation(
            OriginalPaidAmount: enrollment.FinalTuitionAmount,
            SessionsAttended: sessionsAttended,
            TotalSessions: totalSessions,
            DeductedAmount: Money.FromRials(deductedRials),
            RefundAmount: Money.FromRials(refundRials),
            PolicyApplied: $"کسر هزینه {sessionsAttended} جلسه برگزارشده و استرداد الباقی");
    }
}
