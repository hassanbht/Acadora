using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Registration;

public sealed record NewStudentInput(string? FirstName, string? LastName, string? Mobile, DateTime? BirthDateUtc, string? NationalCode);

public sealed record RegistrationGuardianInput(Guid? ExistingGuardianPersonId, string? FirstName, string? LastName, string? Mobile, string? Relationship, string? NationalCode = null);

/// <summary>
/// The only write command of the registration flow (admin, reception, student self-service and guardian all use it).
/// It carries selections only — never a price, discount amount for coupons, final amount or installment amount.
/// </summary>
public sealed record SubmitRegistrationDto(
    Guid? StudentPersonId,
    NewStudentInput? NewStudent,
    RegistrationGuardianInput? Guardian,
    Guid ClassGroupId,
    string? CouponCode,
    long? ManualDiscountRials,
    string? ManualDiscountReason,
    string? PaymentPlan,
    int? InstallmentCount,
    bool JoinWaitlistIfFull = false,
    bool ConfirmNewStudentDespiteDuplicate = false,
    string? Notes = null,
    string? ReferralCode = null,
    Guid? PayerGuardianPersonId = null,
    bool BillToGuardian = false);

/// <summary>Phase 4 edit command: only administrative/plan fields; everything else is immutable (409).</summary>
public sealed record EditRegistrationDto(string? Notes, string? PaymentPlan, int? InstallmentCount);

public sealed record SignRegistrationContractDto(string? SignatureBase64);

public sealed record RegistrationReasonDto(string? Reason);

/// <summary>Who is registering, resolved from the token and scope — never from the request body.</summary>
public sealed record RegistrationCaller(
    RegistrationChannel Channel,
    Guid? StudentPersonId,
    Guid? GuardianPersonId,
    bool CanAuthorizeManualDiscount,
    bool CanUsePayLater,
    Guid? PayerPersonId = null);

/// <summary>
/// Phase 3 — Registration → Eligibility → Pricing → Invoice → Payment/Approval → Enrollment, in one place.
/// <list type="bullet">
/// <item><b>Atomicity:</b> submit/approve/accept-offer run in one database transaction with the class row locked
/// (<c>SELECT … FOR UPDATE</c>) so the seat count, the registration, the invoice and (when due) the enrollment are
/// committed together or not at all. Partial unique indexes (one open registration / one live enrollment per student
/// and class, one invoice and one enrollment per registration, unique Idempotency-Key) back this up.</item>
/// <item><b>Idempotency:</b> the Idempotency-Key header identifies the logical submit; a replay by the same user with
/// the same body returns the original registration; the same key with another body/user is a 409.</item>
/// <item><b>Payment:</b> the registration reacts only to server-recorded payments (<see cref="OnInvoicePaymentRecordedAsync"/>
/// is called from the verified gateway settlement, counter payment, receipt approval and installment payment paths),
/// never to an unverified client callback.</item>
/// </list>
/// </summary>
public static class RegistrationWorkflow
{
    public static readonly TimeSpan WaitlistOfferDuration = TimeSpan.FromHours(48);

    public static bool HasPermission(ClaimsPrincipal user, string permission) =>
        user.HasClaim(c => c.Type == "perm" && string.Equals(c.Value, permission, StringComparison.OrdinalIgnoreCase));

    public static bool IsStaffCaller(IAccessScope scope) => scope.IsAcademyWide || scope.IsBranchScoped;

    public static RegistrationPaymentPlan? ParsePlan(string? plan) => (plan ?? "Full").Trim().ToLowerInvariant() switch
    {
        "full" or "fullpayment" => RegistrationPaymentPlan.Full,
        "installments" or "installment" => RegistrationPaymentPlan.Installments,
        "paylater" or "pay_later" => RegistrationPaymentPlan.PayLater,
        _ => null
    };

