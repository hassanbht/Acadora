using System.Security.Claims;
using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

/// <summary>
/// Phase 4 (P2/P3) — read models for the Enrollment Detail screen and the "current enrollments" section of the student
/// profile (staff, student, guardian). Everything is derived from Enrollment → Registration → Invoice and the class
/// catalog; nothing is duplicated onto the student record. Scope: <see cref="IAccessScope.EnrollmentIds"/> (branch
/// staff see their branches' enrollments, teachers their classes, families their own/linked children). The financial
/// summary is included only for callers with financial access (finance staff, the student, a guardian with financial
/// access) — never for teachers.
/// </summary>
public static class EnrollmentViewEndpoints
{
    private static readonly EnrollmentStatus[] Active = [EnrollmentStatus.PendingPayment, EnrollmentStatus.Confirmed];

    public static void MapEnrollmentViewEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/v1/enrollment-views").WithTags("Enrollment views (Phase 4)").RequireAuthorization();

        group.MapGet("/{enrollmentId:guid}", async (Guid enrollmentId, IAccessScope scope, ClaimsPrincipal user, AppDbContext db, IClock clock) =>
        {
            if (!await scope.CanAccessEnrollmentAsync(db, enrollmentId))
                return Results.Json(new { error = "enrollment.not_found", message = "ثبت‌نام قطعی یافت نشد" }, statusCode: 404);
            var views = await BuildAsync(db, scope, user, db.Enrollments.AsNoTracking().Where(e => e.Id == enrollmentId), clock.UtcNow);
            return views.Count == 0
                ? Results.Json(new { error = "enrollment.not_found", message = "ثبت‌نام قطعی یافت نشد" }, statusCode: 404)
                : Results.Ok(views[0]);
        }).DeclaresDataScope("IAccessScope.EnrollmentIds");

