using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Registration;

/// <summary>Everything the registration flow needs to know about one class (Course → Offering → Class).</summary>
public sealed record RegistrationClassContext(ClassGroup Class, CourseLevel Level, Course Course, CourseOffering? Offering, Term? Term, Branch Branch)
{
    // Price source (docs/registration-domain-decision.md §Pricing): the offering if the class belongs to one,
    // otherwise the level tuition. There is no hardcoded fallback price any more.
    public Money BasePrice => Offering?.BasePrice ?? Level.Tuition;
    public Money RegistrationFee => Offering?.RegistrationFee ?? Money.Zero;
    public Money MaterialFee => Offering?.MaterialFee ?? Money.Zero;
    public int Capacity => Class.MaxCapacity;
    public int TotalSessions => Class.TotalPlannedSessions > 0 ? Class.TotalPlannedSessions : Math.Max(1, Level.SessionsCount);
}

public sealed record EligibilityIssue(string Code, string Message, int Status);

public sealed record EligibilityReport(RegistrationClassContext Context, IReadOnlyList<EligibilityIssue> Issues, int SeatsTaken, Guid? PlacementTestId)
{
    public int Capacity => Context.Capacity;
    public bool IsFull => SeatsTaken >= Capacity;
    public int AvailableSeats => Math.Max(0, Capacity - SeatsTaken);
    public bool IsEligible => Issues.Count == 0;
}

/// <summary>Facts about the student being registered (an existing person or the new-student input).</summary>
public sealed record RegistrationStudentFacts(Guid? PersonId, DateTime? BirthDateUtc, bool GuardianProvidedInRequest);

/// <summary>
/// Phase 3 — server-side eligibility (the UI only mirrors it). Checked for every channel (staff, student, guardian):
/// class/course/level/offering/branch active, registration window (term + offering/class end), online registration
/// flag for self-service, age (course and level ranges), minor → guardian, prerequisites, placement result, student
/// status, duplicate active enrollment / open registration, and capacity (seat count; the definitive check runs under
/// the class row lock in <see cref="RegistrationWorkflow"/>).
/// </summary>
public static class RegistrationEligibility
{
    public const int AdultAgeYears = 18;

