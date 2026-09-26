using System.Security.Claims;
using Acadora.Api.Authorization;
using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

/// <summary>
/// Phase 3 — the single Registration API used by admin, reception, student self-service and guardians
/// (docs/registration-domain-decision.md). Catalog reads are scope-aware (branch staff see their branches; families
/// see public, online-registrable classes only — never rosters). All business rules live in
/// <see cref="RegistrationWorkflow"/>/<see cref="RegistrationEligibility"/>/<see cref="RegistrationPricing"/>.
/// </summary>
public static class RegistrationEndpoints
{
    private const int PageSizeMax = 100;

    public static void MapRegistrationEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/v1/registrations").WithTags("Registration (Phase 3)").RequireAuthorization();

        // ── Step 1: student search (staff only; scoped; minimal fields) ─────────────────────────
        group.MapGet("/students/search", async (IAccessScope scope, AppDbContext db, string? q, int? take) =>
        {
            if (!RegistrationWorkflow.IsStaffCaller(scope))
                return Results.Json(new { error = "registration.forbidden", message = "جست‌وجوی هنرجو فقط برای کارمند مجاز است" }, statusCode: 403);
            var visible = scope.StudentIds(db);
            var query = db.Persons.AsNoTracking().Where(p => p.Type == PersonType.Student);
            if (visible != null) query = query.Where(p => visible.Contains(p.Id));
            var term = PersianTextNormalizer.Normalize(q ?? string.Empty).Trim();
            var digits = PersianTextNormalizer.ToEnglishDigits(term);
            if (term.Length > 0)
            {
                // Name (Persian-normalized), national code (partial) or an exact mobile number.
                var phone = PhoneNumber.Create(digits);
                if (phone.IsSuccess)
                {
                    var mobile = phone.Value;
                    query = query.Where(p => p.MobilePhone == mobile);
                }
                else
                {
                    query = query.Where(p => (p.FirstName + " " + p.LastName).Contains(term)
                        || (p.NationalCode != null && p.NationalCode.Contains(digits)));
                }
            }
            var rows = await query.OrderBy(p => p.LastName).ThenBy(p => p.FirstName).Take(Math.Clamp(take ?? 20, 1, 50))
                .Select(p => new { p.Id, p.FirstName, p.LastName, p.NationalCode, p.MobilePhone, p.BirthDateUtc }).ToListAsync();
            return Results.Ok(rows.Select(p => new
            {
                personId = p.Id,
                fullName = $"{p.FirstName} {p.LastName}",
                nationalCodeLast4 = p.NationalCode is { Length: >= 4 } nc ? nc[^4..] : null,
                mobileLast4 = p.MobilePhone?.Value is { Length: >= 4 } m ? m[^4..] : null,
                birthDateUtc = p.BirthDateUtc
            }));
        }).RequireCapability(AppPermissions.StudentsCreate).DeclaresDataScope("IAccessScope.StudentIds");

        // ── Step 2: branch → department → course/level → offering (only valid options) ─────────
        group.MapGet("/catalog/branches", async (IAccessScope scope, AppDbContext db) =>
        {
            var branches = db.Branches.AsNoTracking().Where(b => b.IsActive);
            if (scope.IsBranchScoped) { var ids = scope.BranchIds.ToList(); branches = branches.Where(b => ids.Contains(b.Id)); }
            else if (!scope.IsAcademyWide && !scope.IsStudent && !scope.IsGuardian) return Forbidden();
            return Results.Ok(await branches.OrderBy(b => b.Name).Select(b => new { id = b.Id, name = b.Name }).ToListAsync());
        }).DeclaresDataScope("IAccessScope.BranchIds");

