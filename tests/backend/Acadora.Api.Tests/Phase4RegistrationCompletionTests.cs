using System.Net;
using System.Text.Json;
using System.Text.RegularExpressions;
using Acadora.Api.Registration;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Deterministic Phase 4 additions on top of <see cref="Phase3Data"/>: an accountant (finance.refund), a family F
/// (guardian GF → children F1 enrolled + F2), a look-alike student (same surname + mobile as F1, no guardian link), a
/// guardian linked to F2 without financial access, referral codes (valid / own family / exhausted) and roomy classes.
/// </summary>
public sealed class Phase4Data
{
    public Phase3Data P3 { get; init; } = null!;
    public Guid GuardianF, ChildF1, ChildF2, LookAlike, GuardianNoFinance;
    public Guid ClassP4, ClassP4b, ClassP4Free, ClassP4Wait, ClassP4Sibling;
    public Guid WaitSeatEnrollment;
    public const string ReferralValid = "P4REF10";
    public const string ReferralOwnFamily = "P4REFOWN";
    public const string ReferralExhausted = "P4REFMAX";

    public static async Task<Phase4Data> SeedAsync(IServiceProvider services)
    {
        var p3 = await Phase3Data.SeedAsync(services);
        var d = new Phase4Data { P3 = p3 };
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var t = p3.TenantA;
        var now = DateTime.UtcNow;
        var roles = await db.Roles.IgnoreQueryFilters().Where(r => r.TenantId == t).ToDictionaryAsync(r => r.Name, r => r.Id);

        Guid Person(string first, string last, PersonType type, string? mobile = null)
        {
            var p = Acadora.Modules.Core.Domain.Person.Create(t, first, last, type, PhoneNumber.Create(mobile ?? "0915" + Random.Shared.Next(1000000, 9999999)).Value,
                birthDateUtc: type == PersonType.Student ? now.AddYears(-20) : null).Value;
            db.Persons.Add(p);
            if (type == PersonType.Student)
            {
                var profile = StudentProfile.Create(t, p.Id, StudentStatus.Active).Value;
                profile.AssignHomeBranch(p3.BranchA);
                db.StudentProfiles.Add(profile);
            }
            return p.Id;
        }

        d.GuardianF = Person("ولی", "خانواده‌اف", PersonType.Guardian);
        d.ChildF1 = Person("فرزند۱", "خانواده‌اف", PersonType.Student, "09157770001");
        d.ChildF2 = Person("فرزند۲", "خانواده‌اف", PersonType.Student);
        d.LookAlike = Person("مشابه", "خانواده‌اف", PersonType.Student, "09157770001"); // same surname + mobile, NOT a sibling
        d.GuardianNoFinance = Person("ولی", "بدون‌دسترسی‌مالی", PersonType.Guardian);
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianF, d.ChildF1, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianF, d.ChildF2, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianNoFinance, d.ChildF2, "Uncle", financialAccess: false));

        Guid Class(string code, int capacity, Guid? offering, Guid level)
        {
            var c = ClassGroup.Create(t, p3.BranchA, level, p3.TeacherA, "کلاس " + code, code, 1, capacity, now.AddDays(7), courseOfferingId: offering).Value;
            db.ClassGroups.Add(c);
            return c.Id;
        }
        d.ClassP4 = Class("P4-A", 60, p3.OfferingA, p3.LevelMain);
        d.ClassP4b = Class("P4-B", 60, p3.OfferingA, p3.LevelMain);
        d.ClassP4Sibling = Class("P4-SIB", 60, p3.OfferingA, p3.LevelMain);
        d.ClassP4Wait = Class("P4-WAIT", 1, p3.OfferingA, p3.LevelMain);
        var freeCourse = Acadora.Modules.Academic.Domain.Course.Create(t, "کارگاه رایگان P4", "P4-FREE", allowOnlineRegistration: true).Value;
        var freeLevel = CourseLevel.Create(t, freeCourse.Id, "سطح رایگان", "P4-FREE-L", 1, 4, Money.Zero).Value;
        db.Courses.Add(freeCourse);
        db.CourseLevels.Add(freeLevel);
        d.ClassP4Free = Class("P4-FREE", 60, null, freeLevel.Id);

        // F1 is actively enrolled (sibling rule input); the waitlist class seat is held by a legacy enrollment.
        var f1 = Enrollment.Create(t, d.ChildF1, d.ClassP4Sibling, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        f1.Confirm();
        var holder = Enrollment.Create(t, p3.StudentC, d.ClassP4Wait, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        holder.Confirm();
        db.Enrollments.AddRange(f1, holder);
        d.WaitSeatEnrollment = holder.Id;

        db.ReferralCodes.Add(ReferralCode.Generate(t, p3.GuardianB, ReferralValid, 10m).Value);
        db.ReferralCodes.Add(ReferralCode.Generate(t, d.GuardianF, ReferralOwnFamily, 10m).Value);
        var exhausted = ReferralCode.Generate(t, p3.GuardianB, ReferralExhausted, 10m, maxUsages: 1).Value;
        exhausted.RecordUsage();
        db.ReferralCodes.Add(exhausted);

        void User(Guid person, string username, string role) =>
            db.Users.Add(AppUser.Create(t, person, username, hasher.HashPassword(Phase3Data.Password), roleIds: new[] { roles[role] }).Value);
        User(Person("حسابدار", "P4", PersonType.Staff), "p4_accountant", "Accountant");
        User(d.GuardianF, "p4_guardian_f", "Guardian");
        User(d.GuardianNoFinance, "p4_guardian_nofin", "Guardian");
        User(d.ChildF1, "p4_child_f1", "Student");

        await db.SaveChangesAsync();
        return d;
    }
}