    public static async Task<RegistrationResult<RegistrationClassContext>> LoadClassAsync(AppDbContext db, Guid classGroupId, CancellationToken ct = default)
    {
        var cls = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == classGroupId, ct);
        if (cls == null)
            return new RegistrationError("registration.class_not_found", "کلاس یافت نشد", 404);
        var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == cls.CourseLevelId, ct);
        var course = level == null ? null : await db.Courses.FirstOrDefaultAsync(c => c.Id == level.CourseId, ct);
        var branch = await db.Branches.FirstOrDefaultAsync(b => b.Id == cls.BranchId, ct);
        if (level == null || course == null || branch == null)
            return new RegistrationError("registration.catalog_inconsistent", "اطلاعات دوره یا شعبه این کلاس ناقص است", 422);

        CourseOffering? offering = null;
        Term? term = null;
        if (cls.CourseOfferingId.HasValue)
        {
            offering = await db.CourseOfferings.FirstOrDefaultAsync(o => o.Id == cls.CourseOfferingId.Value, ct);
            if (offering == null || offering.CourseId != course.Id || offering.BranchId != cls.BranchId)
                return new RegistrationError("registration.catalog_inconsistent", "ارائه دوره این کلاس با دوره یا شعبه آن هم‌خوانی ندارد", 422);
            if (offering.AcademicTermId.HasValue)
                term = await db.Terms.FirstOrDefaultAsync(t => t.Id == offering.AcademicTermId.Value, ct);
        }
        return new RegistrationClassContext(cls, level, course, offering, term, branch);
    }

    /// <summary>
    /// Seats taken in a class (capacity single source = ClassGroup.MaxCapacity): live enrollments + registrations that
    /// hold a seat without an enrollment yet (PendingApproval / PendingPayment) + unexpired waitlist seat offers.
    /// </summary>
    public static async Task<int> SeatsTakenAsync(AppDbContext db, Guid classGroupId, DateTime utcNow, CancellationToken ct = default)
    {
        var enrolled = await db.Enrollments.CountAsync(e => e.ClassGroupId == classGroupId
            && (e.Status == EnrollmentStatus.PendingPayment || e.Status == EnrollmentStatus.Confirmed), ct);
        var holding = await db.Registrations.CountAsync(r => r.ClassGroupId == classGroupId && r.EnrollmentId == null
            && (r.Status == RegistrationApplicationStatus.PendingApproval || r.Status == RegistrationApplicationStatus.PendingPayment), ct);
        var offered = await db.CourseWaitlistEntries.CountAsync(w => w.ClassGroupId == classGroupId
            && w.Status == WaitlistStatus.OfferedSeat && w.SeatOfferExpiryUtc != null && w.SeatOfferExpiryUtc > utcNow, ct);
        return enrolled + holding + offered;
    }

    /// <summary>
    /// Phase 4 (P11): batch version of <see cref="LoadClassAsync"/> for the catalog (same consistency rules; classes with
    /// an inconsistent catalog are left out, exactly as the per-class load skipped them). Fixed number of queries.
    /// </summary>
    public static async Task<Dictionary<Guid, RegistrationClassContext>> LoadClassesAsync(AppDbContext db, IReadOnlyCollection<ClassGroup> classes, CancellationToken ct = default)
    {
        var levelIds = classes.Select(c => c.CourseLevelId).Distinct().ToList();
        var levels = await db.CourseLevels.AsNoTracking().Where(l => levelIds.Contains(l.Id)).ToDictionaryAsync(l => l.Id, ct);
        var courseIds = levels.Values.Select(l => l.CourseId).Distinct().ToList();
        var courses = await db.Courses.AsNoTracking().Where(c => courseIds.Contains(c.Id)).ToDictionaryAsync(c => c.Id, ct);
        var branchIds = classes.Select(c => c.BranchId).Distinct().ToList();
        var branches = await db.Branches.AsNoTracking().Where(b => branchIds.Contains(b.Id)).ToDictionaryAsync(b => b.Id, ct);
        var offeringIds = classes.Where(c => c.CourseOfferingId.HasValue).Select(c => c.CourseOfferingId!.Value).Distinct().ToList();
        var offerings = await db.CourseOfferings.AsNoTracking().Where(o => offeringIds.Contains(o.Id)).ToDictionaryAsync(o => o.Id, ct);
        var termIds = offerings.Values.Where(o => o.AcademicTermId.HasValue).Select(o => o.AcademicTermId!.Value).Distinct().ToList();
        var terms = await db.Terms.AsNoTracking().Where(t => termIds.Contains(t.Id)).ToDictionaryAsync(t => t.Id, ct);

        var result = new Dictionary<Guid, RegistrationClassContext>();
        foreach (var cls in classes)
        {
            if (!levels.TryGetValue(cls.CourseLevelId, out var level) || !courses.TryGetValue(level.CourseId, out var course) || !branches.TryGetValue(cls.BranchId, out var branch))
                continue;
            CourseOffering? offering = null;
            Term? term = null;
            if (cls.CourseOfferingId.HasValue)
            {
                if (!offerings.TryGetValue(cls.CourseOfferingId.Value, out offering) || offering.CourseId != course.Id || offering.BranchId != cls.BranchId)
                    continue;
                if (offering.AcademicTermId.HasValue) terms.TryGetValue(offering.AcademicTermId.Value, out term);
            }
            result[cls.Id] = new RegistrationClassContext(cls, level, course, offering, term, branch);
        }
        return result;
    }

    /// <summary>Phase 4 (P11): <see cref="SeatsTakenAsync"/> for many classes in three grouped queries.</summary>
    public static async Task<Dictionary<Guid, int>> SeatsTakenBatchAsync(AppDbContext db, IReadOnlyCollection<Guid> classIds, DateTime utcNow, CancellationToken ct = default)
    {
        var enrolled = await db.Enrollments.Where(e => classIds.Contains(e.ClassGroupId)
                && (e.Status == EnrollmentStatus.PendingPayment || e.Status == EnrollmentStatus.Confirmed))
            .GroupBy(e => e.ClassGroupId).Select(g => new { g.Key, n = g.Count() }).ToListAsync(ct);
        var holding = await db.Registrations.Where(r => classIds.Contains(r.ClassGroupId) && r.EnrollmentId == null
                && (r.Status == RegistrationApplicationStatus.PendingApproval || r.Status == RegistrationApplicationStatus.PendingPayment))
            .GroupBy(r => r.ClassGroupId).Select(g => new { g.Key, n = g.Count() }).ToListAsync(ct);
        var offered = await db.CourseWaitlistEntries.Where(w => w.ClassGroupId != null && classIds.Contains(w.ClassGroupId.Value)
                && w.Status == WaitlistStatus.OfferedSeat && w.SeatOfferExpiryUtc != null && w.SeatOfferExpiryUtc > utcNow)
            .GroupBy(w => w.ClassGroupId!.Value).Select(g => new { g.Key, n = g.Count() }).ToListAsync(ct);
        var result = classIds.ToDictionary(id => id, _ => 0);
        foreach (var row in enrolled.Concat(holding).Concat(offered))
            result[row.Key] = result.GetValueOrDefault(row.Key) + row.n;
        return result;
    }

    public static int AgeInYears(DateTime birthDateUtc, DateTime utcNow)
    {
        var age = utcNow.Year - birthDateUtc.Year;
        if (utcNow.Date < birthDateUtc.Date.AddYears(age)) age--;
        return age;
    }

    public static async Task<EligibilityReport> EvaluateAsync(
        AppDbContext db,
        RegistrationClassContext ctx,
        RegistrationStudentFacts student,
        RegistrationChannel channel,
        DateTime utcNow,
        Guid? ignoreRegistrationId = null,
        CancellationToken ct = default)
    {
        var issues = new List<EligibilityIssue>();
        void Add(string code, string message, int status = 422) => issues.Add(new EligibilityIssue(code, message, status));
        var today = DateOnly.FromDateTime(utcNow);

        // Catalog state.
        if (ctx.Class.Status is ClassGroupStatus.Cancelled or ClassGroupStatus.Completed)
            Add("registration.class_inactive", "این کلاس فعال نیست (لغو یا پایان یافته)");
        if (ctx.Course.Status != CourseStatus.Active || !ctx.Level.IsActive)
            Add("registration.course_inactive", "این دوره یا سطح آن فعال نیست");
        if (ctx.Offering is { IsActive: false })
            Add("registration.offering_inactive", "این ارائه دوره فعال نیست");
        if (!ctx.Branch.IsActive)
            Add("registration.branch_inactive", "این شعبه فعال نیست");

        // Registration window.
        var closed = false;
        if (ctx.Term != null)
        {
            if (ctx.Term.Status is TermStatus.Completed or TermStatus.Closed) closed = true;
            if (ctx.Term.RegistrationStartsOn.HasValue && today < ctx.Term.RegistrationStartsOn.Value) closed = true;
            if (ctx.Term.RegistrationEndsOn.HasValue && today > ctx.Term.RegistrationEndsOn.Value) closed = true;
        }
        if (ctx.Offering?.EndDateUtc != null && ctx.Offering.EndDateUtc.Value < utcNow) closed = true;
        if (ctx.Class.EndDateUtc.HasValue && ctx.Class.EndDateUtc.Value < utcNow) closed = true;
        if (closed)
            Add("registration.period_closed", "مهلت ثبت‌نام این کلاس به پایان رسیده یا هنوز شروع نشده است");

        if (channel != RegistrationChannel.Staff && !ctx.Course.AllowOnlineRegistration)
            Add("registration.online_not_allowed", "ثبت‌نام آنلاین برای این دوره فعال نیست؛ لطفاً با پذیرش تماس بگیرید");

        // Age and guardian.
        var hasAgeRule = ctx.Course.MinAge.HasValue || ctx.Course.MaxAge.HasValue || ctx.Level.MinAgeYears > 0 || ctx.Level.MaxAgeYears < 99;
        int? age = student.BirthDateUtc.HasValue ? AgeInYears(student.BirthDateUtc.Value, utcNow) : null;
        if (hasAgeRule && age == null)
            Add("registration.birth_date_required", "این دوره محدودیت سنی دارد؛ تاریخ تولد هنرجو الزامی است");
        if (age.HasValue)
        {
            var min = Math.Max(ctx.Course.MinAge ?? 0, ctx.Level.MinAgeYears);
            var max = Math.Min(ctx.Course.MaxAge ?? 99, ctx.Level.MaxAgeYears);
            if (age.Value < min || age.Value > max)
                Add("registration.age_not_eligible", $"سن هنرجو ({age}) در بازه مجاز این دوره ({min} تا {max} سال) نیست");
            if (age.Value < AdultAgeYears && channel == RegistrationChannel.Staff && !student.GuardianProvidedInRequest)
            {
                var hasGuardian = student.PersonId.HasValue
                    && await db.GuardianStudentLinks.AnyAsync(l => l.StudentPersonId == student.PersonId.Value, ct);
                if (!hasGuardian)
                    Add("registration.guardian_required", "هنرجوی زیر ۱۸ سال باید ولی/سرپرست ثبت‌شده داشته باشد");
            }
        }

        Guid? placementTestId = null;
        if (student.PersonId.HasValue)
        {
            var studentId = student.PersonId.Value;
            var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == studentId, ct);
            if (profile is { Status: StudentStatus.Archived })
                Add("registration.student_inactive", "پرونده این هنرجو بایگانی شده است");

            // Duplicates: the same class only (same course in another class/term is legitimate).
            if (await db.Enrollments.AnyAsync(e => e.StudentPersonId == studentId && e.ClassGroupId == ctx.Class.Id
                    && (e.Status == EnrollmentStatus.PendingPayment || e.Status == EnrollmentStatus.Confirmed), ct))
                Add("registration.already_enrolled", "این هنرجو در همین کلاس ثبت‌نام قطعی دارد", 409);
            else if (await db.Registrations.AnyAsync(r => r.StudentPersonId == studentId && r.ClassGroupId == ctx.Class.Id
                    && r.Id != ignoreRegistrationId
                    && (r.Status == RegistrationApplicationStatus.Draft || r.Status == RegistrationApplicationStatus.Waitlisted
                        || r.Status == RegistrationApplicationStatus.PendingApproval || r.Status == RegistrationApplicationStatus.PendingPayment), ct))
                Add("registration.already_submitted", "برای این هنرجو و همین کلاس یک درخواست ثبت‌نام باز وجود دارد", 409);

            // Prerequisites: a completed enrollment (enrollment Completed, or its class Completed) in the prerequisite
            // course, at or above the prerequisite level when one is set.
            var mandatory = await db.CoursePrerequisites.Where(p => p.CourseId == ctx.Course.Id && p.IsMandatory).ToListAsync(ct);
            if (mandatory.Count > 0)
            {
                var history = await (from e in db.Enrollments
                                     join c in db.ClassGroups on e.ClassGroupId equals c.Id
                                     join l in db.CourseLevels on c.CourseLevelId equals l.Id
                                     where e.StudentPersonId == studentId
                                        && (e.Status == EnrollmentStatus.Completed
                                            || (e.Status == EnrollmentStatus.Confirmed && c.Status == ClassGroupStatus.Completed))
                                     select new { l.CourseId, l.LevelOrder }).ToListAsync(ct);
                var requiredLevelIds = mandatory.Where(p => p.PrerequisiteLevelId.HasValue).Select(p => p.PrerequisiteLevelId!.Value).ToList();
                var requiredOrders = await db.CourseLevels.Where(l => requiredLevelIds.Contains(l.Id)).ToDictionaryAsync(l => l.Id, l => l.LevelOrder, ct);
                foreach (var prerequisite in mandatory)
                {
                    var minOrder = prerequisite.PrerequisiteLevelId.HasValue && requiredOrders.TryGetValue(prerequisite.PrerequisiteLevelId.Value, out var o) ? o : int.MinValue;
                    if (!history.Any(h => h.CourseId == prerequisite.PrerequisiteCourseId && h.LevelOrder >= minOrder))
                    {
                        Add("registration.prerequisite_missing", "پیش‌نیاز این دوره گذرانده نشده است");
                        break;
                    }
                }
            }

            // Placement: the latest completed assessment for this course decides the level. No override exists in the
            // current policy, so a different level is rejected (docs/registration-domain-decision.md).
            if (ctx.Course.RequirePlacement)
            {
                var placement = await db.PlacementTests
                    .Where(p => p.StudentPersonId == studentId && p.CourseId == ctx.Course.Id && p.Status == PlacementTestStatus.Completed && p.RecommendedCourseLevelId != null)
                    .OrderByDescending(p => p.TestDateUtc)
                    .FirstOrDefaultAsync(ct);
                if (placement == null)
                    Add("registration.placement_required", "این دوره نیازمند تعیین سطح است و نتیجه تعیین سطح ثبت نشده است");
                else if (placement.RecommendedCourseLevelId != ctx.Level.Id)
                    Add("registration.placement_level_mismatch", "سطح این کلاس با سطح پیشنهادی تعیین سطح هنرجو یکسان نیست");
                else
                    placementTestId = placement.Id;
            }
        }
        else if (ctx.Course.RequirePlacement)
        {
            Add("registration.placement_required", "این دوره نیازمند تعیین سطح است؛ ابتدا هنرجو را ثبت و تعیین سطح کنید");
        }

        var seats = await SeatsTakenAsync(db, ctx.Class.Id, utcNow, ct);
        return new EligibilityReport(ctx, issues, seats, placementTestId);
    }
}