        group.MapGet("/catalog/courses", async (IAccessScope scope, AppDbContext db, Guid? branchId, Guid? departmentId) =>
        {
            var classes = VisibleClasses(scope, db, branchId);
            if (classes == null) return Forbidden();
            var levelIds = classes.Select(c => c.CourseLevelId);
            var levels = await db.CourseLevels.AsNoTracking().Where(l => l.IsActive && levelIds.Contains(l.Id)).ToListAsync();
            var courseIds = levels.Select(l => l.CourseId).Distinct().ToList();
            var coursesQuery = db.Courses.AsNoTracking().Where(c => courseIds.Contains(c.Id) && c.Status == CourseStatus.Active);
            if (scope.IsStudent || scope.IsGuardian) coursesQuery = coursesQuery.Where(c => c.AllowOnlineRegistration);
            if (departmentId.HasValue) coursesQuery = coursesQuery.Where(c => c.DepartmentId == departmentId.Value);
            var courses = await coursesQuery.OrderBy(c => c.Title).ToListAsync();
            var deptIds = courses.Where(c => c.DepartmentId.HasValue).Select(c => c.DepartmentId!.Value).Distinct().ToList();
            var departments = await db.Departments.AsNoTracking().Where(d => deptIds.Contains(d.Id)).ToDictionaryAsync(d => d.Id, d => d.Name);
            var offeringsQuery = db.CourseOfferings.AsNoTracking().Where(o => o.IsActive && courseIds.Contains(o.CourseId));
            if (branchId.HasValue) offeringsQuery = offeringsQuery.Where(o => o.BranchId == branchId.Value);
            if (scope.IsBranchScoped) { var ids = scope.BranchIds.ToList(); offeringsQuery = offeringsQuery.Where(o => ids.Contains(o.BranchId)); }
            var offerings = await offeringsQuery.ToListAsync();
            return Results.Ok(courses.Select(c => new
            {
                id = c.Id,
                title = c.Title,
                department = c.DepartmentId.HasValue && departments.TryGetValue(c.DepartmentId.Value, out var dn) ? new { id = c.DepartmentId, name = dn } : null,
                minAge = c.MinAge,
                maxAge = c.MaxAge,
                requirePlacement = c.RequirePlacement,
                requireApproval = c.RequireApproval,
                allowInstallment = c.AllowInstallment,
                allowDiscount = c.AllowDiscount,
                levels = levels.Where(l => l.CourseId == c.Id).OrderBy(l => l.LevelOrder).Select(l => new { id = l.Id, title = l.Title, order = l.LevelOrder }),
                offerings = offerings.Where(o => o.CourseId == c.Id).Select(o => new
                {
                    id = o.Id, branchId = o.BranchId, termId = o.AcademicTermId, startDateUtc = o.StartDateUtc, endDateUtc = o.EndDateUtc,
                    sessionCount = o.SessionCount, totalPriceRials = o.TotalBasePrice.Rials
                })
            }));
        }).DeclaresDataScope("RegistrationEndpoints.VisibleClasses");

        group.MapGet("/catalog/departments", async (IAccessScope scope, AppDbContext db) =>
        {
            if (!scope.IsAcademyWide && !scope.IsBranchScoped && !scope.IsStudent && !scope.IsGuardian) return Forbidden();
            return Results.Ok(await db.Departments.AsNoTracking().Where(d => d.IsActive).OrderBy(d => d.Name).Select(d => new { id = d.Id, name = d.Name }).ToListAsync());
        });

        // ── Step 3: eligible class options ─────────────────────────────────────────────────────
        group.MapGet("/catalog/classes", async (IAccessScope scope, AppDbContext db, IClock clock, Guid? courseId, Guid? courseLevelId, Guid? courseOfferingId, Guid? branchId) =>
        {
            var classes = VisibleClasses(scope, db, branchId);
            if (classes == null) return Forbidden();
            if (courseOfferingId.HasValue) classes = classes.Where(c => c.CourseOfferingId == courseOfferingId.Value);
            if (courseLevelId.HasValue) classes = classes.Where(c => c.CourseLevelId == courseLevelId.Value);
            if (courseId.HasValue)
            {
                var levelIds = db.CourseLevels.Where(l => l.CourseId == courseId.Value).Select(l => l.Id);
                classes = classes.Where(c => levelIds.Contains(c.CourseLevelId));
            }
            var list = await classes.OrderBy(c => c.StartDateUtc).Take(200).ToListAsync();
            var now = clock.UtcNow;
            var result = new List<object>();
            foreach (var cls in list)
            {
                var ctx = await RegistrationEligibility.LoadClassAsync(db, cls.Id);
                if (ctx.IsFailure) continue;
                var c = ctx.Value;
                if ((scope.IsStudent || scope.IsGuardian) && !c.Course.AllowOnlineRegistration) continue;
                if (c.Course.Status != CourseStatus.Active || !c.Level.IsActive || c.Offering is { IsActive: false }) continue;
                var taken = await RegistrationEligibility.SeatsTakenAsync(db, cls.Id, now);
                var teacher = await db.Persons.AsNoTracking().Where(p => p.Id == cls.TeacherPersonId).Select(p => p.FirstName + " " + p.LastName).FirstOrDefaultAsync();
                var room = cls.RoomId.HasValue ? await db.Rooms.AsNoTracking().Where(r => r.Id == cls.RoomId.Value).Select(r => r.Name).FirstOrDefaultAsync() : null;
                var schedule = await db.ClassSchedulePatterns.AsNoTracking().Where(s => s.ClassGroupId == cls.Id)
                    .Select(s => new { dayOfWeek = s.DayOfWeek.ToString(), startTime = s.StartTime.ToString(@"hh\:mm"), endTime = s.EndTime.ToString(@"hh\:mm") }).ToListAsync();
                result.Add(new
                {
                    id = cls.Id,
                    title = cls.Title,
                    status = cls.Status.ToString(),
                    course = new { id = c.Course.Id, title = c.Course.Title },
                    level = new { id = c.Level.Id, title = c.Level.Title },
                    offeringId = c.Offering?.Id,
                    branch = new { id = c.Branch.Id, name = c.Branch.Name },
                    teacherName = teacher,
                    roomName = room,
                    schedule,
                    startDateUtc = cls.StartDateUtc,
                    endDateUtc = cls.EndDateUtc,
                    capacity = cls.MaxCapacity,
                    availableSeats = Math.Max(0, cls.MaxCapacity - taken),
                    isFull = taken >= cls.MaxCapacity,
                    priceRials = (c.BasePrice + c.RegistrationFee + c.MaterialFee).Rials
                });
            }
            return Results.Ok(result);
        }).DeclaresDataScope("RegistrationEndpoints.VisibleClasses");

