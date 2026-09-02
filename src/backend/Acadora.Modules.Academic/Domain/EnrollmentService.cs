using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record GeneratedInstallmentPlanItem(
    int InstallmentNumber,
    DateTime DueDateUtc,
    Money Amount);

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

    public Result ValidateCourseAge(int studentAgeYears, Course course)
    {
        if (course.MinAge.HasValue && studentAgeYears < course.MinAge.Value)
        {
            return Error.Validation(
                "enrollment.course_age_too_young",
                $"سن هنرجو ({studentAgeYears} سال) کمتر از حداقل سن مجاز این دوره ({course.MinAge.Value} سال) است.");
        }

        if (course.MaxAge.HasValue && studentAgeYears > course.MaxAge.Value)
        {
            return Error.Validation(
                "enrollment.course_age_too_old",
                $"سن هنرجو ({studentAgeYears} سال) بیشتر از حداکثر سن مجاز این دوره ({course.MaxAge.Value} سال) است.");
        }

        return Result.Success();
    }

    public Result<List<GeneratedInstallmentPlanItem>> GenerateInstallmentPlan(
        Money totalPayable,
        int count,
        DateTime firstDueDateUtc,
        int intervalDays = 30)
    {
        if (count < 2)
            return Error.Validation("installments.count_too_low", "تعداد اقساط باید حداقل ۲ قسط باشد");
        if (count > 12)
            return Error.Validation("installments.count_too_high", "حداکثر تعداد اقساط مجاز ۱۲ قسط است");
        if (totalPayable.Rials <= 0)
            return Error.Validation("installments.zero_amount", "مبلغ قابل پرداخت باید بیشتر از صفر باشد");

        var items = new List<GeneratedInstallmentPlanItem>();
        var baseAmountRials = totalPayable.Rials / count;
        var remainderRials = totalPayable.Rials % count;

        for (int i = 1; i <= count; i++)
        {
            var installmentRials = baseAmountRials + (i == 1 ? remainderRials : 0);
            var dueDate = firstDueDateUtc.AddDays((i - 1) * intervalDays);
            items.Add(new GeneratedInstallmentPlanItem(i, dueDate, Money.FromRials(installmentRials)));
        }

        return items;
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