public sealed class Phase4Fixture : IAsyncLifetime
{
    public AcadoraApiTestFactory Factory { get; } = new();
    public Phase4Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        Api = new Phase3Api(Factory.CreateClient());
        Data = await Phase4Data.SeedAsync(Factory.Services);
    }

    public Task DisposeAsync() => Factory.DisposeAsync().AsTask();
    public AppDbContext Db(IServiceScope scope) => scope.ServiceProvider.GetRequiredService<AppDbContext>();
}

/// <summary>Shared helpers for the Phase 4 suites.</summary>
public static class Phase4Api
{
    public static Guid Id(JsonElement e, params string[] path)
    {
        foreach (var p in path) e = e.GetProperty(p);
        return e.GetGuid();
    }

    public static string Str(JsonElement e, params string[] path)
    {
        foreach (var p in path) e = e.GetProperty(p);
        return e.GetString()!;
    }

    public static long Long(JsonElement e, params string[] path)
    {
        foreach (var p in path) e = e.GetProperty(p);
        return e.GetInt64();
    }

    public static Task<HttpResponseMessage> InitiateAsync(Phase3Api api, string user, Guid invoiceId, long amountRials = 0, string? key = null) =>
        api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", user,
            new { invoiceId, amountRials, gateway = "SANDBOX", idempotencyKey = key ?? Guid.NewGuid().ToString() });

    public static Task<HttpResponseMessage> VerifyAsync(Phase3Api api, string user, string paymentCode, string? refId = null) =>
        api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", user, new { paymentCode, refId = refId ?? "TRK-P4" });

    public static Task<HttpResponseMessage> RefundAsync(Phase3Api api, string user, object body, string? key = null) =>
        api.SendAsync(HttpMethod.Post, "/api/v1/finance/refunds", user, body, key ?? Guid.NewGuid().ToString());
}

/// <summary>
/// Phase 4 — Registration Completion, B2C &amp; Financial Integrity (prompt §61–§66). Out-of-scope objects are 404, missing
/// capability 403, business rules 409/422; money is always the server's.
/// </summary>
public class Phase4RegistrationCompletionTests : IClassFixture<Phase4Fixture>
{
    private readonly Phase4Fixture _f;
    private Phase4Data D => _f.Data;
    private Phase3Data P3 => _f.Data.P3;
    private Phase3Api Api => _f.Api;

    public Phase4RegistrationCompletionTests(Phase4Fixture fixture) => _f = fixture;

    private async Task<Guid> NewStudentAsync(string last, Guid? guardian = null, bool guardianFinancial = true)
    {
        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var p = Person.Create(P3.TenantA, "هنرجو", last, PersonType.Student, PhoneNumber.Create("0916" + Random.Shared.Next(1000000, 9999999)).Value,
            birthDateUtc: DateTime.UtcNow.AddYears(-20)).Value;
        var profile = StudentProfile.Create(P3.TenantA, p.Id, StudentStatus.Active).Value;
        profile.AssignHomeBranch(P3.BranchA);
        db.Persons.Add(p);
        db.StudentProfiles.Add(profile);
        if (guardian.HasValue) db.GuardianStudentLinks.Add(GuardianStudentLink.Create(P3.TenantA, guardian.Value, p.Id, "Parent", financialAccess: guardianFinancial));
        await db.SaveChangesAsync();
        return p.Id;
    }