    public static string HashRequest(SubmitRegistrationDto dto, Guid userId)
    {
        var json = JsonSerializer.Serialize(new { dto, userId });
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(json)));
    }

    /// <summary>Resolves channel and authority; also enforces "who may register whom" (self / linked child / scoped staff).</summary>
    public static async Task<RegistrationResult<RegistrationCaller>> ResolveCallerAsync(
        IAccessScope scope, ClaimsPrincipal user, AppDbContext db, SubmitRegistrationDto dto, CancellationToken ct = default)
    {
        if (IsStaffCaller(scope))
        {
            if (!HasPermission(user, AppPermissions.StudentsCreate))
                return new RegistrationError("registration.forbidden", "مجوز ثبت‌نام هنرجو را ندارید", 403);
            if (!await scope.CanAccessClassAsync(db, dto.ClassGroupId, ct))
                return new RegistrationError("registration.class_not_found", "کلاس یافت نشد", 404);
            if (dto.StudentPersonId.HasValue == (dto.NewStudent != null))
                return new RegistrationError("registration.student_choice_required", "یا هنرجوی موجود را انتخاب کنید یا هنرجوی جدید بسازید", 400);
            if (dto.StudentPersonId.HasValue && !await scope.CanAccessStudentAsync(db, dto.StudentPersonId.Value, ct: ct))
                return new RegistrationError("registration.student_not_found", "هنرجو یافت نشد", 404);
            var finance = HasPermission(user, AppPermissions.FinanceInvoicesManage);
            // Family billing (staff): an existing guardian linked to this student with financial access may be the payer.
            Guid? payer = null;
            if (dto.PayerGuardianPersonId.HasValue)
            {
                if (!dto.StudentPersonId.HasValue || !await db.GuardianStudentLinks.AnyAsync(l => l.GuardianPersonId == dto.PayerGuardianPersonId.Value
                        && l.StudentPersonId == dto.StudentPersonId.Value && l.HasFinancialAccess, ct))
                    return new RegistrationError("registration.unauthorized_payer", "پرداخت‌کننده باید ولیِ دارای دسترسی مالی همین هنرجو باشد", 422);
                payer = dto.PayerGuardianPersonId.Value;
            }
            return new RegistrationCaller(RegistrationChannel.Staff, dto.StudentPersonId, null, finance, finance, payer);
        }

        if (scope.IsStudent && scope.PersonId.HasValue)
        {
            // A student registers only themself; another studentId is never authoritative.
            if (dto.NewStudent != null || dto.Guardian != null)
                return new RegistrationError("registration.new_student_not_allowed", "ثبت هنرجوی جدید فقط توسط پذیرش ممکن است", 400);
            if (dto.StudentPersonId.HasValue && dto.StudentPersonId.Value != scope.PersonId.Value)
                return new RegistrationError("registration.student_not_found", "هنرجو یافت نشد", 404);
            // A student pays for themself; choosing someone else as payer is not a self-service decision.
            if (dto.PayerGuardianPersonId.HasValue || dto.BillToGuardian)
                return new RegistrationError("registration.unauthorized_payer", "تعیین پرداخت‌کننده دیگر برای هنرجو مجاز نیست", 403);
            return new RegistrationCaller(RegistrationChannel.Student, scope.PersonId.Value, null, false, false);
        }

        if (scope.IsGuardian && scope.PersonId.HasValue)
        {
            // A guardian registers only a linked child with financial access (registration creates a financial obligation).
            if (dto.NewStudent != null || dto.Guardian != null)
                return new RegistrationError("registration.new_student_not_allowed", "ثبت هنرجوی جدید فقط توسط پذیرش ممکن است", 400);
            if (!dto.StudentPersonId.HasValue || !await scope.CanAccessStudentAsync(db, dto.StudentPersonId.Value, GuardianAccess.Financial, ct))
                return new RegistrationError("registration.student_not_found", "هنرجو یافت نشد", 404);
            if (dto.PayerGuardianPersonId.HasValue && dto.PayerGuardianPersonId.Value != scope.PersonId.Value)
                return new RegistrationError("registration.unauthorized_payer", "پرداخت‌کننده فقط خود ولی می‌تواند باشد", 403);
            // Family billing: a guardian registering a child is the payer (their family billing account).
            return new RegistrationCaller(RegistrationChannel.Guardian, dto.StudentPersonId.Value, scope.PersonId.Value, false, false, scope.PersonId.Value);
        }

        return new RegistrationError("registration.forbidden", "شما مجاز به ثبت‌نام نیستید", 403);
    }

    /// <summary>Quote = eligibility + server price + plan preview. Persists nothing.</summary>
    public static async Task<RegistrationResult<(EligibilityReport Report, RegistrationQuote? Quote, RegistrationError? PriceError)>> QuoteAsync(
        AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, SubmitRegistrationDto dto, CancellationToken ct = default)
    {
        var caller = await ResolveCallerAsync(scope, user, db, dto, ct);
        if (caller.IsFailure) return caller.Error!;
        var ctx = await RegistrationEligibility.LoadClassAsync(db, dto.ClassGroupId, ct);
        if (ctx.IsFailure) return ctx.Error!;
        var facts = await StudentFactsAsync(db, caller.Value, dto, ct);
        if (facts.IsFailure) return facts.Error!;
        var report = await RegistrationEligibility.EvaluateAsync(db, ctx.Value, facts.Value, caller.Value.Channel, clock.UtcNow, ct: ct);
        var quote = await PriceAsync(db, ctx.Value, caller.Value, scope, dto, clock.UtcNow, ct);
        return (report, quote.IsFailure ? null : quote.Value, quote.Error);
    }

    public static async Task<IResult> SubmitAsync(
        AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, string? idempotencyKey, SubmitRegistrationDto dto, CancellationToken ct = default)
        => await SubmitAsync(db, scope, user, clock, idempotencyKey, dto, null, null, ct);

    /// <param name="hasher">With <paramref name="config"/>: a staff registration also provisions the student's and the
    /// guardian's app login (<see cref="FamilyLoginProvisioner"/>); the response then lists them under <c>familyLogins</c>.</param>
    public static async Task<IResult> SubmitAsync(
        AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, string? idempotencyKey, SubmitRegistrationDto dto,
        IPasswordHasher? hasher, IConfiguration? config, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(idempotencyKey) || idempotencyKey.Trim().Length > 128)
            return new RegistrationError("registration.idempotency_key_required", "هدر Idempotency-Key الزامی است (حداکثر ۱۲۸ نویسه)", 400).ToHttp();
        idempotencyKey = idempotencyKey.Trim();
        var requestHash = HashRequest(dto, scope.UserId);

        var replay = await ReplayAsync(db, scope, idempotencyKey, requestHash, ct);
        if (replay != null) return replay;

        var caller = await ResolveCallerAsync(scope, user, db, dto, ct);
        if (caller.IsFailure) return caller.Error!.ToHttp();
        var plan = ParsePlan(dto.PaymentPlan);
        if (plan == null)
            return new RegistrationError("registration.payment_plan_invalid", "روش پرداخت نامعتبر است", 400).ToHttp();

        var now = clock.UtcNow;
        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
        try
        {
            // Serializes every seat-consuming operation on this class (last-seat race).
            await LockRowAsync(db, "class_group", dto.ClassGroupId, ct);
            // A concurrent request with the same key may have committed while this one waited for the lock → replay it.
            var lockedReplay = await ReplayAsync(db, scope, idempotencyKey, requestHash, ct);
            if (lockedReplay != null) return lockedReplay;

            var ctxResult = await RegistrationEligibility.LoadClassAsync(db, dto.ClassGroupId, ct);
            if (ctxResult.IsFailure) return ctxResult.Error!.ToHttp();
            var ctx = ctxResult.Value;

            var facts = await StudentFactsAsync(db, caller.Value, dto, ct);
            if (facts.IsFailure) return facts.Error!.ToHttp();

            var report = await RegistrationEligibility.EvaluateAsync(db, ctx, facts.Value, caller.Value.Channel, now, ct: ct);
            if (!report.IsEligible)
            {
                var first = report.Issues[0];
                return new RegistrationError(first.Code, first.Message, first.Status, new { issues = report.Issues }).ToHttp();
            }
            var waitlist = report.IsFull;
            if (waitlist && !dto.JoinWaitlistIfFull)
                return new RegistrationError("registration.class_full", "ظرفیت این کلاس تکمیل است", 409,
                    new { capacity = report.Capacity, seatsTaken = report.SeatsTaken, waitlistAvailable = true }).ToHttp();

            var quoteResult = await PriceAsync(db, ctx, caller.Value, scope, dto, now, ct, lockCoupon: true);
            if (quoteResult.IsFailure) return quoteResult.Error!.ToHttp();
            var quote = quoteResult.Value;

            // Student (existing or minimal new record) and optional guardian.
            Guid studentId;
            Guid? guardianId = caller.Value.GuardianPersonId;
            if (caller.Value.StudentPersonId.HasValue)
            {
                studentId = caller.Value.StudentPersonId.Value;
            }
            else
            {
                var created = await CreateStudentAsync(db, scope, dto, ctx, now, ct);
                if (created.IsFailure) return created.Error!.ToHttp();
                studentId = created.Value;
            }
            if (dto.Guardian != null && caller.Value.Channel == RegistrationChannel.Staff)
            {
                var linked = await LinkGuardianAsync(db, scope, studentId, dto.Guardian, ct);
                if (linked.IsFailure) return linked.Error!.ToHttp();
                guardianId = linked.Value;
            }
            // Family app logins: reception tells the student/guardian their username and the initial password.
            List<FamilyLoginInfo>? familyLogins = null;
            if (hasher != null && config != null && caller.Value.Channel == RegistrationChannel.Staff)
            {
                familyLogins = new List<FamilyLoginInfo>();
                var guardianPerson = guardianId.HasValue ? await FindPersonAsync(db, guardianId.Value, ct) : null;
                var studentPerson = await FindPersonAsync(db, studentId, ct);
                if (studentPerson != null
                    && await FamilyLoginProvisioner.EnsureAsync(db, hasher, config, scope.TenantId, studentPerson, FamilyLoginProvisioner.StudentRole,
                        excludedMobile: guardianPerson?.MobilePhone?.Value, ct: ct) is { } studentLogin)
                    familyLogins.Add(studentLogin);
                if (guardianPerson != null
                    && await FamilyLoginProvisioner.EnsureAsync(db, hasher, config, scope.TenantId, guardianPerson, FamilyLoginProvisioner.GuardianRole, ct: ct) is { } guardianLogin)
                    familyLogins.Add(guardianLogin);
            }

            var payerId = caller.Value.PayerPersonId;
            if (dto.BillToGuardian && caller.Value.Channel == RegistrationChannel.Staff)
            {
                if (guardianId == null)
                    return new RegistrationError("registration.unauthorized_payer", "برای صدور فاکتور به نام ولی، ولی را مشخص کنید", 422).ToHttp();
                payerId = guardianId;
            }

            var catalog = new RegistrationCatalogSnapshot(ctx.Branch.Id, ctx.Course.Id, ctx.Level.Id, ctx.Offering?.Id, ctx.Class.Id,
                ctx.Class.TeacherPersonId, ctx.Course.Title, ctx.Level.Title, ctx.Class.Title, report.PlacementTestId);
            var number = $"REG-{JalaliDate.FromDateTimeUtc(now).Year}-{Guid.NewGuid().ToString("N")[..8].ToUpperInvariant()}";
            var created2 = RegistrationApplication.Create(scope.TenantId, number, studentId, caller.Value.Channel, scope.UserId, guardianId,
                catalog, quote.Snapshot, idempotencyKey, requestHash, now, dto.Notes, payerId);
            if (created2.IsFailure)
                return new RegistrationError(created2.Error.Code, created2.Error.Message, 400).ToHttp();
            var registration = created2.Value;
            db.Registrations.Add(registration);
            if (quote.Coupon != null) quote.Coupon.IncrementUsage();
            if (quote.Referral != null)
            {
                // Referral usage is counted inside the same transaction, with the code row locked (usage limit race).
                var referral = await db.ReferralCodes.FirstAsync(r => r.Id == quote.Referral.Id, ct);
                var used = referral.RecordUsage();
                if (used.IsFailure)
                    return new RegistrationError("registration.referral_invalid", used.Error.Message, 422).ToHttp();
            }
            registration.RecordEvent(scope.UserId, now, $"price_calculated:{quote.Final.Rials}");
            if (quote.Snapshot.DiscountKind != RegistrationDiscountKind.None)
                registration.RecordEvent(scope.UserId, now, $"discount_applied:{quote.Snapshot.DiscountKind}:{quote.Discount.Rials}");
            if (payerId.HasValue) registration.RecordEvent(scope.UserId, now, $"payer_set:{payerId}");

            // Phase 4: a tenant with an active registration contract template gets a contract per registration, generated
            // now from the current template version; it must be signed before the registration can become Approved.
            var contractError = await GenerateContractAsync(db, registration, ctx, now, ct);
            if (contractError != null) return contractError.ToHttp();

            RegistrationError? routeError;
            if (waitlist)
            {
                var priority = (await db.CourseWaitlistEntries.Where(w => w.ClassGroupId == ctx.Class.Id).MaxAsync(w => (int?)w.PriorityIndex, ct) ?? 0) + 1;
                var entry = CourseWaitlistEntry.Create(scope.TenantId, ctx.Course.Id, studentId, priority, ctx.Class.Id);
                db.CourseWaitlistEntries.Add(entry);
                routeError = ToError(registration.MarkWaitlisted(entry.Id, scope.UserId, now));
            }
            else if (ctx.Course.RequireApproval)
            {
                routeError = ToError(registration.SendForApproval(scope.UserId, now));
            }
            else
            {
                routeError = await AdvanceAfterApprovalAsync(db, registration, ctx, scope.UserId, now, ct);
            }
            if (routeError != null) return routeError.ToHttp();

            db.OutboxMessages.Add(Outbox(registration, "registration.submitted", now));
            await db.SaveChangesAsync(ct);
            if (tx != null) await tx.CommitAsync(ct);
            return Results.Created($"/api/v1/registrations/{registration.Id}", await DetailAsync(db, registration, scope, null, ct, familyLogins));
        }
        catch (DbUpdateException)
        {
            if (tx != null) await tx.RollbackAsync(ct);
            db.ChangeTracker.Clear();
            var again = await ReplayAsync(db, scope, idempotencyKey, requestHash, ct);
            if (again != null) return again;
            return new RegistrationError("registration.already_submitted", "این ثبت‌نام قبلاً ثبت شده یا صندلی هم‌زمان رزرو شد؛ دوباره بررسی کنید", 409).ToHttp();
        }
    }

    /// <summary>Staff approval of a PendingApproval registration (capability students.update + scope).</summary>
    public static async Task<IResult> ApproveAsync(AppDbContext db, IAccessScope scope, IClock clock, Guid id, CancellationToken ct = default)
    {
        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanStaffManageAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (registration.Status != RegistrationApplicationStatus.PendingApproval)
        {
            // Idempotent: an already reviewed registration returns its current state.
            if (registration.ReviewedBy != null && registration.Status is RegistrationApplicationStatus.PendingPayment or RegistrationApplicationStatus.Approved)
                return Results.Ok(await DetailAsync(db, registration, ct));
            return new RegistrationError("registration.invalid_transition", $"ثبت‌نام در وضعیت {registration.Status} قابل تأیید نیست", 409).ToHttp();
        }

        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
        await LockRowAsync(db, "class_group", registration.ClassGroupId, ct);
        await LockRowAsync(db, "registration", registration.Id, ct);
        await db.Entry(registration).ReloadAsync(ct);
        if (registration.Status != RegistrationApplicationStatus.PendingApproval)
            return Results.Ok(await DetailAsync(db, registration, ct));
        var ctx = await RegistrationEligibility.LoadClassAsync(db, registration.ClassGroupId, ct);
        if (ctx.IsFailure) return ctx.Error!.ToHttp();

        registration.RecordReview(scope.UserId, now);
        var error = await AdvanceAfterApprovalAsync(db, registration, ctx.Value, scope.UserId, now, ct);
        if (error != null) return error.ToHttp();
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Results.Ok(await DetailAsync(db, registration, ct));
    }

    public static async Task<IResult> RejectAsync(AppDbContext db, IAccessScope scope, IClock clock, Guid id, string? reason, CancellationToken ct = default)
    {
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanStaffManageAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (registration.Status == RegistrationApplicationStatus.Rejected)
            return Results.Ok(await DetailAsync(db, registration, ct));
        var rejected = registration.Reject(scope.UserId, reason ?? string.Empty, clock.UtcNow);
        if (rejected.IsFailure) return FromDomain(rejected.Error).ToHttp();
        await CancelContractAsync(db, registration, "registration_rejected", clock.UtcNow, ct);
        await ReleaseSeatAsync(db, registration.ClassGroupId, clock.UtcNow, ct);
        db.OutboxMessages.Add(Outbox(registration, "registration.rejected", clock.UtcNow));
        await db.SaveChangesAsync(ct);
        return Results.Ok(await DetailAsync(db, registration, ct));
    }

    /// <summary>
    /// Cancel a not-yet-approved registration (staff in scope, or the student / linked financial guardian). Never
    /// refunds automatically: a registration with a recorded payment must be refunded through finance first. An
    /// Approved registration is not cancelled here — the enrollment is dropped through the enrollment workflow.
    /// </summary>
    public static async Task<IResult> CancelAsync(AppDbContext db, IAccessScope scope, IClock clock, Guid id, string? reason, CancellationToken ct = default)
    {
        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanActAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (registration.Status == RegistrationApplicationStatus.Cancelled)
            return Results.Ok(await DetailAsync(db, registration, ct));
        if (registration.Status == RegistrationApplicationStatus.Approved)
            return new RegistrationError("registration.use_enrollment_drop", "ثبت‌نام قطعی شده است؛ برای لغو از انصراف از کلاس استفاده کنید", 409).ToHttp();

        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
        await LockRowAsync(db, "class_group", registration.ClassGroupId, ct);
        Invoice? invoice = registration.InvoiceId.HasValue ? await db.Invoices.FirstOrDefaultAsync(i => i.Id == registration.InvoiceId.Value, ct) : null;
        if (invoice != null && invoice.PaidAmount.Rials > 0)
            return new RegistrationError("registration.cancel_has_payment", "برای این ثبت‌نام پرداخت ثبت شده است؛ ابتدا بازپرداخت را از بخش مالی انجام دهید", 409).ToHttp();

        var cancelled = registration.Cancel(scope.UserId, string.IsNullOrWhiteSpace(reason) ? "cancelled" : reason!, now);
        if (cancelled.IsFailure) return FromDomain(cancelled.Error).ToHttp();
        if (invoice != null && invoice.Status != InvoiceStatus.Cancelled) invoice.Cancel("registration cancelled");
        if (registration.WaitlistEntryId.HasValue)
        {
            var entry = await db.CourseWaitlistEntries.FirstOrDefaultAsync(w => w.Id == registration.WaitlistEntryId.Value, ct);
            entry?.Cancel(now);
        }
        await CancelContractAsync(db, registration, "registration_cancelled", now, ct);
        await ReleaseSeatAsync(db, registration.ClassGroupId, now, ct);
        db.OutboxMessages.Add(Outbox(registration, "registration.cancelled", now));
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Results.Ok(await DetailAsync(db, registration, ct));
    }

    /// <summary>A waitlisted family accepts an offered seat before its deadline; the registration then continues.</summary>
    public static async Task<IResult> AcceptWaitlistOfferAsync(AppDbContext db, IAccessScope scope, IClock clock, Guid id, CancellationToken ct = default)
    {
        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanActAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (registration.Status != RegistrationApplicationStatus.Waitlisted || !registration.WaitlistEntryId.HasValue)
            return new RegistrationError("registration.invalid_transition", "این ثبت‌نام در لیست انتظار نیست", 409).ToHttp();

        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
        await LockRowAsync(db, "class_group", registration.ClassGroupId, ct);
        var entry = await db.CourseWaitlistEntries.FirstOrDefaultAsync(w => w.Id == registration.WaitlistEntryId.Value, ct);
        if (entry == null || entry.Status != WaitlistStatus.OfferedSeat)
            return new RegistrationError("registration.waitlist_no_offer", "هنوز صندلی‌ای به این درخواست پیشنهاد نشده است", 409).ToHttp();
        if (!entry.HoldsSeat(now))
        {
            entry.MarkExpired(now);
            registration.Cancel(scope.UserId, "waitlist_offer_expired", now);
            await ReleaseSeatAsync(db, registration.ClassGroupId, now, ct);
            await db.SaveChangesAsync(ct);
            if (tx != null) await tx.CommitAsync(ct);
            return new RegistrationError("registration.waitlist_offer_expired", "مهلت پذیرش صندلی پیشنهادی به پایان رسیده است", 409).ToHttp();
        }

        var ctx = await RegistrationEligibility.LoadClassAsync(db, registration.ClassGroupId, ct);
        if (ctx.IsFailure) return ctx.Error!.ToHttp();
        entry.MarkEnrolled(now); // the offer's seat hold becomes the registration's hold
        var student = await db.Persons.FirstOrDefaultAsync(p => p.Id == registration.StudentPersonId, ct);
        var report = await RegistrationEligibility.EvaluateAsync(db, ctx.Value,
            new RegistrationStudentFacts(registration.StudentPersonId, student?.BirthDateUtc, registration.GuardianPersonId.HasValue),
            registration.Channel, now, ignoreRegistrationId: registration.Id, ct: ct);
        if (!report.IsEligible)
            return new RegistrationError(report.Issues[0].Code, report.Issues[0].Message, report.Issues[0].Status, new { issues = report.Issues }).ToHttp();
        // The seat count still includes this entry's own (unexpired) offer, which is exactly the seat being accepted.
        if (report.SeatsTaken - 1 >= report.Capacity)
            return new RegistrationError("registration.class_full", "ظرفیت این کلاس تکمیل است", 409).ToHttp();

        registration.RecordEvent(scope.UserId, now, "waitlist_offer_accepted");
        var error = ctx.Value.Course.RequireApproval
            ? ToError(registration.SendForApproval(scope.UserId, now))
            : await AdvanceAfterApprovalAsync(db, registration, ctx.Value, scope.UserId, now, ct);
        if (error != null) return error.ToHttp();
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Results.Ok(await DetailAsync(db, registration, ct));
    }

    /// <summary>
    /// Called in the same unit of work as every server-side payment settlement of an invoice. If the invoice bills a
    /// PendingPayment registration and the amount due for approval is covered (full plan: invoice Paid; installments:
    /// first installment covered), the registration becomes Approved and exactly one Enrollment is created.
    /// </summary>
    public static async Task OnInvoicePaymentRecordedAsync(AppDbContext db, Invoice invoice, Guid? actorUserId, DateTime utcNow, CancellationToken ct = default)
    {
        if (!invoice.RegistrationId.HasValue) return;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == invoice.RegistrationId.Value, ct);
        if (registration == null || registration.InvoiceId != invoice.Id) return;
        registration.RecordEvent(actorUserId, utcNow, $"payment_linked:{invoice.PaidAmount.Rials}");
        await CompleteApprovalAsync(db, registration, invoice, actorUserId, utcNow, ct);
    }

    /// <summary>
    /// Phase 4 — the single place a PendingPayment registration becomes Approved (+ exactly one Enrollment). Conditions:
    /// (1) the contract, if one exists, is Signed; (2) the amount due for approval is covered — Full: invoice Paid;
    /// Installments: first installment covered; PayLater (staff exception) or nothing due: no payment needed. Called after
    /// every recorded payment and after a contract signature; returns quietly when a condition is still open.
    /// </summary>
    public static async Task CompleteApprovalAsync(AppDbContext db, RegistrationApplication registration, Invoice? invoice, Guid? actorUserId, DateTime utcNow, CancellationToken ct = default)
    {
        if (registration.Status != RegistrationApplicationStatus.PendingPayment || registration.EnrollmentId.HasValue) return;
        if (!await ContractSatisfiedAsync(db, registration, ct))
        {
            registration.RecordEvent(actorUserId, utcNow, "awaiting_contract_signature");
            return;
        }
        if (registration.InvoiceId.HasValue && registration.PaymentPlan != RegistrationPaymentPlan.PayLater && registration.FinalAmount.Rials > 0)
        {
            invoice ??= await db.Invoices.FirstOrDefaultAsync(i => i.Id == registration.InvoiceId.Value, ct);
            if (invoice == null || invoice.Status == InvoiceStatus.Cancelled) return;
            var due = registration.FinalAmount;
            if (registration.PaymentPlan == RegistrationPaymentPlan.Installments)
            {
                var first = await db.Installments.Where(i => i.InvoiceId == invoice.Id).OrderBy(i => i.InstallmentNumber).FirstOrDefaultAsync(ct);
                if (first != null) due = first.Amount;
            }
            if (invoice.PaidAmount < due) return;
        }

        var cls = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == registration.ClassGroupId, ct);
        var level = cls == null ? null : await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == cls.CourseLevelId, ct);
        var sessions = cls is { TotalPlannedSessions: > 0 } ? cls.TotalPlannedSessions : Math.Max(1, level?.SessionsCount ?? 1);
        var enrollment = Enrollment.CreateFromApprovedRegistration(registration.TenantId, registration.Id, registration.StudentPersonId,
            registration.ClassGroupId, registration.FinalAmount, registration.DiscountAmount, sessions, utcNow);
        if (enrollment.IsFailure) return;
        db.Enrollments.Add(enrollment.Value);
        var reason = registration.FinalAmount.Rials == 0 ? "no_payment_due"
            : registration.PaymentPlan == RegistrationPaymentPlan.PayLater ? "pay_later_exception" : "payment_received";
        registration.Approve(enrollment.Value.Id, registration.InvoiceId, actorUserId ?? Guid.Empty, utcNow, reason);
        db.OutboxMessages.Add(Outbox(registration, "registration.approved", utcNow));
        db.OutboxMessages.Add(Outbox(registration, "enrollment.created", utcNow));
    }

    /// <summary>
    /// A seat was released (registration cancelled/rejected, enrollment dropped): expire stale offers and, when a
    /// seat is free, offer it to the next waiting registration of this class with a deadline and a notification.
    /// </summary>
    public static async Task<(int Expired, int Offered)> ReleaseSeatAsync(AppDbContext db, Guid classGroupId, DateTime utcNow, CancellationToken ct = default)
    {
        var stale = await db.CourseWaitlistEntries
            .Where(w => w.ClassGroupId == classGroupId && w.Status == WaitlistStatus.OfferedSeat && w.SeatOfferExpiryUtc != null && w.SeatOfferExpiryUtc <= utcNow)
            .ToListAsync(ct);
        var cls = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == classGroupId, ct);
        var expired = 0;
        foreach (var entry in stale)
        {
            if (entry.MarkExpired(utcNow).IsFailure) continue;
            expired++;
            // An expired offer never creates an enrollment: its registration is cancelled (no invoice existed).
            var staleRegistration = await db.Registrations.FirstOrDefaultAsync(r => r.WaitlistEntryId == entry.Id && r.Status == RegistrationApplicationStatus.Waitlisted, ct);
            staleRegistration?.Cancel(Guid.Empty, "waitlist_offer_expired", utcNow);
            await NotifyFamilyOnceAsync(db, entry, $"registration.waitlist_expired:{entry.Id}", "مهلت پذیرش صندلی به پایان رسید",
                $"مهلت پذیرش صندلی پیشنهادی کلاس «{cls?.Title}» به پایان رسید و درخواست لغو شد.", NotificationPriority.Normal, ct);
        }
        if (expired > 0) await db.SaveChangesAsync(ct);

        if (cls == null) return (expired, 0);
        var taken = await RegistrationEligibility.SeatsTakenAsync(db, classGroupId, utcNow, ct);
        if (taken >= cls.MaxCapacity) return (expired, 0);

        var next = await db.CourseWaitlistEntries
            .Where(w => w.ClassGroupId == classGroupId && w.Status == WaitlistStatus.Waiting)
            .OrderBy(w => w.PriorityIndex).ThenBy(w => w.CreatedAtUtc)
            .FirstOrDefaultAsync(ct);
        if (next == null || next.OfferSeat(WaitlistOfferDuration, utcNow).IsFailure) return (expired, 0);

        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.WaitlistEntryId == next.Id, ct);
        registration?.RecordEvent(null, utcNow, "waitlist_seat_offered");
        var deadline = next.SeatOfferExpiryUtc!.Value;
        await NotifyFamilyOnceAsync(db, next, $"registration.waitlist_offer:{next.Id}", "صندلی کلاس برای شما آزاد شد",
            $"یک صندلی در کلاس «{cls.Title}» برای شما رزرو شد. تا {JalaliDate.FromDateTimeUtc(deadline)} فرصت دارید ثبت‌نام را تکمیل کنید.", NotificationPriority.High, ct);
        return (expired, 1);
    }

    /// <summary>In-app notification to the student and financially linked guardians, at most once per key (retry-safe).</summary>
    private static async Task NotifyFamilyOnceAsync(AppDbContext db, CourseWaitlistEntry entry, string key, string title, string body, NotificationPriority priority, CancellationToken ct)
    {
        if (await db.NotificationMessages.AnyAsync(n => n.TemplateKey == key, ct) || db.NotificationMessages.Local.Any(n => n.TemplateKey == key)) return;
        var recipients = new List<Guid> { entry.StudentId };
        recipients.AddRange(await db.GuardianStudentLinks.Where(l => l.StudentPersonId == entry.StudentId && l.HasFinancialAccess).Select(l => l.GuardianPersonId).ToListAsync(ct));
        foreach (var personId in recipients.Distinct())
            db.NotificationMessages.Add(NotificationMessage.Create(entry.TenantId, personId, NotificationChannel.InApp, title, body, priority, templateKey: key));
    }

    // ── internals ─────────────────────────────────────────────────────────────────────────────

    /// <summary>
    /// After eligibility/approval: free → Approved + enrollment; otherwise one invoice (items from the snapshot, plan
    /// installments) → PendingPayment, or Approved + enrollment for the staff Pay-Later exception.
    /// </summary>
    private static async Task<RegistrationError?> AdvanceAfterApprovalAsync(AppDbContext db, RegistrationApplication registration, RegistrationClassContext ctx, Guid actorUserId, DateTime utcNow, CancellationToken ct)
    {
        if (registration.FinalAmount.Rials > 0)
        {
            if (registration.InvoiceId.HasValue)
                return new RegistrationError("registration.invoice_exists", "برای این ثبت‌نام قبلاً فاکتور صادر شده است", 409);
            var invoice = await IssueInvoiceAsync(db, registration, utcNow, ct);
            if (invoice.IsFailure) return invoice.Error;
            var awaiting = ToError(registration.AwaitPayment(invoice.Value.Id, actorUserId, utcNow));
            if (awaiting != null) return awaiting;
            // PayLater (staff exception) completes at once unless a contract still needs a signature.
            if (registration.PaymentPlan == RegistrationPaymentPlan.PayLater)
                await CompleteApprovalAsync(db, registration, invoice.Value, actorUserId, utcNow, ct);
            return null;
        }

        // Nothing to pay: approve now, or wait for the contract signature first.
        if (!await ContractSatisfiedAsync(db, registration, ct))
            return ToError(registration.AwaitContract(actorUserId, utcNow));
        var enrollment = Enrollment.CreateFromApprovedRegistration(registration.TenantId, registration.Id, registration.StudentPersonId,
            registration.ClassGroupId, registration.FinalAmount, registration.DiscountAmount, ctx.TotalSessions, utcNow);
        if (enrollment.IsFailure) return FromDomain(enrollment.Error);
        db.Enrollments.Add(enrollment.Value);
        var approved = ToError(registration.Approve(enrollment.Value.Id, null, actorUserId, utcNow, "no_payment_due"));
        if (approved == null)
        {
            db.OutboxMessages.Add(Outbox(registration, "registration.approved", utcNow));
            db.OutboxMessages.Add(Outbox(registration, "enrollment.created", utcNow)); // same event name the retired endpoints emitted
        }
        return approved;
    }

    private static async Task<RegistrationResult<Invoice>> IssueInvoiceAsync(AppDbContext db, RegistrationApplication registration, DateTime utcNow, CancellationToken ct)
    {
        // Phase 4 family billing: the invoice is billed to the payer's account — the guardian's Family account when a
        // payer was set on the registration, otherwise the student's own account (individual billing, unchanged).
        var payerId = registration.PayerPersonId ?? registration.StudentPersonId;
        var ownerType = registration.PayerPersonId.HasValue ? BillingAccountOwnerType.Family : BillingAccountOwnerType.Student;
        var account = await db.BillingAccounts.FirstOrDefaultAsync(b => b.OwnerPersonId == payerId && b.OwnerType == ownerType, ct)
                      ?? db.BillingAccounts.Local.FirstOrDefault(b => b.OwnerPersonId == payerId && b.OwnerType == ownerType);
        if (account == null)
        {
            var createdAccount = BillingAccount.Create(registration.TenantId, ownerType, payerId, ownerType == BillingAccountOwnerType.Family ? "حساب خانواده" : "حساب هنرجو");
            if (createdAccount.IsFailure) return FromDomain(createdAccount.Error);
            account = createdAccount.Value;
            db.BillingAccounts.Add(account);
        }

        // Invoice number from the per-tenant counter, row-locked inside this transaction.
        var counter = await db.InvoiceSequenceCounters.FirstOrDefaultAsync(c => c.TenantId == registration.TenantId, ct);
        if (counter != null)
        {
            await LockRowAsync(db, "invoice_sequence_counter", registration.TenantId, ct, keyColumn: "TenantId");
            await db.Entry(counter).ReloadAsync(ct);
            counter.CurrentValue++;
        }
        else
        {
            counter = new InvoiceSequenceCounter { TenantId = registration.TenantId, CurrentValue = 1 };
            db.InvoiceSequenceCounters.Add(counter);
        }
        var number = Invoice.FormatInvoiceNumber(JalaliDate.FromDateTimeUtc(utcNow).Year, counter.CurrentValue);

        var created = Invoice.Create(registration.TenantId, account.Id, registration.StudentPersonId, number, registration.DiscountAmount);
        if (created.IsFailure) return FromDomain(created.Error);
        var invoice = created.Value;
        invoice.LinkRegistration(registration.Id);
        invoice.AddItem($"شهریه {registration.CourseTitle} — {registration.ClassTitle}", registration.BasePrice, 1, InvoiceItemType.Tuition);
        if (registration.RegistrationFee.Rials > 0) invoice.AddItem("هزینه ثبت‌نام", registration.RegistrationFee, 1, InvoiceItemType.Addon);
        if (registration.MaterialFee.Rials > 0) invoice.AddItem("هزینه مواد و اقلام آموزشی", registration.MaterialFee, 1, InvoiceItemType.Kit);

        var dueDate = utcNow.AddDays(7);
        if (registration.PaymentPlan == RegistrationPaymentPlan.Installments)
        {
            var plan = RegistrationPricing.BuildInstallmentPlan(registration.FinalAmount, registration.InstallmentCount, utcNow);
            if (plan.IsFailure) return plan.Error!;
            foreach (var item in plan.Value)
                invoice.AddInstallment(new Installment(registration.TenantId, invoice.Id, item.Number, item.DueDateUtc, item.Amount));
            dueDate = plan.Value[^1].DueDateUtc;
        }
        var issued = invoice.Issue(dueDate);
        if (issued.IsFailure) return FromDomain(issued.Error);
        if (invoice.TotalAmount != registration.FinalAmount)
            return new RegistrationError("registration.invoice_total_mismatch", "مبلغ فاکتور با قیمت محاسبه‌شده ثبت‌نام برابر نیست", 500);
        db.Invoices.Add(invoice);
        registration.RecordEvent(null, utcNow, $"invoice_issued:{invoice.InvoiceNumber}");
        return invoice;
    }

    private static async Task<RegistrationResult<RegistrationQuote>> PriceAsync(AppDbContext db, RegistrationClassContext ctx, RegistrationCaller caller, IAccessScope scope,
        SubmitRegistrationDto dto, DateTime utcNow, CancellationToken ct, bool lockCoupon = false)
    {
        var plan = ParsePlan(dto.PaymentPlan);
        if (plan == null)
            return new RegistrationError("registration.payment_plan_invalid", "روش پرداخت نامعتبر است", 400);
        Coupon? coupon = null;
        if (!string.IsNullOrWhiteSpace(dto.CouponCode))
        {
            var code = dto.CouponCode.Trim().ToUpperInvariant();
            coupon = await db.Coupons.FirstOrDefaultAsync(c => c.Code == code, ct);
            if (coupon != null && lockCoupon)
            {
                await LockRowAsync(db, "coupon", coupon.Id, ct);
                await db.Entry(coupon).ReloadAsync(ct);
            }
        }
        var guardianIds = await GuardianIdsAsync(db, caller, dto, ct);
        var (siblingCount, siblingSource) = await ActiveSiblingsAsync(db, caller.StudentPersonId, guardianIds, ct);
        ReferralCandidate? referral = null;
        RegistrationError? referralError = null;
        if (!string.IsNullOrWhiteSpace(dto.ReferralCode))
            (referral, referralError) = await ResolveReferralAsync(db, dto.ReferralCode, caller.StudentPersonId, guardianIds, lockCoupon, ct);
        return RegistrationPricing.Calculate(new RegistrationPricingInput(ctx.BasePrice, ctx.RegistrationFee, ctx.MaterialFee,
            ctx.Course.AllowDiscount, ctx.Course.AllowInstallment, dto.CouponCode, coupon, dto.ManualDiscountRials, dto.ManualDiscountReason,
            caller.CanAuthorizeManualDiscount, scope.UserId, plan.Value, dto.InstallmentCount, caller.CanUsePayLater, utcNow,
            siblingCount, siblingSource, dto.ReferralCode, referral, referralError));
    }

    /// <summary>Guardians of the student (links) plus the guardian known from this request (caller / existing guardian).</summary>
    private static async Task<List<Guid>> GuardianIdsAsync(AppDbContext db, RegistrationCaller caller, SubmitRegistrationDto dto, CancellationToken ct)
    {
        var ids = new List<Guid>();
        if (caller.StudentPersonId.HasValue)
            ids.AddRange(await db.GuardianStudentLinks.Where(l => l.StudentPersonId == caller.StudentPersonId.Value).Select(l => l.GuardianPersonId).ToListAsync(ct));
        if (caller.GuardianPersonId.HasValue) ids.Add(caller.GuardianPersonId.Value);
        if (dto.Guardian?.ExistingGuardianPersonId is { } existing && caller.Channel == RegistrationChannel.Staff) ids.Add(existing);
        return ids.Distinct().ToList();
    }

    /// <summary>
    /// Sibling rule input: other students linked to the same guardian(s) with a live enrollment (PendingPayment/
    /// Confirmed) — actual relationships only, never surname/mobile/address matching. Returns the family's active child
    /// count including this student, and the sibling ids for the discount snapshot.
    /// </summary>
    public static async Task<(int Count, string? Source)> ActiveSiblingsAsync(AppDbContext db, Guid? studentId, IReadOnlyCollection<Guid> guardianIds, CancellationToken ct = default)
    {
        if (guardianIds.Count == 0) return (0, null);
        var self = studentId ?? Guid.Empty;
        var siblings = await db.GuardianStudentLinks
            .Where(l => guardianIds.Contains(l.GuardianPersonId) && l.StudentPersonId != self)
            .Select(l => l.StudentPersonId).Distinct()
            .Where(id => db.Enrollments.Any(e => e.StudentPersonId == id && (e.Status == EnrollmentStatus.PendingPayment || e.Status == EnrollmentStatus.Confirmed)))
            .OrderBy(id => id)
            .ToListAsync(ct);
        return siblings.Count == 0 ? (0, null) : (siblings.Count + 1, "siblings:" + string.Join(",", siblings));
    }

    /// <summary>
    /// Referral eligibility (server only): the code exists, is active and under its usage limit; it does not belong to
    /// the student or the student's own guardians; the student is new (no enrollment, no approved registration); and the
    /// student has not redeemed a referral before (live registrations; also enforced by a partial unique index).
    /// </summary>
    private static async Task<(ReferralCandidate?, RegistrationError?)> ResolveReferralAsync(AppDbContext db, string codeText, Guid? studentId,
        IReadOnlyCollection<Guid> guardianIds, bool lockRow, CancellationToken ct)
    {
        var code = codeText.Trim().ToUpperInvariant();
        var referral = await db.ReferralCodes.FirstOrDefaultAsync(r => r.Code == code, ct);
        if (referral != null && lockRow)
        {
            await LockRowAsync(db, "referral_code", referral.Id, ct);
            await db.Entry(referral).ReloadAsync(ct);
        }
        if (referral == null || !referral.IsActive || referral.UsagesCount >= referral.MaxUsages)
            return (null, new RegistrationError("registration.referral_invalid", "کد معرف معتبر نیست یا سقف استفاده آن تکمیل شده است", 422));
        if ((studentId.HasValue && referral.OwnerPersonId == studentId.Value) || guardianIds.Contains(referral.OwnerPersonId))
            return (null, new RegistrationError("registration.referral_self", "استفاده از کد معرفِ خانواده خود مجاز نیست", 422));
        if (studentId.HasValue)
        {
            var sid = studentId.Value;
            if (await db.Enrollments.AnyAsync(e => e.StudentPersonId == sid, ct)
                || await db.Registrations.AnyAsync(r => r.StudentPersonId == sid && r.Status == RegistrationApplicationStatus.Approved, ct))
                return (null, new RegistrationError("registration.referral_not_new_student", "کد معرف فقط برای هنرجوی جدید قابل استفاده است", 422));
            if (await db.Registrations.AnyAsync(r => r.StudentPersonId == sid && r.DiscountKind == RegistrationDiscountKind.Referral
                    && r.Status != RegistrationApplicationStatus.Cancelled && r.Status != RegistrationApplicationStatus.Rejected, ct))
                return (null, new RegistrationError("registration.referral_already_used", "این هنرجو قبلاً از کد معرف استفاده کرده است", 409));
        }
        return (new ReferralCandidate(referral.Id, referral.Code, referral.NewStudentDiscountPercentage), null);
    }

    private static async Task<RegistrationResult<RegistrationStudentFacts>> StudentFactsAsync(AppDbContext db, RegistrationCaller caller, SubmitRegistrationDto dto, CancellationToken ct)
    {
        if (caller.StudentPersonId.HasValue)
        {
            var person = await db.Persons.FirstOrDefaultAsync(p => p.Id == caller.StudentPersonId.Value, ct);
            if (person == null || person.Type != PersonType.Student)
                return new RegistrationError("registration.student_not_found", "هنرجو یافت نشد", 404);
            return new RegistrationStudentFacts(person.Id, person.BirthDateUtc, dto.Guardian != null || caller.Channel == RegistrationChannel.Guardian);
        }
        if (dto.NewStudent == null)
            return new RegistrationError("registration.student_choice_required", "هنرجو مشخص نشده است", 400);
        return new RegistrationStudentFacts(null, dto.NewStudent.BirthDateUtc, dto.Guardian != null);
    }

    /// <summary>Minimal new student (first/last name required; mobile, birth date, national code optional). No login is provisioned.</summary>
    private static async Task<RegistrationResult<Guid>> CreateStudentAsync(AppDbContext db, IAccessScope scope, SubmitRegistrationDto dto, RegistrationClassContext ctx, DateTime utcNow, CancellationToken ct)
    {
        var input = dto.NewStudent!;
        if (string.IsNullOrWhiteSpace(input.FirstName) || string.IsNullOrWhiteSpace(input.LastName))
            return new RegistrationError("registration.student_name_required", "نام و نام خانوادگی هنرجو الزامی است", 400);
        PhoneNumber? mobile = null;
        if (!string.IsNullOrWhiteSpace(input.Mobile))
        {
            var parsed = PhoneNumber.Create(input.Mobile);
            if (parsed.IsFailure)
                return new RegistrationError("registration.mobile_invalid", "شماره موبایل نامعتبر است", 400);
            mobile = parsed.Value;
        }
        var nationalCode = string.IsNullOrWhiteSpace(input.NationalCode) ? null : PersianTextNormalizer.ToEnglishDigits(input.NationalCode.Trim());
        if (input.BirthDateUtc.HasValue && input.BirthDateUtc.Value > utcNow)
            return new RegistrationError("registration.birth_date_invalid", "تاریخ تولد نامعتبر است", 400);

        // Duplicate protection (DFS §14.3): exact national code always blocks; same name + mobile needs explicit confirmation.
        if (nationalCode != null && await db.Persons.AnyAsync(p => p.Type == PersonType.Student && p.NationalCode == nationalCode, ct))
            return new RegistrationError("registration.student_exists", "هنرجویی با این کد ملی قبلاً ثبت شده است؛ از جست‌وجوی هنرجو استفاده کنید", 409);
        if (mobile != null && !dto.ConfirmNewStudentDespiteDuplicate)
        {
            var first = input.FirstName.Trim();
            var last = input.LastName.Trim();
            if (await db.Persons.AnyAsync(p => p.Type == PersonType.Student && p.MobilePhone == mobile && p.FirstName == first && p.LastName == last, ct))
                return new RegistrationError("registration.possible_duplicate_student", "هنرجویی با همین نام و موبایل وجود دارد؛ در صورت اطمینان ثبت هنرجوی جدید را تأیید کنید", 409);
        }

        var person = Person.Create(scope.TenantId, input.FirstName, input.LastName, PersonType.Student, mobile, nationalCode, input.BirthDateUtc);
        if (person.IsFailure) return new RegistrationError(person.Error.Code, person.Error.Message, 400);
        var profile = StudentProfile.Create(scope.TenantId, person.Value.Id, StudentStatus.Registered);
        if (profile.IsFailure) return new RegistrationError(profile.Error.Code, profile.Error.Message, 400);
        profile.Value.AssignHomeBranch(ctx.Branch.Id);
        db.Persons.Add(person.Value);
        db.StudentProfiles.Add(profile.Value);
        return person.Value.Id;
    }

    private static async Task<RegistrationResult<Guid>> LinkGuardianAsync(AppDbContext db, IAccessScope scope, Guid studentId, RegistrationGuardianInput input, CancellationToken ct)
    {
        Guid guardianId;
        if (input.ExistingGuardianPersonId.HasValue)
        {
            var existing = await db.Persons.FirstOrDefaultAsync(p => p.Id == input.ExistingGuardianPersonId.Value && p.Type == PersonType.Guardian, ct);
            if (existing == null)
                return new RegistrationError("registration.guardian_not_found", "ولی/سرپرست یافت نشد", 404);
            guardianId = existing.Id;
        }
        else
        {
            if (string.IsNullOrWhiteSpace(input.FirstName) || string.IsNullOrWhiteSpace(input.LastName) || string.IsNullOrWhiteSpace(input.Mobile))
                return new RegistrationError("registration.guardian_incomplete", "نام، نام خانوادگی و موبایل ولی/سرپرست الزامی است", 400);
            var mobile = PhoneNumber.Create(input.Mobile);
            if (mobile.IsFailure)
                return new RegistrationError("registration.guardian_mobile_invalid", "شماره موبایل ولی/سرپرست نامعتبر است", 400);
            var nationalCode = string.IsNullOrWhiteSpace(input.NationalCode) ? null : PersianTextNormalizer.ToEnglishDigits(input.NationalCode.Trim());
            if (nationalCode != null && !IranIdentityValidators.IsValidNationalCode(nationalCode))
                return new RegistrationError("registration.guardian_national_code_invalid", "کد ملی ولی/سرپرست نامعتبر است", 400);

            // The same parent registering a second child is the same guardian (one login that sees every child), not a
            // new person: match on national code, else on mobile.
            var mobileValue = mobile.Value;
            var known = (nationalCode != null
                    ? await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Guardian && p.DeletedAtUtc == null && p.NationalCode == nationalCode, ct)
                    : null)
                ?? await db.Persons.FirstOrDefaultAsync(p => p.Type == PersonType.Guardian && p.DeletedAtUtc == null && p.MobilePhone == mobileValue
                    && (nationalCode == null || p.NationalCode == null || p.NationalCode == nationalCode), ct);
            if (known != null)
            {
                guardianId = known.Id;
            }
            else
            {
                var guardian = Person.Create(scope.TenantId, input.FirstName, input.LastName, PersonType.Guardian, mobile.Value, nationalCode);
                if (guardian.IsFailure) return new RegistrationError(guardian.Error.Code, guardian.Error.Message, 400);
                db.Persons.Add(guardian.Value);
                guardianId = guardian.Value.Id;
            }
        }
        if (!await db.GuardianStudentLinks.AnyAsync(l => l.GuardianPersonId == guardianId && l.StudentPersonId == studentId, ct))
            db.GuardianStudentLinks.Add(GuardianStudentLink.Create(scope.TenantId, guardianId, studentId,
                string.IsNullOrWhiteSpace(input.Relationship) ? "Parent" : input.Relationship.Trim()));
        return guardianId;
    }

    private static async Task<Person?> FindPersonAsync(AppDbContext db, Guid id, CancellationToken ct) =>
        db.Persons.Local.FirstOrDefault(p => p.Id == id) ?? await db.Persons.FirstOrDefaultAsync(p => p.Id == id, ct);

    private static async Task<IResult?> ReplayAsync(AppDbContext db, IAccessScope scope, string key, string requestHash, CancellationToken ct)
    {
        var existing = await db.Registrations.AsNoTracking().FirstOrDefaultAsync(r => r.IdempotencyKey == key, ct);
        if (existing == null) return null;
        if (existing.InitiatedByUserId != scope.UserId || existing.RequestHash != requestHash)
            return new RegistrationError("registration.idempotency_key_conflict", "این Idempotency-Key قبلاً برای درخواست دیگری استفاده شده است", 409).ToHttp();
        var detail = await DetailAsync(db, existing, ct);
        return Results.Ok(detail);
    }

    public static Task<bool> CanStaffManageAsync(AppDbContext db, IAccessScope scope, RegistrationApplication registration, CancellationToken ct = default) =>
        Task.FromResult(IsStaffCaller(scope) && (scope.IsAcademyWide || scope.CanAccessBranch(registration.BranchId)));

    /// <summary>Read/act: staff in the registration's branch, the student themself, or a guardian linked with financial access.</summary>
    public static async Task<bool> CanActAsync(AppDbContext db, IAccessScope scope, RegistrationApplication registration, CancellationToken ct = default)
    {
        if (IsStaffCaller(scope)) return await CanStaffManageAsync(db, scope, registration, ct);
        if (scope.IsStudent) return scope.PersonId == registration.StudentPersonId;
        if (scope.IsGuardian) return await scope.CanAccessStudentAsync(db, registration.StudentPersonId, GuardianAccess.Financial, ct);
        return false;
    }

    /// <summary>Scoped registration query for lists.</summary>
    public static IQueryable<RegistrationApplication> Scoped(AppDbContext db, IAccessScope scope)
    {
        var query = db.Registrations.AsNoTracking();
        if (scope.IsAcademyWide) return query;
        if (scope.IsBranchScoped)
        {
            var branches = scope.BranchIds.ToList();
            return query.Where(r => branches.Contains(r.BranchId));
        }
        if (scope.IsStudent && scope.PersonId.HasValue)
        {
            var me = scope.PersonId.Value;
            return query.Where(r => r.StudentPersonId == me);
        }
        if (scope.IsGuardian)
        {
            var children = scope.StudentIds(db, GuardianAccess.Financial);
            if (children != null) return query.Where(r => children.Contains(r.StudentPersonId));
        }
        return query.Where(_ => false);
    }

    public static async Task<object> DetailAsync(AppDbContext db, RegistrationApplication r, CancellationToken ct = default) =>
        await DetailAsync(db, r, null, null, ct);

    /// <summary>
    /// Server view of one registration (the app never reconstructs financial state). With a caller, it also lists the
    /// actions that caller can perform now (permission + status + payment state), so the UI only offers what the server
    /// would accept.
    /// </summary>
    public static async Task<object> DetailAsync(AppDbContext db, RegistrationApplication r, IAccessScope? scope, ClaimsPrincipal? user, CancellationToken ct = default,
        IReadOnlyList<FamilyLoginInfo>? provisionedLogins = null)
    {
        // Staff see the family's sign-in usernames (to tell them); the initial password only in the submit response that created it.
        var familyPeople = new List<(Guid PersonId, string Role)> { (r.StudentPersonId, FamilyLoginProvisioner.StudentRole) };
        if (r.GuardianPersonId.HasValue) familyPeople.Add((r.GuardianPersonId.Value, FamilyLoginProvisioner.GuardianRole));
        var familyLogins = provisionedLogins
            ?? (scope != null && (scope.IsAcademyWide || scope.IsBranchScoped) ? await FamilyLoginProvisioner.DescribeAsync(db, familyPeople, ct) : null);
        var student = await db.Persons.AsNoTracking().Where(p => p.Id == r.StudentPersonId).Select(p => new { p.FirstName, p.LastName }).FirstOrDefaultAsync(ct);
        var studentNumber = await db.StudentProfiles.AsNoTracking().Where(sp => sp.PersonId == r.StudentPersonId).Select(sp => sp.StudentNumber).FirstOrDefaultAsync(ct);
        var guardian = r.GuardianPersonId.HasValue
            ? await db.Persons.AsNoTracking().Where(p => p.Id == r.GuardianPersonId.Value).Select(p => new { p.FirstName, p.LastName }).FirstOrDefaultAsync(ct)
            : null;
        var payer = r.PayerPersonId.HasValue
            ? await db.Persons.AsNoTracking().Where(p => p.Id == r.PayerPersonId.Value).Select(p => new { p.FirstName, p.LastName }).FirstOrDefaultAsync(ct)
            : null;
        var teacher = r.TeacherPersonId.HasValue
            ? await db.Persons.AsNoTracking().Where(p => p.Id == r.TeacherPersonId.Value).Select(p => new { p.FirstName, p.LastName }).FirstOrDefaultAsync(ct)
            : null;
        var branchName = await db.Branches.AsNoTracking().Where(b => b.Id == r.BranchId).Select(b => b.Name).FirstOrDefaultAsync(ct);
        var department = await (from c in db.Courses.AsNoTracking()
                                join d in db.Departments.AsNoTracking() on c.DepartmentId equals d.Id
                                where c.Id == r.CourseId
                                select new { id = d.Id, name = d.Name }).FirstOrDefaultAsync(ct);
        var offering = r.CourseOfferingId.HasValue
            ? await db.CourseOfferings.AsNoTracking().Where(o => o.Id == r.CourseOfferingId.Value)
                .Select(o => new { id = o.Id, startDateUtc = o.StartDateUtc, endDateUtc = o.EndDateUtc, sessionCount = o.SessionCount }).FirstOrDefaultAsync(ct)
            : null;
        var schedule = await db.ClassSchedulePatterns.AsNoTracking().Where(sp => sp.ClassGroupId == r.ClassGroupId)
            .Select(sp => new { dayOfWeek = sp.DayOfWeek.ToString(), startTime = sp.StartTime.ToString(@"hh\:mm"), endTime = sp.EndTime.ToString(@"hh\:mm") }).ToListAsync(ct);
        var invoice = r.InvoiceId.HasValue ? await db.Invoices.AsNoTracking().FirstOrDefaultAsync(i => i.Id == r.InvoiceId.Value, ct) : null;
        var installments = invoice == null
            ? new List<Installment>()
            : await db.Installments.AsNoTracking().Where(i => i.InvoiceId == invoice.Id).OrderBy(i => i.InstallmentNumber).ToListAsync(ct);
        var billedTo = invoice == null ? null : await db.BillingAccounts.AsNoTracking().Where(b => b.Id == invoice.BillingAccountId)
            .Select(b => new { ownerType = b.OwnerType.ToString(), ownerPersonId = b.OwnerPersonId }).FirstOrDefaultAsync(ct);
        var pendingAttempt = invoice == null ? null : await db.PaymentTransactions.AsNoTracking()
            .Where(t => t.InvoiceId == invoice.Id && t.Status == PaymentStatus.Pending).OrderByDescending(t => t.CreatedAtUtc)
            .Select(t => new { t.PaymentCode, t.CreatedAtUtc }).FirstOrDefaultAsync(ct);
        var enrollment = r.EnrollmentId.HasValue ? await db.Enrollments.AsNoTracking().FirstOrDefaultAsync(e => e.Id == r.EnrollmentId.Value, ct) : null;
        var waitlist = r.WaitlistEntryId.HasValue ? await db.CourseWaitlistEntries.AsNoTracking().FirstOrDefaultAsync(w => w.Id == r.WaitlistEntryId.Value, ct) : null;
        var contract = r.ContractId.HasValue ? await db.DigitalEnrollmentContracts.AsNoTracking().FirstOrDefaultAsync(c => c.Id == r.ContractId.Value, ct) : null;

        var paymentState = invoice == null
            ? (r.FinalAmount.Rials == 0 ? "NotRequired" : "NotIssued")
            : invoice.Status.ToString();
        var actions = scope == null || user == null ? null : AllowedActions(r, invoice, contract, waitlist, scope, user);
        return new
        {
            id = r.Id,
            registrationNumber = r.ApplicationNumber,
            status = r.Status.ToString(),
            channel = r.Channel.ToString(),
            student = new { id = r.StudentPersonId, fullName = student == null ? null : $"{student.FirstName} {student.LastName}", studentNumber },
            guardian = r.GuardianPersonId.HasValue ? new { id = r.GuardianPersonId, fullName = guardian == null ? null : $"{guardian.FirstName} {guardian.LastName}" } : null,
            payer = r.PayerPersonId.HasValue
                ? new { id = r.PayerPersonId, fullName = payer == null ? null : $"{payer.FirstName} {payer.LastName}", kind = "Guardian" }
                : new { id = (Guid?)r.StudentPersonId, fullName = student == null ? null : $"{student.FirstName} {student.LastName}", kind = "Student" },
            branch = new { id = r.BranchId, name = branchName },
            department,
            course = new { id = r.CourseId, title = r.CourseTitle },
            level = new { id = r.CourseLevelId, title = r.LevelTitle },
            offeringId = r.CourseOfferingId,
            offering,
            @class = new { id = r.ClassGroupId, title = r.ClassTitle },
            teacher = r.TeacherPersonId.HasValue ? new { id = r.TeacherPersonId, fullName = teacher == null ? null : $"{teacher.FirstName} {teacher.LastName}" } : null,
            schedule,
            registeredAtUtc = r.SubmittedAtUtc ?? r.CreatedAtUtc,
            notes = r.Notes,
            familyLogins = familyLogins?.Select(l => new
            {
                personId = l.PersonId,
                role = l.Role,
                fullName = l.FullName,
                username = l.Username,
                isNew = l.IsNew,
                initialPassword = l.InitialPassword
            }),
            pricing = new
            {
                basePriceRials = r.BasePrice.Rials,
                registrationFeeRials = r.RegistrationFee.Rials,
                materialFeeRials = r.MaterialFee.Rials,
                subtotalRials = r.TotalAmount.Rials,
                discountRials = r.DiscountAmount.Rials,
                finalAmountRials = r.FinalAmount.Rials
            },
            discount = new
            {
                kind = r.DiscountKind.ToString(), couponCode = r.CouponCode, reason = r.DiscountReason, authorizedByUserId = r.DiscountAuthorizedByUserId,
                percent = r.DiscountPercent, source = r.DiscountSource, amountRials = r.DiscountAmount.Rials
            },
            paymentPlan = new { plan = r.PaymentPlan.ToString(), installmentCount = r.InstallmentCount },
            invoice = invoice == null ? null : new
            {
                id = invoice.Id,
                invoiceNumber = invoice.InvoiceNumber,
                status = invoice.Status.ToString(),
                totalRials = invoice.TotalAmount.Rials,
                paidRials = invoice.PaidAmount.Rials,
                refundedRials = invoice.RefundedAmount.Rials,
                remainingRials = invoice.RemainingAmount.Rials,
                dueDateUtc = invoice.DueDateUtc,
                billedTo,
                pendingPaymentCode = pendingAttempt?.PaymentCode,
                installments = installments.Select(i => new { number = i.InstallmentNumber, dueDateUtc = i.DueDateUtc, amountRials = i.Amount.Rials, paidRials = i.PaidAmount.Rials, status = i.Status.ToString() })
            },
            paymentState,
            enrollment = enrollment == null ? null : new { id = enrollment.Id, status = enrollment.Status.ToString(), enrolledAtUtc = enrollment.EnrolledAtUtc },
            waitlist = waitlist == null ? null : new { id = waitlist.Id, status = waitlist.Status.ToString(), priority = waitlist.PriorityIndex, offerExpiresAtUtc = waitlist.SeatOfferExpiryUtc },
            contract = contract == null ? null : new
            {
                id = contract.Id, status = contract.Status.ToString(), templateKey = contract.TemplateKey, templateVersion = contract.TemplateVersion, signedAtUtc = contract.SignedAtUtc
            },
            statusReason = r.StatusReason,
            allowedActions = actions,
            history = r.History()
        };
    }

    /// <summary>What the caller may do now; mirrors the server checks of each action.</summary>
    private static List<string> AllowedActions(RegistrationApplication r, Invoice? invoice, DigitalEnrollmentContract? contract, CourseWaitlistEntry? waitlist,
        IAccessScope scope, ClaimsPrincipal user)
    {
        var list = new List<string> { "view" };
        var staff = IsStaffCaller(scope);
        var family = scope.IsStudent || scope.IsGuardian;
        var open = r.Status is RegistrationApplicationStatus.Draft or RegistrationApplicationStatus.Waitlisted
            or RegistrationApplicationStatus.PendingApproval or RegistrationApplicationStatus.PendingPayment;
        var unpaid = invoice == null || invoice.PaidAmount.Rials == 0;
        if (open && unpaid) list.Add("cancel");
        if (staff && r.Status == RegistrationApplicationStatus.PendingApproval && HasPermission(user, AppPermissions.StudentsUpdate))
        {
            list.Add("approve");
            list.Add("reject");
        }
        if (staff && !r.IsTerminal && HasPermission(user, AppPermissions.StudentsUpdate)) list.Add("edit");
        var contractOpen = contract?.Status is ContractStatus.PendingSignature;
        if (contractOpen && !r.IsTerminal) { list.Add("sign_contract"); list.Add("decline_contract"); }
        var payable = invoice != null && invoice.RemainingAmount.Rials > 0
                      && invoice.Status is InvoiceStatus.Issued or InvoiceStatus.PartiallyPaid or InvoiceStatus.Overdue
                      && !r.IsTerminal && contract?.Status is not (ContractStatus.PendingSignature or ContractStatus.Declined);
        if (payable && (HasPermission(user, AppPermissions.FinancePayOnline) || HasPermission(user, AppPermissions.FinanceCollect)) && (family || staff))
            list.Add(invoice!.PaidAmount.Rials > 0 || invoice.Status == InvoiceStatus.PartiallyPaid ? "pay_remaining" : "pay");
        if (invoice != null) list.Add("view_invoice");
        if (r.EnrollmentId.HasValue) list.Add("view_enrollment");
        if (r.Status == RegistrationApplicationStatus.Waitlisted && waitlist?.Status == WaitlistStatus.OfferedSeat) list.Add("accept_waitlist_offer");
        return list;
    }

    // ── Phase 4: contract ────────────────────────────────────────────────────────────────────

    /// <summary>Template key of the registration contract (a <c>FormTemplate</c>; its DescriptionFa is the contract text).</summary>
    public const string ContractTemplateKey = "registration_contract";

    /// <summary>
    /// Contract rule (docs/registration-domain-decision.md §17): required when the tenant has an active
    /// <c>registration_contract</c> template. Generated at submit from the highest active version (terms + version
    /// snapshot), linked to the registration, and must be Signed before the registration becomes Approved (enrollment).
    /// Online payment is refused until it is signed; counter payments are still recorded (the approval then waits).
    /// </summary>
    private static async Task<RegistrationError?> GenerateContractAsync(AppDbContext db, RegistrationApplication registration, RegistrationClassContext ctx, DateTime utcNow, CancellationToken ct)
    {
        var template = await db.FormTemplates.AsNoTracking()
            .Where(t => t.Key == ContractTemplateKey && t.IsActive)
            .OrderByDescending(t => t.Version)
            .FirstOrDefaultAsync(ct);
        if (template == null) return null;
        var student = await db.Persons.AsNoTracking().Where(p => p.Id == registration.StudentPersonId)
            .Select(p => new { p.FirstName, p.LastName, p.NationalCode }).FirstOrDefaultAsync(ct)
            ?? db.Persons.Local.Where(p => p.Id == registration.StudentPersonId).Select(p => new { p.FirstName, p.LastName, p.NationalCode }).FirstOrDefault();
        var teacher = registration.TeacherPersonId.HasValue
            ? await db.Persons.AsNoTracking().Where(p => p.Id == registration.TeacherPersonId.Value).Select(p => p.FirstName + " " + p.LastName).FirstOrDefaultAsync(ct)
            : null;
        var created = DigitalEnrollmentContract.CreateForRegistration(registration.TenantId, registration.Id, registration.StudentPersonId, ctx.Course.Id,
            registration.ApplicationNumber, template.Key, template.Version, template.DescriptionFa ?? template.TitleFa,
            student == null ? string.Empty : $"{student.FirstName} {student.LastName}", student?.NationalCode, registration.ClassTitle, teacher,
            registration.TotalAmount.Rials, registration.DiscountAmount.Rials, registration.FinalAmount.Rials, utcNow);
        if (created.IsFailure) return FromDomain(created.Error);
        db.DigitalEnrollmentContracts.Add(created.Value);
        var linked = registration.LinkContract(created.Value.Id);
        if (linked.IsFailure) return FromDomain(linked.Error);
        registration.RecordEvent(null, utcNow, $"contract_generated:{template.Key}:v{template.Version}");
        return null;
    }

    private static async Task<bool> ContractSatisfiedAsync(AppDbContext db, RegistrationApplication registration, CancellationToken ct)
    {
        if (!registration.ContractId.HasValue) return true;
        // The tracked entity first (a signature in this unit of work is not saved yet), then the database.
        var status = db.DigitalEnrollmentContracts.Local.Where(c => c.Id == registration.ContractId.Value).Select(c => (ContractStatus?)c.Status).FirstOrDefault()
                     ?? await db.DigitalEnrollmentContracts.Where(c => c.Id == registration.ContractId.Value).Select(c => (ContractStatus?)c.Status).FirstOrDefaultAsync(ct);
        return status == ContractStatus.Signed;
    }

    private static async Task CancelContractAsync(AppDbContext db, RegistrationApplication registration, string reason, DateTime utcNow, CancellationToken ct)
    {
        if (!registration.ContractId.HasValue) return;
        var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == registration.ContractId.Value, ct);
        contract?.CancelRegistrationContract(reason, utcNow); // a signed contract stays signed (historical fact)
    }

    public static async Task<IResult> ContractAsync(AppDbContext db, IAccessScope scope, Guid id, CancellationToken ct = default)
    {
        var registration = await db.Registrations.AsNoTracking().FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanActAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (!registration.ContractId.HasValue)
            return new RegistrationError("contract.not_required", "برای این ثبت‌نام قراردادی لازم نیست", 404).ToHttp();
        var c = await db.DigitalEnrollmentContracts.AsNoTracking().FirstAsync(x => x.Id == registration.ContractId.Value, ct);
        return Results.Ok(ContractView(c));
    }

    /// <summary>
    /// Sign (once). Families sign for themselves (student = self, adults only; guardian = linked with financial access);
    /// staff in the branch record an in-person signature of the guardian (or adult student). A signed contract cannot be
    /// changed by anyone (409); other families get 404. Signing may complete the approval (payment already covered).
    /// </summary>
    public static async Task<IResult> SignContractAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, Guid id, SignRegistrationContractDto dto, CancellationToken ct = default)
    {
        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanActAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (!registration.ContractId.HasValue)
            return new RegistrationError("contract.not_required", "برای این ثبت‌نام قراردادی لازم نیست", 404).ToHttp();
        var signer = await ResolveSignerAsync(db, scope, user, registration, ct);
        if (signer.IsFailure) return signer.Error!.ToHttp();

        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;
        await LockRowAsync(db, "registration", registration.Id, ct);
        await db.Entry(registration).ReloadAsync(ct);
        var contract = await db.DigitalEnrollmentContracts.FirstAsync(c => c.Id == registration.ContractId!.Value, ct);
        await db.Entry(contract).ReloadAsync(ct);
        var signed = contract.SignRegistrationContract(dto.SignatureBase64 ?? string.Empty, signer.Value, scope.UserId, now);
        if (signed.IsFailure) return FromDomain(signed.Error).ToHttp();
        registration.RecordEvent(scope.UserId, now, "contract_signed");
        await CompleteApprovalAsync(db, registration, null, scope.UserId, now, ct);
        db.OutboxMessages.Add(Outbox(registration, "contract.signed", now));
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Results.Ok(new { contract = ContractView(contract), registration = await DetailAsync(db, registration, ct) });
    }

    public static async Task<IResult> DeclineContractAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, Guid id, string? reason, CancellationToken ct = default)
    {
        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanActAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (!registration.ContractId.HasValue)
            return new RegistrationError("contract.not_required", "برای این ثبت‌نام قراردادی لازم نیست", 404).ToHttp();
        var signer = await ResolveSignerAsync(db, scope, user, registration, ct);
        if (signer.IsFailure) return signer.Error!.ToHttp();
        var contract = await db.DigitalEnrollmentContracts.FirstAsync(c => c.Id == registration.ContractId.Value, ct);
        var declined = contract.DeclineRegistrationContract(reason, signer.Value, now);
        if (declined.IsFailure) return FromDomain(declined.Error).ToHttp();
        registration.RecordEvent(scope.UserId, now, "contract_declined");
        await db.SaveChangesAsync(ct);
        return Results.Ok(new { contract = ContractView(contract), registration = await DetailAsync(db, registration, ct) });
    }

    private static async Task<RegistrationResult<Guid>> ResolveSignerAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, RegistrationApplication registration, CancellationToken ct)
    {
        if (IsStaffCaller(scope))
        {
            if (!HasPermission(user, AppPermissions.StudentsUpdate) && !HasPermission(user, AppPermissions.StudentsCreate))
                return new RegistrationError("contract.forbidden", "مجوز ثبت امضای قرارداد را ندارید", 403);
            return registration.GuardianPersonId ?? registration.StudentPersonId;
        }
        if (scope.IsGuardian && scope.PersonId.HasValue) return scope.PersonId.Value;
        if (scope.IsStudent && scope.PersonId == registration.StudentPersonId)
        {
            var birth = await db.Persons.Where(p => p.Id == registration.StudentPersonId).Select(p => p.BirthDateUtc).FirstOrDefaultAsync(ct);
            if (birth.HasValue && RegistrationEligibility.AgeInYears(birth.Value, DateTime.UtcNow) < 18)
                return new RegistrationError("contract.guardian_signature_required", "قرارداد هنرجوی زیر ۱۸ سال را ولی امضا می‌کند", 403);
            return registration.StudentPersonId;
        }
        return new RegistrationError("contract.forbidden", "شما مجاز به امضای این قرارداد نیستید", 403);
    }

    private static object ContractView(DigitalEnrollmentContract c) => new
    {
        id = c.Id,
        registrationId = c.RegistrationId,
        trackingCode = c.ContractTrackingCode,
        status = c.Status.ToString(),
        templateKey = c.TemplateKey,
        templateVersion = c.TemplateVersion,
        terms = c.TermsAndConditionsText,
        className = c.ClassName,
        teacherName = c.TeacherName,
        finalPayableRials = c.FinalPayableRials,
        signerPersonId = c.SignerPersonId,
        signedAtUtc = c.SignedAtUtc,
        declinedAtUtc = c.DeclinedAtUtc,
        statusReason = c.StatusReason,
        sha256Seal = c.Sha256IntegrityHash
    };

    // ── Phase 4: edit ────────────────────────────────────────────────────────────────────────

    /// <summary>Fields the edit command accepts; anything else in the body is an immutable field (409).</summary>
    public static readonly string[] EditableFields = ["notes", "paymentPlan", "installmentCount"];

    /// <summary>
    /// Server-backed registration edit (replaces the legacy local-only save). Staff with <c>students.update</c> in the
    /// registration's branch. Notes: any non-terminal state. Payment plan / installment count: only while no invoice
    /// exists (Waitlisted / PendingApproval) — the price and discount snapshot stay as they are, the plan is rebuilt by the
    /// server. Class, course, price, discount, invoice, payment and enrollment are never editable (409). Every change is
    /// in the registration history and the audit log.
    /// </summary>
    public static async Task<IResult> EditAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, IClock clock, Guid id, JsonElement body, CancellationToken ct = default)
    {
        if (body.ValueKind != JsonValueKind.Object)
            return new RegistrationError("registration.edit_invalid", "بدنه درخواست نامعتبر است", 400).ToHttp();
        var immutable = body.EnumerateObject().Select(p => p.Name).Where(n => !EditableFields.Contains(n, StringComparer.OrdinalIgnoreCase)).ToList();
        if (immutable.Count > 0)
            return new RegistrationError("registration.not_editable", "این فیلدها قابل ویرایش نیستند: " + string.Join(", ", immutable), 409, new { fields = immutable }).ToHttp();
        var dto = body.Deserialize<EditRegistrationDto>(new JsonSerializerOptions(JsonSerializerDefaults.Web)) ?? new EditRegistrationDto(null, null, null);

        var now = clock.UtcNow;
        var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == id, ct);
        if (registration == null || !await CanStaffManageAsync(db, scope, registration, ct))
            return new RegistrationError("registration.not_found", "ثبت‌نام یافت نشد", 404).ToHttp();
        if (registration.IsTerminal)
            return new RegistrationError("registration.not_editable", "ثبت‌نام لغو یا ردشده قابل ویرایش نیست", 409).ToHttp();

        bool Has(string name) => body.EnumerateObject().Any(p => string.Equals(p.Name, name, StringComparison.OrdinalIgnoreCase));
        if (Has("notes"))
        {
            var notes = registration.UpdateNotes(dto.Notes, scope.UserId, now);
            if (notes.IsFailure) return FromDomain(notes.Error).ToHttp();
        }
        if (Has("paymentPlan") || Has("installmentCount"))
        {
            var plan = Has("paymentPlan") ? ParsePlan(dto.PaymentPlan) : registration.PaymentPlan;
            if (plan == null) return new RegistrationError("registration.payment_plan_invalid", "روش پرداخت نامعتبر است", 400).ToHttp();
            var count = plan == RegistrationPaymentPlan.Installments ? (dto.InstallmentCount ?? registration.InstallmentCount) : 1;
            var ctx = await RegistrationEligibility.LoadClassAsync(db, registration.ClassGroupId, ct);
            if (ctx.IsFailure) return ctx.Error!.ToHttp();
            if (plan == RegistrationPaymentPlan.Installments)
            {
                if (!ctx.Value.Course.AllowInstallment)
                    return new RegistrationError("registration.installments_not_allowed", "پرداخت اقساطی برای این دوره مجاز نیست", 422).ToHttp();
                var built = RegistrationPricing.BuildInstallmentPlan(registration.FinalAmount, count, now);
                if (built.IsFailure) return built.Error!.ToHttp();
            }
            if (plan == RegistrationPaymentPlan.PayLater && !HasPermission(user, AppPermissions.FinanceInvoicesManage))
                return new RegistrationError("registration.pay_later_forbidden", "پرداخت بعدی فقط با تأیید کارمند مالی ممکن است", 403).ToHttp();
            var snapshot = new RegistrationPriceSnapshot(registration.BasePrice, registration.RegistrationFee, registration.MaterialFee, registration.DiscountAmount,
                registration.DiscountKind, registration.CouponId, registration.CouponCode, registration.DiscountReason, registration.DiscountAuthorizedByUserId,
                plan.Value, count, registration.DiscountPercent, registration.DiscountSource);
            var changed = registration.ChangePricing(snapshot, scope.UserId, now);
            if (changed.IsFailure) return FromDomain(changed.Error).ToHttp();
        }
        await db.SaveChangesAsync(ct);
        return Results.Ok(await DetailAsync(db, registration, ct));
    }

    /// <summary>Row lock for the critical section (PostgreSQL only; the in-memory test provider is single-threaded per call).</summary>
    public static async Task LockRowAsync(AppDbContext db, string table, Guid id, CancellationToken ct, string keyColumn = "Id")
    {
        if (!db.Database.IsRelational() || db.Database.CurrentTransaction == null) return;
        // Table/column names are compile-time constants from this class, never user input.
        await db.Database.ExecuteSqlRawAsync($"SELECT 1 FROM \"{table}\" WHERE \"{keyColumn}\" = {{0}} FOR UPDATE", new object[] { id }, ct);
    }

    private static OutboxMessage Outbox(RegistrationApplication r, string eventType, DateTime utcNow) => new()
    {
        TenantId = r.TenantId,
        EventType = eventType,
        OccurredAtUtc = utcNow,
        Payload = JsonSerializer.Serialize(new
        {
            registrationId = r.Id,
            registrationNumber = r.ApplicationNumber,
            status = r.Status.ToString(),
            studentPersonId = r.StudentPersonId,
            classGroupId = r.ClassGroupId,
            branchId = r.BranchId,
            invoiceId = r.InvoiceId,
            enrollmentId = r.EnrollmentId,
            finalAmountRials = r.FinalAmount.Rials
        })
    };

    private static RegistrationError? ToError(Result result) => result.IsFailure ? FromDomain(result.Error) : null;

    private static RegistrationError FromDomain(Error error) => error.Type switch
    {
        ErrorType.NotFound => new RegistrationError(error.Code, error.Message, 404),
        ErrorType.Conflict => new RegistrationError(error.Code, error.Message, 409),
        ErrorType.Forbidden => new RegistrationError(error.Code, error.Message, 403),
        _ => new RegistrationError(error.Code, error.Message, 400)
    };
}