        // ── Steps 4–6: server eligibility + price + plan preview (persists nothing) ─────────────
        group.MapPost("/quote", async (SubmitRegistrationDto dto, IAccessScope scope, ClaimsPrincipal user, AppDbContext db, IClock clock) =>
        {
            var quote = await RegistrationWorkflow.QuoteAsync(db, scope, user, clock, dto);
            if (quote.IsFailure) return quote.Error!.ToHttp();
            var (report, price, priceError) = quote.Value;
            return Results.Ok(new
            {
                eligible = report.IsEligible,
                issues = report.Issues,
                capacity = report.Capacity,
                availableSeats = report.AvailableSeats,
                isFull = report.IsFull,
                pricing = price == null ? null : new
                {
                    basePriceRials = price.Snapshot.BasePrice.Rials,
                    registrationFeeRials = price.Snapshot.RegistrationFee.Rials,
                    materialFeeRials = price.Snapshot.MaterialFee.Rials,
                    subtotalRials = price.Subtotal.Rials,
                    discountRials = price.Discount.Rials,
                    discountKind = price.Snapshot.DiscountKind.ToString(),
                    finalAmountRials = price.Final.Rials,
                    amountDueNowRials = price.AmountDueForApproval.Rials,
                    remainingAfterFirstPaymentRials = (price.Final - price.AmountDueForApproval).Rials,
                    plan = price.Snapshot.Plan.ToString(),
                    installments = price.Installments.Select(i => new { number = i.Number, dueDateUtc = i.DueDateUtc, amountRials = i.Amount.Rials })
                },
                pricingError = priceError == null ? null : new { error = priceError.Code, message = priceError.Message, status = priceError.Status }
            });
        }).DeclaresDataScope("RegistrationWorkflow.ResolveCallerAsync");

        // ── Step 7: submit (one idempotent, atomic command) ────────────────────────────────────
        group.MapPost("/", async (SubmitRegistrationDto dto, [FromHeader(Name = "Idempotency-Key")] string? idempotencyKey,
                IAccessScope scope, ClaimsPrincipal user, AppDbContext db, IClock clock) =>
            await RegistrationWorkflow.SubmitAsync(db, scope, user, clock, idempotencyKey, dto))
            .DeclaresDataScope("RegistrationWorkflow.ResolveCallerAsync");