    /// <summary>Registers (receptionist A) and pays the full invoice at the counter → Approved registration with a paid invoice.</summary>
    private async Task<(JsonElement Registration, Guid InvoiceId)> PaidRegistrationAsync(Guid student, Guid cls)
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, cls)), HttpStatusCode.Created);
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        await Api.PayCounterAsync(invoiceId, Phase4Api.Long(reg, "pricing", "finalAmountRials"));
        return (reg, invoiceId);
    }

    // ─────────────────────────────── P0 Refund ───────────────────────────────

    [Fact]
    public async Task Refund_Valid_Allowed_ReducesNetPaid_KeepsHistory_AndDoesNotCancelEnrollment()
    {
        var student = await NewStudentAsync("استرداد");
        var (reg, invoiceId) = await PaidRegistrationAsync(student, D.ClassP4);
        var res = await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 10_000_000L, reason = "انصراف جزئی" });
        var body = await Phase3Api.JsonAsync(res);
        Assert.Equal(Phase3Data.OfferingARials - 10_000_000, Phase4Api.Long(body, "invoice", "netPaidRials"));
        Assert.Equal(10_000_000, Phase4Api.Long(body, "invoice", "refundedRials"));
        Assert.Equal("PartiallyPaid", Phase4Api.Str(body, "invoice", "status"));

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        // History preserved: the counter payment still exists, a refund record + a ledger debit were appended.
        Assert.True(await db.PaymentTransactions.AnyAsync(t => t.InvoiceId == invoiceId && t.Status == PaymentStatus.Verified));
        Assert.Single(await db.RefundRecords.Where(r => r.InvoiceId == invoiceId).ToListAsync());
        var invoice = await db.Invoices.SingleAsync(i => i.Id == invoiceId);
        Assert.Contains(await db.AccountLedgerEntries.Where(e => e.BillingAccountId == invoice.BillingAccountId).ToListAsync(),
            e => e.Category == LedgerCategory.Refund && e.EntryType == LedgerEntryType.Debit && e.Amount.Rials == 10_000_000);
        // Refund ≠ cancellation: registration stays Approved, enrollment stays Confirmed.
        var registration = await db.Registrations.SingleAsync(r => r.Id == Phase4Api.Id(reg, "id"));
        Assert.Equal(RegistrationApplicationStatus.Approved, registration.Status);
        Assert.Equal(EnrollmentStatus.Confirmed, (await db.Enrollments.SingleAsync(e => e.Id == registration.EnrollmentId)).Status);
    }

    [Fact]
    public async Task Refund_MoreThanPaid_Denied_AndFullRefundMarksRefunded()
    {
        var student = await NewStudentAsync("استردادکامل");
        var (_, invoiceId) = await PaidRegistrationAsync(student, D.ClassP4);
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = Phase3Data.OfferingARials + 1, reason = "بیش از پرداخت" }),
            HttpStatusCode.Conflict, "refund.limit_exceeded");
        var full = await Phase3Api.JsonAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = Phase3Data.OfferingARials, reason = "استرداد کامل" }));
        Assert.Equal("Refunded", Phase4Api.Str(full, "invoice", "status"));
        Assert.Equal(0, Phase4Api.Long(full, "invoice", "netPaidRials"));
        // Total refunded can never exceed total captured.
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 1L, reason = "یک ریال دیگر" }),
            HttpStatusCode.Conflict, "refund.limit_exceeded");
    }

    [Fact]
    public async Task Refund_SameCommandTwice_OneLogicalRefund_KeyReuseWithOtherBody_Conflict()
    {
        var student = await NewStudentAsync("استردادتکراری");
        var (_, invoiceId) = await PaidRegistrationAsync(student, D.ClassP4);
        var key = "refund-" + Guid.NewGuid();
        var first = await Phase3Api.JsonAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 5_000_000L, reason = "تکراری" }, key));
        var second = await Phase3Api.JsonAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 5_000_000L, reason = "تکراری" }, key));
        Assert.Equal(Phase4Api.Id(first, "id"), Phase4Api.Id(second, "id"));
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 6_000_000L, reason = "تکراری" }, key),
            HttpStatusCode.Conflict, "refund.idempotency_conflict");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/finance/refunds", "p4_accountant", new { invoiceId, amountRials = 1L, reason = "بدون کلید" }),
            HttpStatusCode.BadRequest, "refund.idempotency_required");

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        Assert.Single(await db.RefundRecords.Where(r => r.InvoiceId == invoiceId).ToListAsync());
        Assert.Equal(5_000_000, (await db.Invoices.SingleAsync(i => i.Id == invoiceId)).RefundedAmount.Rials);
    }

    [Fact]
    public async Task Refund_DeletedOrForeignOrOverRefundedPayment_Denied()
    {
        var student = await NewStudentAsync("پرداخت‌حذفی");
        var (_, invoiceId) = await PaidRegistrationAsync(student, D.ClassP4);
        var other = await NewStudentAsync("پرداخت‌دیگر");
        var (_, otherInvoiceId) = await PaidRegistrationAsync(other, D.ClassP4b);
        Guid paymentId, otherPaymentId;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            paymentId = (await db.PaymentTransactions.FirstAsync(t => t.InvoiceId == invoiceId)).Id;
            otherPaymentId = (await db.PaymentTransactions.FirstAsync(t => t.InvoiceId == otherInvoiceId)).Id;
        }
        // Payment of another invoice.
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 1_000_000L, reason = "پرداخت دیگر", paymentTransactionId = otherPaymentId }),
            HttpStatusCode.Conflict, "refund.invalid_refund");
        // Per-payment cap.
        await Phase3Api.JsonAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = Phase3Data.OfferingARials - 1_000_000, reason = "بخش اول", paymentTransactionId = paymentId }));
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 2_000_000L, reason = "بیش از این پرداخت", paymentTransactionId = paymentId }),
            HttpStatusCode.Conflict, "refund.limit_exceeded");
        // Deleted payment.
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var tx = await db.PaymentTransactions.FirstAsync(t => t.Id == paymentId);
            tx.SoftDelete(DateTime.UtcNow);
            await db.SaveChangesAsync();
        }
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId, amountRials = 500_000L, reason = "پرداخت حذف‌شده", paymentTransactionId = paymentId }),
            HttpStatusCode.Conflict, "refund.invalid_refund");
    }

    [Fact]
    public async Task Refund_UnrelatedInvoice_Denied_NotFound()
    {
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId = Guid.NewGuid(), amountRials = 1_000L, reason = "ناموجود" }),
            HttpStatusCode.NotFound, "refund.invoice_not_found");
        // Tenant B invoice is never reachable from tenant A.
        Guid tenantBInvoice;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var tenantB = (await db.ClassGroups.IgnoreQueryFilters().SingleAsync(c => c.Id == P3.TenantBClass)).TenantId;
            var account = BillingAccount.Create(tenantB, BillingAccountOwnerType.Student, Guid.NewGuid(), "TB").Value;
            var inv = Invoice.Create(tenantB, account.Id, account.OwnerPersonId, "INV-TB-" + Guid.NewGuid().ToString("N")[..6]).Value;
            inv.AddItem("x", Money.FromTomans(1_000));
            inv.Issue(DateTime.UtcNow.AddDays(1));
            inv.RecordPayment(Money.FromTomans(1_000), DateTime.UtcNow);
            db.BillingAccounts.Add(account);
            db.Invoices.Add(inv);
            await db.SaveChangesAsync();
            tenantBInvoice = inv.Id;
        }
        await Phase3Api.AssertErrorAsync(await Phase4Api.RefundAsync(Api, "p4_accountant", new { invoiceId = tenantBInvoice, amountRials = 1_000L, reason = "مستاجر دیگر" }),
            HttpStatusCode.NotFound, "refund.invoice_not_found");
    }

    [Theory]
    [InlineData("p3_recep_a")]
    [InlineData("p3_bm_a")]
    [InlineData("p3_manager")]
    [InlineData("p3_teacher_a")]
    [InlineData("p3_student_a")]
    [InlineData("p3_guardian_a")]
    public async Task Refund_ByRoleWithoutFinanceRefund_Forbidden(string username)
    {
        var res = await Phase4Api.RefundAsync(Api, username, new { invoiceId = Guid.NewGuid(), amountRials = 1_000L, reason = "بدون مجوز" });
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);
    }

    // ─────────────────────────────── P1 B2C ───────────────────────────────

    [Fact]
    public async Task B2C_StudentSelf_Allowed_AnotherStudent_Denied()
    {
        var own = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassP4, paymentPlan = "Full" }), HttpStatusCode.Created);
        Assert.Equal(P3.StudentA, Phase4Api.Id(own, "student", "id"));
        Assert.Equal("Student", Phase4Api.Str(own, "channel"));
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { studentPersonId = P3.StudentB, classGroupId = D.ClassP4b, paymentPlan = "Full" }),
            HttpStatusCode.NotFound, "registration.student_not_found");
        // Choosing a payer is not a student self-service decision.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassP4b, paymentPlan = "Full", payerGuardianPersonId = P3.GuardianB }),
            HttpStatusCode.Forbidden, "registration.unauthorized_payer");
    }

    [Fact]
    public async Task B2C_Guardian_LinkedChild_Allowed_WithFamilyPayer_UnrelatedChild_Denied()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p4_guardian_f", Phase3Api.Existing(D.ChildF2, D.ClassP4)), HttpStatusCode.Created);
        Assert.Equal("Guardian", Phase4Api.Str(reg, "payer", "kind"));
        Assert.Equal(D.GuardianF, Phase4Api.Id(reg, "payer", "id"));
        Assert.Equal("Family", Phase4Api.Str(reg, "invoice", "billedTo", "ownerType"));
        Assert.Equal(D.GuardianF, Phase4Api.Id(reg, "invoice", "billedTo", "ownerPersonId"));
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p4_guardian_f", Phase3Api.Existing(P3.StudentB, D.ClassP4)),
            HttpStatusCode.NotFound, "registration.student_not_found");
        // A guardian linked without financial access cannot create a financial obligation for the child.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p4_guardian_nofin", Phase3Api.Existing(D.ChildF2, D.ClassP4b)),
            HttpStatusCode.NotFound, "registration.student_not_found");
    }

    [Fact]
    public async Task B2C_OnlineCheckout_ServerPrice_ClientAmountIgnored_PaymentApprovesAndEnrolls_RepeatedCallbackIdempotent()
    {
        var student = await NewStudentAsync("آنلاین", guardian: P3.GuardianA);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        Assert.Equal("PendingPayment", Phase4Api.Str(reg, "status"));
        // Server price: offering subtotal minus the server-chosen discount (guardian A's other children make this a sibling case).
        Assert.Equal(Phase3Data.OfferingARials, Phase4Api.Long(reg, "pricing", "subtotalRials"));
        var final = Phase4Api.Long(reg, "pricing", "finalAmountRials");
        Assert.Equal(Phase3Data.OfferingARials - Phase4Api.Long(reg, "pricing", "discountRials"), final);
        Assert.Equal(final, Phase4Api.Long(reg, "invoice", "totalRials"));
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");

        // The family tries to pay 1,000 rials: the server charges what is due (full invoice), not the client's amount.
        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", invoiceId, amountRials: 1_000));
        Assert.Equal(final, Phase4Api.Long(init, "amountRials"));
        var code = Phase4Api.Str(init, "paymentCode");
        Assert.False(string.IsNullOrWhiteSpace(Phase4Api.Str(init, "redirectUrl")));

        // A second attempt while the first is live is refused (no parallel overpayment).
        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", invoiceId), HttpStatusCode.Conflict, "payment.pending_exists");

        for (var i = 0; i < 3; i++)
        {
            var verify = await Phase3Api.JsonAsync(await Phase4Api.VerifyAsync(Api, "p3_guardian_a", code));
            Assert.Equal("PaymentSucceeded", Phase4Api.Str(verify, "paymentState"));
            Assert.Equal("Approved", Phase4Api.Str(verify, "registrationStatus"));
        }
        var after = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_guardian_a"));
        Assert.Equal("Approved", Phase4Api.Str(after, "status"));
        Assert.Equal(final, Phase4Api.Long(after, "invoice", "paidRials")); // one financial effect
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            Assert.Equal(1, await db.Enrollments.CountAsync(e => e.StudentPersonId == student && e.ClassGroupId == D.ClassP4));
            var settled = await db.PaymentTransactions.Where(t => t.InvoiceId == invoiceId && t.Status == PaymentStatus.Verified).ToListAsync();
            Assert.Single(settled);
            // The family account is shared by the guardian's invoices: count the ledger credits of this payment only.
            Assert.Equal(1, await db.AccountLedgerEntries.CountAsync(e => e.ReferenceId == settled[0].Id && e.Category == LedgerCategory.Payment));
        }
        // Paying a settled invoice again is refused.
        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", invoiceId), HttpStatusCode.Conflict, "payment.already_paid_or_not_payable");
    }

    [Fact]
    public async Task B2C_PaymentFailure_RegistrationStaysPending_RetryWithNewAttemptSucceeds()
    {
        var student = await NewStudentAsync("ناموفق", guardian: P3.GuardianA);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(student, D.ClassP4b)), HttpStatusCode.Created);
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", invoiceId));
        var failed = await Phase4Api.VerifyAsync(Api, "p3_guardian_a", Phase4Api.Str(init, "paymentCode"), "SANDBOX-DECLINED");
        Assert.Equal(HttpStatusCode.PaymentRequired, failed.StatusCode);
        var failedBody = await Phase3Api.JsonAsync(failed, HttpStatusCode.PaymentRequired);
        Assert.Equal("PaymentFailed", Phase4Api.Str(failedBody, "paymentState"));

        var pending = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_guardian_a"));
        Assert.Equal("PendingPayment", Phase4Api.Str(pending, "status"));
        Assert.Equal(JsonValueKind.Null, pending.GetProperty("enrollment").ValueKind);
        Assert.Contains("pay", pending.GetProperty("allowedActions").EnumerateArray().Select(a => a.GetString()));

        // A declined attempt is not re-verified into success; a new attempt (new key) is allowed and settles.
        var retry = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", invoiceId));
        Assert.Equal("PaymentSucceeded", Phase4Api.Str(await Phase3Api.JsonAsync(await Phase4Api.VerifyAsync(Api, "p3_guardian_a", Phase4Api.Str(retry, "paymentCode"))), "paymentState"));
        Assert.Equal(HttpStatusCode.PaymentRequired, (await Phase4Api.VerifyAsync(Api, "p3_guardian_a", Phase4Api.Str(init, "paymentCode"))).StatusCode);
    }

    [Fact]
    public async Task B2C_Installments_FamilyPaysFirstInstallment_ThenApproved()
    {
        var student = await NewStudentAsync("قسطی", guardian: P3.GuardianA);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(student, D.ClassP4, plan: "Installments", installments: 4)), HttpStatusCode.Created);
        var first = reg.GetProperty("invoice").GetProperty("installments").EnumerateArray().First().GetProperty("amountRials").GetInt64();
        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_a", Phase4Api.Id(reg, "invoice", "id"), amountRials: Phase4Api.Long(reg, "pricing", "finalAmountRials")));
        Assert.Equal(first, Phase4Api.Long(init, "amountRials")); // families pay the amount due now, not an arbitrary amount
        var verify = await Phase3Api.JsonAsync(await Phase4Api.VerifyAsync(Api, "p3_guardian_a", Phase4Api.Str(init, "paymentCode")));
        Assert.Equal("Approved", Phase4Api.Str(verify, "registrationStatus"));
    }

    // ─────────────────────────────── P6 Family billing ───────────────────────────────

    [Fact]
    public async Task FamilyBilling_GuardianPaysOnlyLinkedChildInvoices_WithFinancialAccess()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.ChildF1, D.ClassP4b)), HttpStatusCode.Created);
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        Assert.Equal("Student", Phase4Api.Str(reg, "payer", "kind")); // individual billing still works (staff, no payer chosen)
        Assert.Equal("Student", Phase4Api.Str(reg, "invoice", "billedTo", "ownerType"));
        // Guardian F (linked, financial) may pay; guardian B (unrelated) and a guardian without financial access may not.
        Assert.Equal(HttpStatusCode.OK, (await Phase4Api.InitiateAsync(Api, "p4_guardian_f", invoiceId)).StatusCode);
        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_b", invoiceId), HttpStatusCode.NotFound, "payment.invoice_not_found");
        var noFinanceChildReg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.ChildF2, D.ClassP4b)), HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p4_guardian_nofin", Phase4Api.Id(noFinanceChildReg, "invoice", "id")),
            HttpStatusCode.NotFound, "payment.invoice_not_found");
    }

    [Fact]
    public async Task FamilyBilling_StaffCanBillLinkedGuardian_NotAnUnlinkedOne()
    {
        var student = await NewStudentAsync("پرداخت‌کننده", guardian: D.GuardianF);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4, paymentPlan = "Full", payerGuardianPersonId = D.GuardianF }),
            HttpStatusCode.Created);
        Assert.Equal(D.GuardianF, Phase4Api.Id(reg, "payer", "id"));
        Assert.Equal("Family", Phase4Api.Str(reg, "invoice", "billedTo", "ownerType"));
        var other = await NewStudentAsync("پرداخت‌کننده۲");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = other, classGroupId = D.ClassP4, paymentPlan = "Full", payerGuardianPersonId = P3.GuardianB }),
            HttpStatusCode.UnprocessableEntity, "registration.unauthorized_payer");
        // A guardian can never set someone else as payer.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p4_guardian_f", new { studentPersonId = D.ChildF2, classGroupId = D.ClassP4b, paymentPlan = "Full", payerGuardianPersonId = P3.GuardianB }),
            HttpStatusCode.Forbidden, "registration.unauthorized_payer");
    }

    // ─────────────────────────────── P4 Discounts ───────────────────────────────

    [Fact]
    public async Task SiblingDiscount_ValidRelationship_Applied_WithSnapshot()
    {
        var quote = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p4_guardian_f", Phase3Api.Existing(D.ChildF2, D.ClassP4)));
        Assert.Equal("Sibling", Phase4Api.Str(quote, "pricing", "discountKind"));
        var expected = 80_000_000L / 10; // 10% of the 8,000,000-toman base (fees are not discounted)
        Assert.Equal(expected, Phase4Api.Long(quote, "pricing", "discountRials"));

        var student = await NewStudentAsync("خواهر", guardian: D.GuardianF);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p4_guardian_f", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        Assert.Equal("Sibling", Phase4Api.Str(reg, "discount", "kind"));
        Assert.Equal(10m, reg.GetProperty("discount").GetProperty("percent").GetDecimal());
        Assert.Contains(D.ChildF1.ToString(), Phase4Api.Str(reg, "discount", "source"));
        Assert.Equal(Phase3Data.OfferingARials - expected, Phase4Api.Long(reg, "invoice", "totalRials"));
    }

    [Fact]
    public async Task SiblingDiscount_SameSurnameAndMobileWithoutGuardianLink_NoDiscount()
    {
        var quote = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p3_recep_a", Phase3Api.Existing(D.LookAlike, D.ClassP4)));
        Assert.Equal("None", Phase4Api.Str(quote, "pricing", "discountKind"));
        Assert.Equal(0, Phase4Api.Long(quote, "pricing", "discountRials"));
    }

    [Fact]
    public async Task ReferralDiscount_Valid_Applied_UsageCounted_ThenAlreadyUsed_Rejected()
    {
        var student = await NewStudentAsync("معرفی‌شده");
        int usageBefore;
        using (var scope = _f.Factory.Services.CreateScope())
            usageBefore = (await _f.Db(scope).ReferralCodes.SingleAsync(r => r.Code == Phase4Data.ReferralValid)).UsagesCount;
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4, paymentPlan = "Full", referralCode = "p4ref10" }),
            HttpStatusCode.Created);
        Assert.Equal("Referral", Phase4Api.Str(reg, "discount", "kind"));
        Assert.Equal(8_000_000L, Phase4Api.Long(reg, "pricing", "discountRials")); // 10% of base, server-calculated
        using (var scope = _f.Factory.Services.CreateScope())
            Assert.Equal(usageBefore + 1, (await _f.Db(scope).ReferralCodes.SingleAsync(r => r.Code == Phase4Data.ReferralValid)).UsagesCount);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4b, paymentPlan = "Full", referralCode = Phase4Data.ReferralValid }),
            HttpStatusCode.Conflict, "registration.referral_already_used");
    }

    [Fact]
    public async Task ReferralDiscount_InvalidExhaustedOwnFamilyOrNotNew_Rejected_AndClientCannotSendPercent()
    {
        var student = await NewStudentAsync("معرفی‌نامعتبر", guardian: D.GuardianF);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4, paymentPlan = "Full", referralCode = "NOPE-123" }),
            HttpStatusCode.UnprocessableEntity, "registration.referral_invalid");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4, paymentPlan = "Full", referralCode = Phase4Data.ReferralExhausted }),
            HttpStatusCode.UnprocessableEntity, "registration.referral_invalid");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4, paymentPlan = "Full", referralCode = Phase4Data.ReferralOwnFamily }),
            HttpStatusCode.UnprocessableEntity, "registration.referral_self");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = P3.StudentA, classGroupId = D.ClassP4b, paymentPlan = "Full", referralCode = Phase4Data.ReferralValid }),
            HttpStatusCode.UnprocessableEntity, "registration.referral_not_new_student");
        // "discount=50%" from the client has no effect: there is no such field; the price stays the server's.
        var plain = await NewStudentAsync("درصدجعلی");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = plain, classGroupId = D.ClassP4, paymentPlan = "Full", discount = "50%", discountPercent = 50, finalAmountRials = 1 }),
            HttpStatusCode.Created);
        Assert.Equal(Phase3Data.OfferingARials, Phase4Api.Long(reg, "pricing", "finalAmountRials"));
    }

    [Fact]
    public async Task Discounts_CouponValid_CouponInvalid_ManualWithoutPermission_Rejected()
    {
        var student = await NewStudentAsync("کوپن");
        var ok = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p3_recep_a", Phase3Api.Existing(student, D.ClassP4, coupon: "P3OFF10")));
        Assert.Equal("Coupon", Phase4Api.Str(ok, "pricing", "discountKind"));
        var bad = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p3_recep_a", Phase3Api.Existing(student, D.ClassP4, coupon: "NOPE")));
        Assert.Equal("registration.coupon_invalid", bad.GetProperty("pricingError").GetProperty("error").GetString());
        // Branch manager has no finance.invoices.manage → manual discount refused.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_bm_a", Phase3Api.Existing(student, D.ClassP4, manualDiscount: 1_000_000, reason: "دوستی")),
            HttpStatusCode.Forbidden, "registration.manual_discount_forbidden");
    }

    [Fact]
    public async Task DiscountSnapshot_Unchanged_WhenReferralRuleChangesLater()
    {
        var student = await NewStudentAsync("تاریخچه‌تخفیف");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new { studentPersonId = student, classGroupId = D.ClassP4b, paymentPlan = "Full", referralCode = Phase4Data.ReferralValid }),
            HttpStatusCode.Created);
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var code = await db.ReferralCodes.SingleAsync(r => r.Code == Phase4Data.ReferralValid);
            db.Entry(code).Property(nameof(ReferralCode.NewStudentDiscountPercentage)).CurrentValue = 50m;
            await db.SaveChangesAsync();
        }
        var after = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_recep_a"));
        Assert.Equal(8_000_000L, Phase4Api.Long(after, "discount", "amountRials"));
        Assert.Equal(10m, after.GetProperty("discount").GetProperty("percent").GetDecimal());
        Assert.Equal(Phase4Api.Long(reg, "invoice", "totalRials"), Phase4Api.Long(after, "invoice", "totalRials"));
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var code = await db.ReferralCodes.SingleAsync(r => r.Code == Phase4Data.ReferralValid);
            db.Entry(code).Property(nameof(ReferralCode.NewStudentDiscountPercentage)).CurrentValue = 10m;
            await db.SaveChangesAsync();
        }
    }

    // ─────────────────────────────── P7 Waitlist expiration job ───────────────────────────────

    [Fact]
    public async Task WaitlistJob_ExpiresOffer_CancelsRegistration_NoEnrollment_OffersNext_Idempotent_TenantSafe()
    {
        var x = await NewStudentAsync("انتظار۱");
        var y = await NewStudentAsync("انتظار۲");
        var regX = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(x, D.ClassP4Wait, waitlist: true)), HttpStatusCode.Created);
        var regY = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(y, D.ClassP4Wait, waitlist: true)), HttpStatusCode.Created);
        Assert.Equal("Waitlisted", Phase4Api.Str(regX, "status"));
        await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/{D.WaitSeatEnrollment}/drop", "p3_manager",
            new { reason = "انصراف", droppedAtUtc = DateTime.UtcNow }));

        Guid tenantBEntry;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var entryX = await db.CourseWaitlistEntries.SingleAsync(w => w.Id == Phase4Api.Id(regX, "waitlist", "id"));
            Assert.Equal(WaitlistStatus.OfferedSeat, entryX.Status);
            db.Entry(entryX).Property(nameof(CourseWaitlistEntry.SeatOfferExpiryUtc)).CurrentValue = DateTime.UtcNow.AddMinutes(-1);
            // Tenant B: an expired offer that a tenant-A run must never touch.
            var tbClass = await db.ClassGroups.IgnoreQueryFilters().SingleAsync(c => c.Id == P3.TenantBClass);
            var tbEntry = CourseWaitlistEntry.Create(tbClass.TenantId, Guid.NewGuid(), Guid.NewGuid(), 1, tbClass.Id);
            tbEntry.OfferSeat(TimeSpan.FromHours(48), DateTime.UtcNow.AddHours(-49));
            db.CourseWaitlistEntries.Add(tbEntry);
            await db.SaveChangesAsync();
            tenantBEntry = tbEntry.Id;
        }

        // Tenant-scoped run for tenant A only.
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var context = scope.ServiceProvider.GetRequiredService<TenantContext>();
            context.IsSystemContext = false;
            context.TenantId = P3.TenantA;
            var run = await WaitlistOfferExpiration.RunForTenantAsync(_f.Db(scope), P3.TenantA, DateTime.UtcNow);
            Assert.Equal(1, run.OffersExpired);
            Assert.Equal(1, run.OffersMade);
        }
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            Assert.Equal(WaitlistStatus.OfferedSeat, (await db.CourseWaitlistEntries.IgnoreQueryFilters().SingleAsync(w => w.Id == tenantBEntry)).Status);
            Assert.Equal(WaitlistStatus.Expired, (await db.CourseWaitlistEntries.SingleAsync(w => w.Id == Phase4Api.Id(regX, "waitlist", "id"))).Status);
            var registrationX = await db.Registrations.SingleAsync(r => r.Id == Phase4Api.Id(regX, "id"));
            Assert.Equal(RegistrationApplicationStatus.Cancelled, registrationX.Status);
            Assert.Null(registrationX.EnrollmentId);
            Assert.False(await db.Enrollments.AnyAsync(e => e.StudentPersonId == x));
            Assert.Equal(WaitlistStatus.OfferedSeat, (await db.CourseWaitlistEntries.SingleAsync(w => w.Id == Phase4Api.Id(regY, "waitlist", "id"))).Status);
        }

        // Idempotent: another full cycle (all tenants, as the hosted job does) changes nothing for tenant A.
        var notificationsBefore = await CountNotificationsAsync(x, y);
        var runs = await WaitlistOfferExpirationBackgroundService.RunOnceAsync(_f.Factory.Services);
        Assert.DoesNotContain(runs, r => r.TenantId == P3.TenantA && (r.OffersExpired > 0 || r.OffersMade > 0));
        Assert.Equal(notificationsBefore, await CountNotificationsAsync(x, y));
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            Assert.Equal(1, await db.NotificationMessages.CountAsync(n => n.RecipientPersonId == x && n.TemplateKey!.StartsWith("registration.waitlist_expired:")));
            Assert.Equal(1, await db.NotificationMessages.CountAsync(n => n.RecipientPersonId == y && n.TemplateKey!.StartsWith("registration.waitlist_offer:")));
        }
        // The expired family can no longer accept.
        Assert.NotEqual(HttpStatusCode.OK, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Phase4Api.Id(regX, "id")}/accept-waitlist-offer", "p3_recep_a")).StatusCode);
    }

    private async Task<int> CountNotificationsAsync(params Guid[] people)
    {
        using var scope = _f.Factory.Services.CreateScope();
        return await _f.Db(scope).NotificationMessages.CountAsync(n => people.Contains(n.RecipientPersonId));
    }

    // ─────────────────────────────── P8 Student Number ───────────────────────────────

    [Fact]
    public async Task StudentNumber_ServerGenerated_Searchable_Stable()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "شماره", lastName = "دار", mobile = "09158881234", birthDateUtc = DateTime.UtcNow.AddYears(-25) },
            classGroupId = D.ClassP4, paymentPlan = "Full"
        }), HttpStatusCode.Created);
        var number = Phase4Api.Str(reg, "student", "studentNumber");
        Assert.Matches(new Regex(@"^S-\d{6}$"), number);
        var studentId = Phase4Api.Id(reg, "student", "id");

        var search = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/students/search?q={number}", "p3_recep_a"));
        Assert.Contains(search.EnumerateArray(), s => s.GetProperty("personId").GetGuid() == studentId && s.GetProperty("studentNumber").GetString() == number);
        var list = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/people/students?q={number[2..]}", "p3_recep_a"));
        Assert.Contains(list.EnumerateArray(), s => s.GetProperty("personId").GetGuid() == studentId && s.GetProperty("studentNumber").GetString() == number);

        // Stable: an update carrying a "studentNumber" changes nothing; the number is never re-assigned.
        await Api.SendAsync(HttpMethod.Put, $"/api/v1/people/students/{studentId}/medical-emergency", "p3_recep_a",
            new { allergies = "ندارد", studentNumber = "S-999999" });
        using var scope = _f.Factory.Services.CreateScope();
        var profile = await _f.Db(scope).StudentProfiles.SingleAsync(sp => sp.PersonId == studentId);
        Assert.Equal(number, profile.StudentNumber);
        Assert.True(profile.AssignStudentNumber(42).IsFailure);
    }

    [Fact]
    public async Task StudentNumber_ManyCreations_AllDistinct()
    {
        var ids = new List<Guid>();
        for (var i = 0; i < 5; i++) ids.Add(await NewStudentAsync("یکتا" + i));
        using var scope = _f.Factory.Services.CreateScope();
        var numbers = await _f.Db(scope).StudentProfiles.Where(sp => ids.Contains(sp.PersonId)).Select(sp => sp.StudentNumber).ToListAsync();
        Assert.Equal(5, numbers.Distinct().Count());
        Assert.All(numbers, n => Assert.Matches(new Regex(@"^S-\d{6}$"), n!));
    }

    // ─────────────────────────────── P9 Registration edit ───────────────────────────────

    [Fact]
    public async Task Edit_Notes_PersistsOnServer_VisibleAfterReload_Audited()
    {
        var student = await NewStudentAsync("ویرایش");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_recep_a", new { notes = "کلاس عصر ترجیح داده شد" }));
        var reloaded = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_bm_a"));
        Assert.Equal("کلاس عصر ترجیح داده شد", Phase4Api.Str(reloaded, "notes"));
        Assert.Contains(reloaded.GetProperty("history").EnumerateArray(), h =>
            (h.TryGetProperty("note", out var n) || h.TryGetProperty("Note", out n)) && n.GetString() == "notes_updated");
    }

    [Fact]
    public async Task Edit_ImmutableFinancialFields_Denied_UnauthorizedCallers_Denied_AfterCancellation_Denied()
    {
        var student = await NewStudentAsync("ویرایش‌ممنوع", guardian: P3.GuardianA);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        foreach (var body in new object[] { new { classGroupId = D.ClassP4b }, new { finalAmountRials = 1 }, new { discountRials = 1 }, new { couponCode = "P3OFF10" }, new { invoiceId = Guid.NewGuid() } })
            await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_recep_a", body), HttpStatusCode.Conflict, "registration.not_editable");
        // Plan cannot change once an invoice exists.
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_recep_a", new { paymentPlan = "Installments", installmentCount = 3 }),
            HttpStatusCode.Conflict, "registration.not_editable");
        Assert.Equal(HttpStatusCode.Forbidden, (await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_guardian_a", new { notes = "x" })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_teacher_a", new { notes = "x" })).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_recep_b", new { notes = "x" })).StatusCode);

        await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/cancel", "p3_recep_a", new { reason = "انصراف" }));
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{id}", "p3_recep_a", new { notes = "بعد از لغو" }),
            HttpStatusCode.Conflict, "registration.not_editable");
    }

    [Fact]
    public async Task Edit_PaymentPlan_BeforeInvoice_RebuiltByServer()
    {
        var student = await NewStudentAsync("تغییرروش");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, P3.ClassApproval)), HttpStatusCode.Created);
        Assert.Equal("PendingApproval", Phase4Api.Str(reg, "status"));
        var edited = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_recep_a",
            new { paymentPlan = "Installments", installmentCount = 3 }));
        Assert.Equal("Installments", Phase4Api.Str(edited, "paymentPlan", "plan"));
        Assert.Equal(Phase4Api.Long(reg, "pricing", "finalAmountRials"), Phase4Api.Long(edited, "pricing", "finalAmountRials")); // price untouched
        var approved = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Phase4Api.Id(reg, "id")}/approve", "p3_manager"));
        Assert.Equal(3, approved.GetProperty("invoice").GetProperty("installments").GetArrayLength());
    }

    // ─────────────────────────────── P2/P3 Detail + profile read models ───────────────────────────────

    [Fact]
    public async Task EnrollmentView_ScopedAndFinancialOnlyForFinancialAccess()
    {
        var student = await NewStudentAsync("نمای‌ثبت‌نام", guardian: P3.GuardianA);
        var (reg, _) = await PaidRegistrationAsync(student, D.ClassP4);
        var enrollmentId = Phase4Api.Id(await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg, "id")}", "p3_recep_a")), "enrollment", "id");

        var guardianView = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/enrollment-views/{enrollmentId}", "p3_guardian_a"));
        Assert.Equal("Confirmed", Phase4Api.Str(guardianView, "status"));
        Assert.Equal(Phase4Api.Id(reg, "id"), Phase4Api.Id(guardianView, "registration", "id"));
        Assert.Equal("Paid", Phase4Api.Str(guardianView, "financial", "status"));
        Assert.Equal(P3.TeacherA, Phase4Api.Id(guardianView, "teacher", "id"));

        var teacherView = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/enrollment-views/{enrollmentId}", "p3_teacher_a"));
        Assert.Equal(JsonValueKind.Null, teacherView.GetProperty("financial").ValueKind);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/enrollment-views/{enrollmentId}", "p3_guardian_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/enrollment-views/{enrollmentId}", "p3_recep_b")).StatusCode);

        var profile = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/enrollment-views/students/{student}", "p3_recep_a"));
        Assert.Contains(profile.EnumerateArray(), e => e.GetProperty("id").GetGuid() == enrollmentId);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/enrollment-views/students/{student}", "p3_guardian_b")).StatusCode);
    }

    [Fact]
    public async Task RegistrationDetail_AllowedActions_DependOnCallerAndState()
    {
        var student = await NewStudentAsync("اقدامات", guardian: P3.GuardianA);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        List<string> Actions(JsonElement e) => e.GetProperty("allowedActions").EnumerateArray().Select(a => a.GetString()!).ToList();

        var guardian = Actions(await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_guardian_a")));
        Assert.Contains("pay", guardian);
        Assert.Contains("cancel", guardian);
        Assert.DoesNotContain("approve", guardian);
        Assert.DoesNotContain("edit", guardian);
        var staff = Actions(await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a")));
        Assert.Contains("edit", staff);
        Assert.Contains("view_invoice", staff);

        await Api.PayCounterAsync(Phase4Api.Id(reg, "invoice", "id"), Phase4Api.Long(reg, "pricing", "finalAmountRials"));
        var paid = Actions(await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_guardian_a")));
        Assert.DoesNotContain("pay", paid);
        Assert.DoesNotContain("cancel", paid);
        Assert.Contains("view_enrollment", paid);
    }

    // ─────────────────────────────── P11 catalog ───────────────────────────────

    [Fact]
    public async Task Catalog_BatchedClasses_SameSeatAndPriceFacts()
    {
        var list = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/catalog/classes?courseOfferingId={P3.OfferingA}", "p3_recep_a"));
        var wait = list.EnumerateArray().Single(c => c.GetProperty("id").GetGuid() == D.ClassP4Wait);
        Assert.Equal(Phase3Data.OfferingARials, wait.GetProperty("priceRials").GetInt64());
        Assert.Equal(1, wait.GetProperty("capacity").GetInt32());
        var p4 = list.EnumerateArray().Single(c => c.GetProperty("id").GetGuid() == D.ClassP4);
        Assert.Equal(60, p4.GetProperty("capacity").GetInt32());
        Assert.Equal("مدرس P3-A", p4.GetProperty("teacherName").GetString());
    }
}