        group.MapGet("/students/{studentId:guid}", async (Guid studentId, bool? includeInactive, IAccessScope scope, ClaimsPrincipal user, AppDbContext db, IClock clock) =>
        {
            if (!await scope.CanAccessStudentAsync(db, studentId))
                return Results.Json(new { error = "student.not_found", message = "هنرجو یافت نشد" }, statusCode: 404);
            var query = db.Enrollments.AsNoTracking().Where(e => e.StudentPersonId == studentId);
            var visible = scope.EnrollmentIds(db);
            if (visible != null) query = query.Where(e => visible.Contains(e.Id));
            if (includeInactive != true) query = query.Where(e => Active.Contains(e.Status));
            return Results.Ok(await BuildAsync(db, scope, user, query.OrderByDescending(e => e.EnrolledAtUtc).Take(50), clock.UtcNow));
        }).DeclaresDataScope("IAccessScope.EnrollmentIds");
    }

    /// <summary>Batch read model (fixed number of queries regardless of the number of enrollments).</summary>
    public static async Task<List<object>> BuildAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IQueryable<Enrollment> enrollments, DateTime utcNow)
    {
        var rows = await enrollments.ToListAsync();
        if (rows.Count == 0) return new List<object>();
        var classIds = rows.Select(e => e.ClassGroupId).Distinct().ToList();
        var classes = await db.ClassGroups.AsNoTracking().Where(c => classIds.Contains(c.Id)).ToDictionaryAsync(c => c.Id);
        var levelIds = classes.Values.Select(c => c.CourseLevelId).Distinct().ToList();
        var levels = await db.CourseLevels.AsNoTracking().Where(l => levelIds.Contains(l.Id)).ToDictionaryAsync(l => l.Id);
        var courseIds = levels.Values.Select(l => l.CourseId).Distinct().ToList();
        var courses = await db.Courses.AsNoTracking().Where(c => courseIds.Contains(c.Id)).ToDictionaryAsync(c => c.Id);
        var branchIds = classes.Values.Select(c => c.BranchId).Distinct().ToList();
        var branches = await db.Branches.AsNoTracking().Where(b => branchIds.Contains(b.Id)).ToDictionaryAsync(b => b.Id, b => b.Name);
        var teacherIds = classes.Values.Select(c => c.TeacherPersonId).Distinct().ToList();
        var studentIds = rows.Select(e => e.StudentPersonId).Distinct().ToList();
        var personIds = teacherIds.Concat(studentIds).Distinct().ToList();
        var people = await db.Persons.AsNoTracking().Where(p => personIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id, p => p.FirstName + " " + p.LastName);
        var numbers = await db.StudentProfiles.AsNoTracking().Where(s => studentIds.Contains(s.PersonId)).ToDictionaryAsync(s => s.PersonId, s => s.StudentNumber);
        var schedules = (await db.ClassSchedulePatterns.AsNoTracking().Where(s => classIds.Contains(s.ClassGroupId)).ToListAsync())
            .GroupBy(s => s.ClassGroupId).ToDictionary(g => g.Key, g => g.Select(s => new
            {
                dayOfWeek = s.DayOfWeek.ToString(), startTime = s.StartTime.ToString(@"hh\:mm"), endTime = s.EndTime.ToString(@"hh\:mm")
            }).ToList());
        var attendance = (await (from a in db.AttendanceRecords.AsNoTracking()
                                 join s in db.ClassSessions.AsNoTracking() on a.ClassSessionId equals s.Id
                                 where classIds.Contains(s.ClassGroupId) && studentIds.Contains(a.StudentPersonId)
                                 select new { s.ClassGroupId, a.StudentPersonId, a.Status }).ToListAsync())
            .GroupBy(x => (x.ClassGroupId, x.StudentPersonId))
            .ToDictionary(g => g.Key, g => new
            {
                total = g.Count(),
                present = g.Count(x => x.Status == AttendanceStatus.Present),
                late = g.Count(x => x.Status == AttendanceStatus.Late),
                absent = g.Count(x => x.Status == AttendanceStatus.Absent),
                excused = g.Count(x => x.Status == AttendanceStatus.Excused)
            });
        var sessionTotals = (await db.ClassSessions.AsNoTracking().Where(s => classIds.Contains(s.ClassGroupId))
            .GroupBy(s => s.ClassGroupId).Select(g => new { g.Key, count = g.Count(), held = g.Count(s => s.ScheduledStartUtc <= utcNow) }).ToListAsync())
            .ToDictionary(x => x.Key);
        var registrationIds = rows.Where(e => e.RegistrationId.HasValue).Select(e => e.RegistrationId!.Value).ToList();
        var registrations = await db.Registrations.AsNoTracking().Where(r => registrationIds.Contains(r.Id)).ToDictionaryAsync(r => r.Id);
        var invoices = await db.Invoices.AsNoTracking().Where(i => i.RegistrationId != null && registrationIds.Contains(i.RegistrationId.Value)).ToDictionaryAsync(i => i.RegistrationId!.Value);

        var financialStudents = await FinancialStudentsAsync(db, scope, user, studentIds);
        return rows.Select(e =>
        {
            classes.TryGetValue(e.ClassGroupId, out var cls);
            var level = cls != null && levels.TryGetValue(cls.CourseLevelId, out var l) ? l : null;
            var course = level != null && courses.TryGetValue(level.CourseId, out var c) ? c : null;
            var reg = e.RegistrationId.HasValue && registrations.TryGetValue(e.RegistrationId.Value, out var r) ? r : null;
            var invoice = e.RegistrationId.HasValue && invoices.TryGetValue(e.RegistrationId.Value, out var i) ? i : null;
            attendance.TryGetValue((e.ClassGroupId, e.StudentPersonId), out var att);
            sessionTotals.TryGetValue(e.ClassGroupId, out var sessions);
            var showFinance = financialStudents.Contains(e.StudentPersonId);
            return (object)new
            {
                id = e.Id,
                status = e.Status.ToString(),
                enrolledAtUtc = e.EnrolledAtUtc,
                student = new { id = e.StudentPersonId, fullName = people.GetValueOrDefault(e.StudentPersonId), studentNumber = numbers.GetValueOrDefault(e.StudentPersonId) },
                course = course == null ? null : new { id = course.Id, title = course.Title },
                level = level == null ? null : new { id = level.Id, title = level.Title },
                offeringId = cls?.CourseOfferingId,
                @class = cls == null ? null : new { id = cls.Id, title = cls.Title, status = cls.Status.ToString(), startDateUtc = cls.StartDateUtc, endDateUtc = cls.EndDateUtc },
                branch = cls == null ? null : new { id = cls.BranchId, name = branches.GetValueOrDefault(cls.BranchId) },
                teacher = cls == null ? null : new { id = cls.TeacherPersonId, fullName = people.GetValueOrDefault(cls.TeacherPersonId) },
                schedule = schedules.GetValueOrDefault(e.ClassGroupId) ?? [],
                startDateUtc = cls?.StartDateUtc,
                attendance = new
                {
                    recorded = att?.total ?? 0, present = att?.present ?? 0, late = att?.late ?? 0, absent = att?.absent ?? 0, excused = att?.excused ?? 0,
                    plannedSessions = sessions?.count ?? cls?.TotalPlannedSessions ?? 0, heldSessions = sessions?.held ?? 0
                },
                registration = reg == null ? null : new { id = reg.Id, registrationNumber = reg.ApplicationNumber, status = reg.Status.ToString() },
                financial = !showFinance ? null : invoice == null
                    ? new { visible = true, invoiceId = (Guid?)null, invoiceNumber = (string?)null, status = reg?.FinalAmount.Rials == 0 ? "NotRequired" : "NoInvoice",
                            totalRials = reg?.FinalAmount.Rials ?? e.FinalTuitionAmount.Rials, paidRials = 0L, refundedRials = 0L, remainingRials = 0L }
                    : new { visible = true, invoiceId = (Guid?)invoice.Id, invoiceNumber = (string?)invoice.InvoiceNumber, status = invoice.Status.ToString(),
                            totalRials = invoice.TotalAmount.Rials, paidRials = invoice.PaidAmount.Rials, refundedRials = invoice.RefundedAmount.Rials, remainingRials = invoice.RemainingAmount.Rials }
            };
        }).ToList();
    }

    /// <summary>Students whose financial summary this caller may see (same rule as invoices: financial scope).</summary>
    private static async Task<HashSet<Guid>> FinancialStudentsAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, List<Guid> studentIds)
    {
        if (RegistrationWorkflow.IsStaffCaller(scope) && !RegistrationWorkflow.HasPermission(user, AppPermissions.FinanceRead)
            && !RegistrationWorkflow.HasPermission(user, AppPermissions.FinanceCollect))
            return new HashSet<Guid>();
        var allowed = scope.StudentIds(db, GuardianAccess.Financial);
        if (allowed == null) return studentIds.ToHashSet();
        return (await allowed.Where(id => studentIds.Contains(id)).ToListAsync()).ToHashSet();
    }
}