        // ── Reads ──────────────────────────────────────────────────────────────────────────────
        group.MapGet("/", async (IAccessScope scope, AppDbContext db, string? status, Guid? studentPersonId, DateTime? before, Guid? beforeId, int? take) =>
        {
            var query = RegistrationWorkflow.Scoped(db, scope);
            if (!string.IsNullOrWhiteSpace(status) && Enum.TryParse<RegistrationApplicationStatus>(status, true, out var st)) query = query.Where(r => r.Status == st);
            if (studentPersonId.HasValue) query = query.Where(r => r.StudentPersonId == studentPersonId.Value);
            // Keyset (cursor) pagination on (CreatedAtUtc, Id) descending.
            if (before.HasValue)
            {
                var b = before.Value;
                var bid = beforeId ?? Guid.Empty;
                query = query.Where(r => r.CreatedAtUtc < b || (r.CreatedAtUtc == b && r.Id.CompareTo(bid) < 0));
            }
            var size = Math.Clamp(take ?? 50, 1, PageSizeMax);
            var rows = await query.OrderByDescending(r => r.CreatedAtUtc).ThenByDescending(r => r.Id).Take(size + 1)
                .Select(r => new
                {
                    id = r.Id, registrationNumber = r.ApplicationNumber, status = r.Status.ToString(), studentPersonId = r.StudentPersonId,
                    classGroupId = r.ClassGroupId, classTitle = r.ClassTitle, courseTitle = r.CourseTitle, branchId = r.BranchId,
                    finalAmountRials = r.FinalAmount.Rials, invoiceId = r.InvoiceId, enrollmentId = r.EnrollmentId, createdAtUtc = r.CreatedAtUtc
                }).ToListAsync();
            var hasMore = rows.Count > size;
            var page = rows.Take(size).ToList();
            var last = page.LastOrDefault();
            return Results.Ok(new
            {
                items = page,
                nextCursor = hasMore && last != null ? new { before = last.createdAtUtc, beforeId = last.id } : null
            });
        }).DeclaresDataScope("RegistrationWorkflow.Scoped");

        group.MapGet("/{id:guid}", async (Guid id, IAccessScope scope, AppDbContext db) =>
        {
            var registration = await db.Registrations.AsNoTracking().FirstOrDefaultAsync(r => r.Id == id);
            if (registration == null || !await RegistrationWorkflow.CanActAsync(db, scope, registration))
                return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
            return Results.Ok(await RegistrationWorkflow.DetailAsync(db, registration));
        }).DeclaresDataScope("RegistrationWorkflow.CanActAsync");

        // ── Transitions ────────────────────────────────────────────────────────────────────────
        group.MapPost("/{id:guid}/approve", async (Guid id, IAccessScope scope, AppDbContext db, IClock clock) =>
            await RegistrationWorkflow.ApproveAsync(db, scope, clock, id))
            .RequireCapability(AppPermissions.StudentsUpdate).DeclaresDataScope("RegistrationWorkflow.CanStaffManageAsync");

        group.MapPost("/{id:guid}/reject", async (Guid id, RegistrationReasonDto dto, IAccessScope scope, AppDbContext db, IClock clock) =>
            await RegistrationWorkflow.RejectAsync(db, scope, clock, id, dto.Reason))
            .RequireCapability(AppPermissions.StudentsUpdate).DeclaresDataScope("RegistrationWorkflow.CanStaffManageAsync");

        group.MapPost("/{id:guid}/cancel", async (Guid id, RegistrationReasonDto dto, IAccessScope scope, AppDbContext db, IClock clock) =>
            await RegistrationWorkflow.CancelAsync(db, scope, clock, id, dto.Reason))
            .DeclaresDataScope("RegistrationWorkflow.CanActAsync");

        group.MapPost("/{id:guid}/accept-waitlist-offer", async (Guid id, IAccessScope scope, AppDbContext db, IClock clock) =>
            await RegistrationWorkflow.AcceptWaitlistOfferAsync(db, scope, clock, id))
            .DeclaresDataScope("RegistrationWorkflow.CanActAsync");
    }

    private static IResult Forbidden() =>
        Results.Json(new { error = "registration.forbidden", message = "دسترسی مجاز نیست" }, statusCode: 403);

    /// <summary>
    /// Classes a caller may pick from: staff → their branch scope (all for academy-wide); student/guardian → public
    /// discovery of open classes (details limited to what a prospective family needs; no roster or contact data).
    /// Teachers and accounts without a data scope get <c>null</c> (403).
    /// </summary>
    private static IQueryable<ClassGroup>? VisibleClasses(IAccessScope scope, AppDbContext db, Guid? branchId)
    {
        var classes = db.ClassGroups.AsNoTracking()
            .Where(c => c.Status == ClassGroupStatus.Planned || c.Status == ClassGroupStatus.Enrolling || c.Status == ClassGroupStatus.Ongoing);
        if (branchId.HasValue) classes = classes.Where(c => c.BranchId == branchId.Value);
        if (scope.IsAcademyWide) return classes;
        if (scope.IsBranchScoped)
        {
            var ids = scope.BranchIds.ToList();
            return classes.Where(c => ids.Contains(c.BranchId));
        }
        if (scope.IsStudent || scope.IsGuardian)
        {
            var activeBranches = db.Branches.Where(b => b.IsActive).Select(b => b.Id);
            return classes.Where(c => activeBranches.Contains(c.BranchId));
        }
        return null;
    }
}
