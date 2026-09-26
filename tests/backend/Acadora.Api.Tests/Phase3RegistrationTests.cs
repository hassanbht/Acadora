using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Deterministic Phase 3 data (prompt §49), seeded identically into the in-memory host and the PostgreSQL
/// restricted-role host. Tenant A (demo tenant): branches A/B; students A, B, C, Multi, Kid (9y), Adult (30y);
/// guardian A → A + Kid, guardian B → B; teacher A → class A, teacher B → class B; course "Main" with offering A
/// (branch A: 8,000,000 + 500,000 + 300,000 toman) and offering B (branch B: 6,000,000 toman). Extra classes cover
/// every eligibility rule. Tenant B has its own class.
/// </summary>
public sealed class Phase3Data
{
    public const string Password = "Ph3!Reg#Passw0rd";
    public const long OfferingARials = 88_000_000;   // (8,000,000 + 500,000 + 300,000) toman
    public const long OfferingBRials = 60_000_000;

    public Guid TenantA => DbSeeder.DemoTenantId;
    public Guid BranchA, BranchB;
    public Guid StudentA, StudentB, StudentC, StudentMulti, StudentKid, StudentAdult, StudentRace1, StudentRace2;
    public Guid GuardianA, GuardianB, TeacherA, TeacherB;
    public Guid CourseMain, LevelMain, OfferingA, OfferingB;
    public Guid ClassA, ClassA2, ClassA3, ClassB, ClassFull, ClassLastSeat, ClassClosed, ClassInactiveCourse, ClassInactiveOffering,
        ClassCancelled, ClassAge, ClassPlacement, ClassPrereq, ClassApproval, ClassNoDiscount, ClassNoOnline, ClassWaitlist;
    public Guid FullSeatEnrollment, WaitlistSeatEnrollment;
    public Guid TenantBClass;

    public static async Task<Phase3Data> SeedAsync(IServiceProvider services)
    {
        var d = new Phase3Data();
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var now = DateTime.UtcNow;
        var t = d.TenantA;
        var roles = await EnsureRolesAsync(db, t);

        var branchA = Branch.Create(t, "شعبه P3-A", "P3-A").Value;
        var branchB = Branch.Create(t, "شعبه P3-B", "P3-B").Value;
        db.Branches.AddRange(branchA, branchB);
        d.BranchA = branchA.Id; d.BranchB = branchB.Id;

        // Students get a home branch (Phase 2 P3: a student with neither enrollment nor home branch is "unassigned" and
        // invisible to branch staff): B → branch B, everyone else → branch A.
        Guid Person(string first, string last, PersonType type, DateTime? birth = null, bool branchB = false)
        {
            var p = Acadora.Modules.Core.Domain.Person.Create(t, first, last, type, PhoneNumber.Create("0912" + Random.Shared.Next(1000000, 9999999)).Value, birthDateUtc: birth).Value;
            db.Persons.Add(p);
            if (type == PersonType.Student)
            {
                var profile = StudentProfile.Create(t, p.Id, StudentStatus.Active).Value;
                profile.AssignHomeBranch(branchB ? d.BranchB : d.BranchA);
                db.StudentProfiles.Add(profile);
            }
            return p.Id;
        }

        d.StudentA = Person("هنرجو", "P3-A", PersonType.Student);
        d.StudentB = Person("هنرجو", "P3-B", PersonType.Student, branchB: true);
        d.StudentC = Person("هنرجو", "P3-C", PersonType.Student);
        d.StudentMulti = Person("هنرجو", "P3-Multi", PersonType.Student);
        d.StudentKid = Person("هنرجو", "P3-Kid", PersonType.Student, now.AddYears(-9));
        d.StudentAdult = Person("هنرجو", "P3-Adult", PersonType.Student, now.AddYears(-30));
        d.StudentRace1 = Person("هنرجو", "P3-Race1", PersonType.Student);
        d.StudentRace2 = Person("هنرجو", "P3-Race2", PersonType.Student);
        d.GuardianA = Person("ولی", "P3-A", PersonType.Guardian);
        d.GuardianB = Person("ولی", "P3-B", PersonType.Guardian);
        d.TeacherA = Person("مدرس", "P3-A", PersonType.Teacher);
        d.TeacherB = Person("مدرس", "P3-B", PersonType.Teacher);
        db.TeacherProfiles.Add(TeacherProfile.Create(t, d.TeacherA, assignedBranches: new[] { d.BranchA }).Value);
        db.TeacherProfiles.Add(TeacherProfile.Create(t, d.TeacherB, assignedBranches: new[] { d.BranchB }).Value);
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianA, d.StudentA, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianA, d.StudentKid, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(t, d.GuardianB, d.StudentB, "Father"));

        var dept = Department.Create(t, "هنرهای تجسمی P3", "P3-DEP").Value;
        db.Departments.Add(dept);

        (Guid Course, Guid Level) Course(string code, CourseStatus status = CourseStatus.Active, int? minAge = null, int? maxAge = null,
            bool allowDiscount = true, bool allowInstallment = true, bool online = true, bool placement = false, bool approval = false, long tuitionTomans = 5_000_000)
        {
            var c = Acadora.Modules.Academic.Domain.Course.Create(t, "دوره " + code, code, departmentId: dept.Id, minAge: minAge, maxAge: maxAge,
                allowOnlineRegistration: online, allowInstallment: allowInstallment, allowDiscount: allowDiscount, requirePlacement: placement, requireApproval: approval).Value;
            if (status != CourseStatus.Active) c.SetStatus(status);
            db.Courses.Add(c);
            var l = CourseLevel.Create(t, c.Id, "سطح ۱ " + code, code + "-L1", 1, 12, Money.FromTomans(tuitionTomans)).Value;
            db.CourseLevels.Add(l);
            return (c.Id, l.Id);
        }

        CourseOffering Offering(Guid course, Guid branch, long baseT, long regT = 0, long matT = 0, Guid? term = null, bool active = true)
        {
            var o = CourseOffering.Create(t, course, branch, term, basePrice: Money.FromTomans(baseT), registrationFee: Money.FromTomans(regT),
                materialFee: Money.FromTomans(matT), isActive: active).Value;
            db.CourseOfferings.Add(o);
            return o;
        }

        Guid Class(Guid branch, Guid level, Guid teacher, string code, int capacity = 10, Guid? offering = null, bool cancel = false)
        {
            var c = ClassGroup.Create(t, branch, level, teacher, "کلاس " + code, code, 1, capacity, now.AddDays(7), courseOfferingId: offering).Value;
            if (cancel) c.TransitionStatus(ClassGroupStatus.Cancelled);
            db.ClassGroups.Add(c);
            return c.Id;
        }

        var main = Course("P3-MAIN");
        d.CourseMain = main.Course; d.LevelMain = main.Level;
        var offA = Offering(main.Course, d.BranchA, 8_000_000, 500_000, 300_000);
        var offB = Offering(main.Course, d.BranchB, 6_000_000);
        d.OfferingA = offA.Id; d.OfferingB = offB.Id;
        d.ClassA = Class(d.BranchA, main.Level, d.TeacherA, "P3-CA", offering: offA.Id);
        d.ClassA2 = Class(d.BranchA, main.Level, d.TeacherA, "P3-CA2", offering: offA.Id);
        d.ClassA3 = Class(d.BranchA, main.Level, d.TeacherA, "P3-CA3", offering: offA.Id);
        d.ClassB = Class(d.BranchB, main.Level, d.TeacherB, "P3-CB", offering: offB.Id);
        d.ClassFull = Class(d.BranchA, main.Level, d.TeacherA, "P3-FULL", capacity: 1, offering: offA.Id);
        d.ClassWaitlist = Class(d.BranchA, main.Level, d.TeacherA, "P3-WAIT", capacity: 1, offering: offA.Id);
        d.ClassLastSeat = Class(d.BranchA, main.Level, d.TeacherA, "P3-LAST", capacity: 1, offering: offA.Id);
        d.ClassCancelled = Class(d.BranchA, main.Level, d.TeacherA, "P3-CANCEL", offering: offA.Id, cancel: true);

        var closedTerm = Term.Create(t, "ترم بسته P3", DateOnly.FromDateTime(now.AddDays(-60)), DateOnly.FromDateTime(now.AddDays(60)),
            "P3-TC", DateOnly.FromDateTime(now.AddDays(-60)), DateOnly.FromDateTime(now.AddDays(-1))).Value;
        db.Terms.Add(closedTerm);
        var offClosed = Offering(main.Course, d.BranchA, 1_000_000, term: closedTerm.Id);
        d.ClassClosed = Class(d.BranchA, main.Level, d.TeacherA, "P3-CLOSED", offering: offClosed.Id);
        var offInactive = Offering(main.Course, d.BranchA, 1_000_000, active: false);
        d.ClassInactiveOffering = Class(d.BranchA, main.Level, d.TeacherA, "P3-OFFOFF", offering: offInactive.Id);

        var inactive = Course("P3-INACTIVE", status: CourseStatus.Inactive);
        d.ClassInactiveCourse = Class(d.BranchA, inactive.Level, d.TeacherA, "P3-COFF");
        var age = Course("P3-AGE", minAge: 7, maxAge: 12);
        d.ClassAge = Class(d.BranchA, age.Level, d.TeacherA, "P3-AGE");
        var approval = Course("P3-APPROVAL", approval: true);
        d.ClassApproval = Class(d.BranchA, approval.Level, d.TeacherA, "P3-APPR");
        var noDiscount = Course("P3-NODISC", allowDiscount: false, allowInstallment: false);
        d.ClassNoDiscount = Class(d.BranchA, noDiscount.Level, d.TeacherA, "P3-NODISC");
        var noOnline = Course("P3-NOONLINE", online: false);
        d.ClassNoOnline = Class(d.BranchA, noOnline.Level, d.TeacherA, "P3-NOONL");

        // Placement: level P2 class; A recommended P2 (valid), C recommended P1 (mismatch), B none (missing).
        var placementCourse = Acadora.Modules.Academic.Domain.Course.Create(t, "دوره تعیین سطح P3", "P3-PLACE", departmentId: dept.Id, requirePlacement: true).Value;
        db.Courses.Add(placementCourse);
        var p1 = CourseLevel.Create(t, placementCourse.Id, "مقدماتی", "P3-P1", 1, 12, Money.FromTomans(3_000_000)).Value;
        var p2 = CourseLevel.Create(t, placementCourse.Id, "متوسط", "P3-P2", 2, 12, Money.FromTomans(3_000_000)).Value;
        db.CourseLevels.AddRange(p1, p2);
        d.ClassPlacement = Class(d.BranchA, p2.Id, d.TeacherA, "P3-PLC");
        var placeA = PlacementTest.Create(t, d.StudentA, placementCourse.Id, d.TeacherA, now.AddDays(-3)).Value;
        placeA.Complete(p2.Id, 80, "خوب");
        var placeC = PlacementTest.Create(t, d.StudentC, placementCourse.Id, d.TeacherA, now.AddDays(-3)).Value;
        placeC.Complete(p1.Id, 40, "مقدماتی");
        db.PlacementTests.AddRange(placeA, placeC);

        // Prerequisite: "P3-PRE" requires the Main course; A completed a Main class, B did not.
        var prereqCourse = Acadora.Modules.Academic.Domain.Course.Create(t, "دوره پیشرفته P3", "P3-PRE", departmentId: dept.Id).Value;
        prereqCourse.AddPrerequisite(main.Course);
        db.Courses.Add(prereqCourse);
        var preLevel = CourseLevel.Create(t, prereqCourse.Id, "پیشرفته", "P3-PRE-L1", 1, 12, Money.FromTomans(4_000_000)).Value;
        db.CourseLevels.Add(preLevel);
        d.ClassPrereq = Class(d.BranchA, preLevel.Id, d.TeacherA, "P3-PREC");
        var doneClass = ClassGroup.Create(t, d.BranchA, main.Level, d.TeacherA, "کلاس گذشته P3", "P3-DONE", 1, 10, now.AddDays(-120), courseOfferingId: offA.Id).Value;
        doneClass.TransitionStatus(ClassGroupStatus.Enrolling);
        doneClass.TransitionStatus(ClassGroupStatus.Ongoing);
        doneClass.TransitionStatus(ClassGroupStatus.Completed);
        db.ClassGroups.Add(doneClass);
        var done = Enrollment.Create(t, d.StudentA, doneClass.Id, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        done.Confirm();
        db.Enrollments.Add(done);

        // Seats held by legacy enrollments (full class, waitlist class).
        var full = Enrollment.Create(t, d.StudentC, d.ClassFull, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        full.Confirm();
        var waitHolder = Enrollment.Create(t, d.StudentC, d.ClassWaitlist, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        waitHolder.Confirm();
        db.Enrollments.AddRange(full, waitHolder);
        d.FullSeatEnrollment = full.Id; d.WaitlistSeatEnrollment = waitHolder.Id;

        db.Coupons.Add(Coupon.Create(t, "P3OFF10", "ده درصد P3", DiscountType.Percentage, 10, now.AddDays(-1), now.AddDays(30)).Value);

        void User(Guid person, string username, string role, params Guid[] branches) =>
            db.Users.Add(AppUser.Create(t, person, username, hasher.HashPassword(Password), roleIds: new[] { roles[role] }, assignedBranchIds: branches.Length > 0 ? branches : null).Value);
        User(d.StudentA, "p3_student_a", "Student");
        User(d.StudentB, "p3_student_b", "Student");
        User(d.GuardianA, "p3_guardian_a", "Guardian");
        User(d.GuardianB, "p3_guardian_b", "Guardian");
        User(d.TeacherA, "p3_teacher_a", "Teacher");
        User(Person("پذیرش", "P3-A", PersonType.Staff), "p3_recep_a", "Receptionist", d.BranchA);
        User(Person("پذیرش", "P3-B", PersonType.Staff), "p3_recep_b", "Receptionist", d.BranchB);
        User(Person("مدیر", "P3-A", PersonType.Staff), "p3_bm_a", "BranchManager", d.BranchA);
        User(Person("مدیر", "P3-B", PersonType.Staff), "p3_bm_b", "BranchManager", d.BranchB);
        User(Person("مدیر", "P3-کل", PersonType.Staff), "p3_manager", "AcademyManager");

        // Tenant B with its own class.
        var tenantB = Tenant.Create("آموزشگاه P3-B", "p3-tenant-b-" + Guid.NewGuid().ToString("N")[..6]).Value;
        db.Tenants.Add(tenantB);
        var tbBranch = Branch.Create(tenantB.Id, "شعبه TB", "TB-1").Value;
        var tbTeacher = Acadora.Modules.Core.Domain.Person.Create(tenantB.Id, "مدرس", "TB", PersonType.Teacher).Value;
        var tbCourse = Acadora.Modules.Academic.Domain.Course.Create(tenantB.Id, "دوره TB", "TB-C").Value;
        var tbLevel = CourseLevel.Create(tenantB.Id, tbCourse.Id, "سطح TB", "TB-L", 1, 12, Money.FromTomans(1_000_000)).Value;
        var tbClass = ClassGroup.Create(tenantB.Id, tbBranch.Id, tbLevel.Id, tbTeacher.Id, "کلاس TB", "TB-CL", 1, 10, now.AddDays(7)).Value;
        db.Branches.Add(tbBranch); db.Persons.Add(tbTeacher); db.Courses.Add(tbCourse); db.CourseLevels.Add(tbLevel); db.ClassGroups.Add(tbClass);
        d.TenantBClass = tbClass.Id;

        await db.SaveChangesAsync();
        return d;
    }

    private static async Task<Dictionary<string, Guid>> EnsureRolesAsync(AppDbContext db, Guid tenantId)
    {
        var existing = await db.Roles.IgnoreQueryFilters().Where(r => r.TenantId == tenantId).ToListAsync();
        var result = new Dictionary<string, Guid>();
        foreach (var def in AppRole.CreateDefaultSystemRoles(tenantId))
        {
            var match = existing.FirstOrDefault(r => r.Name == def.Name);
            if (match == null) { db.Roles.Add(def); match = def; }
            else match.SetPermissions(def.Permissions);
            result[def.Name] = match.Id;
        }
        return result;
    }
}

/// <summary>HTTP helper shared by the in-memory and PostgreSQL Phase 3 suites.</summary>
public sealed class Phase3Api
{
    private readonly HttpClient _client;
    private readonly Dictionary<string, string> _tokens = new();

    public Phase3Api(HttpClient client) => _client = client;

    public async Task<string> TokenAsync(string username)
    {
        lock (_tokens) { if (_tokens.TryGetValue(username, out var cached)) return cached; }
        var res = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username, password = username == "admin" ? "Admin@123456" : Phase3Data.Password });
        Assert.True(res.IsSuccessStatusCode, $"login {username}: {(int)res.StatusCode} {await res.Content.ReadAsStringAsync()}");
        var token = (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;
        lock (_tokens) _tokens[username] = token;
        return token;
    }

    public async Task<HttpResponseMessage> SendAsync(HttpMethod method, string url, string username, object? body = null, string? idempotencyKey = null)
    {
        using var req = new HttpRequestMessage(method, url);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", await TokenAsync(username));
        if (idempotencyKey != null) req.Headers.Add("Idempotency-Key", idempotencyKey);
        if (body != null) req.Content = JsonContent.Create(body);
        return await _client.SendAsync(req);
    }

    public Task<HttpResponseMessage> GetAsync(string url, string username) => SendAsync(HttpMethod.Get, url, username);

    public Task<HttpResponseMessage> RegisterAsync(string username, object body, string? key = null) =>
        SendAsync(HttpMethod.Post, "/api/v1/registrations", username, body, key ?? Guid.NewGuid().ToString());

    public static async Task<JsonElement> JsonAsync(HttpResponseMessage res, params HttpStatusCode[] expected)
    {
        var text = await res.Content.ReadAsStringAsync();
        var ok = expected.Length == 0 ? res.IsSuccessStatusCode : expected.Contains(res.StatusCode);
        Assert.True(ok, $"{(int)res.StatusCode}: {text}");
        return text.Length == 0 ? default : JsonDocument.Parse(text).RootElement;
    }

    public static async Task AssertErrorAsync(HttpResponseMessage res, HttpStatusCode status, string code)
    {
        var text = await res.Content.ReadAsStringAsync();
        Assert.True(res.StatusCode == status, $"expected {(int)status} {code}, got {(int)res.StatusCode}: {text}");
        Assert.Equal(code, JsonDocument.Parse(text).RootElement.GetProperty("error").GetString());
    }

    public static object Existing(Guid student, Guid cls, string plan = "Full", int? installments = null, string? coupon = null,
        long? manualDiscount = null, string? reason = null, bool waitlist = false) => new
    {
        studentPersonId = student,
        classGroupId = cls,
        paymentPlan = plan,
        installmentCount = installments,
        couponCode = coupon,
        manualDiscountRials = manualDiscount,
        manualDiscountReason = reason,
        joinWaitlistIfFull = waitlist
    };

    public async Task PayCounterAsync(Guid invoiceId, long rials, string username = "p3_recep_a", string? key = null)
    {
        var res = await SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/payments", username,
            new { amountRials = rials, paidAtUtc = DateTime.UtcNow, gateway = "POS", idempotencyKey = key ?? Guid.NewGuid().ToString() });
        await JsonAsync(res);
    }
}

public sealed class Phase3RegistrationFixture : IAsyncLifetime
{
    public AcadoraApiTestFactory Factory { get; } = new();
    public Phase3Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        Api = new Phase3Api(Factory.CreateClient());
        Data = await Phase3Data.SeedAsync(Factory.Services);
    }

    public Task DisposeAsync() => Factory.DisposeAsync().AsTask();

    public AppDbContext Db(IServiceScope scope) => scope.ServiceProvider.GetRequiredService<AppDbContext>();
}

/// <summary>
/// Phase 3 — Registration, Enrollment &amp; Commercial Flow regression suite (prompt §49–§55). Denials of objects outside
/// the caller's scope are 404 (existence not revealed); missing capability is 403; business rule failures are 409/422.
/// </summary>
public class Phase3RegistrationTests : IClassFixture<Phase3RegistrationFixture>
{
    private readonly Phase3RegistrationFixture _f;
    private Phase3Data D => _f.Data;
    private Phase3Api Api => _f.Api;

    public Phase3RegistrationTests(Phase3RegistrationFixture fixture) => _f = fixture;

    private static Guid Id(JsonElement e, params string[] path)
    {
        foreach (var p in path) e = e.GetProperty(p);
        return e.GetGuid();
    }

    private async Task<Guid> NewStudentAsync(string last, bool branchB = false)
    {
        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var p = Person.Create(D.TenantA, "هنرجو", last, PersonType.Student, PhoneNumber.Create("0913" + Random.Shared.Next(1000000, 9999999)).Value).Value;
        db.Persons.Add(p);
        var profile = StudentProfile.Create(D.TenantA, p.Id, StudentStatus.Active).Value;
        profile.AssignHomeBranch(branchB ? D.BranchB : D.BranchA);
        db.StudentProfiles.Add(profile);
        await db.SaveChangesAsync();
        return p.Id;
    }

    // ── §50 Basic registration ───────────────────────────────────────────────────────────────────

    [Fact]
    public async Task ExistingStudent_ValidClass_CreatesServerPricedInvoice_ButNoEnrollmentBeforePayment()
    {
        var student = await NewStudentAsync("پایه");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Created);

        Assert.Equal("PendingPayment", reg.GetProperty("status").GetString());
        Assert.StartsWith("REG-", reg.GetProperty("registrationNumber").GetString());
        Assert.Equal(Phase3Data.OfferingARials, reg.GetProperty("pricing").GetProperty("finalAmountRials").GetInt64());
        Assert.Equal(80_000_000, reg.GetProperty("pricing").GetProperty("basePriceRials").GetInt64());
        Assert.Equal(JsonValueKind.Null, reg.GetProperty("enrollment").ValueKind);           // Registration ≠ Enrollment
        var invoice = reg.GetProperty("invoice");
        Assert.Equal(Phase3Data.OfferingARials, invoice.GetProperty("totalRials").GetInt64());
        Assert.Equal("Issued", invoice.GetProperty("status").GetString());
        Assert.Equal(D.BranchA, Id(reg, "branch", "id"));

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        Assert.False(await db.Enrollments.AnyAsync(e => e.StudentPersonId == student && e.ClassGroupId == D.ClassA));
        var stored = await db.Invoices.Include(i => i.Items).SingleAsync(i => i.Id == Id(invoice, "id"));
        Assert.Equal(Id(reg, "id"), stored.RegistrationId);
        Assert.Equal(3, stored.Items.Count); // tuition + registration fee + material fee
    }

    [Fact]
    public async Task NewStudent_MinimalFields_IsCreatedWithHomeBranch_AndNoLoginIsProvisioned()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "نیما", lastName = "تازه‌وارد-P3" },
            classGroupId = D.ClassA2,
            paymentPlan = "Full"
        }), HttpStatusCode.Created);

        var studentId = Id(reg, "student", "id");
        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var person = await db.Persons.SingleAsync(p => p.Id == studentId);
        Assert.Null(person.NationalCode);
        Assert.Equal(D.BranchA, (await db.StudentProfiles.SingleAsync(s => s.PersonId == studentId)).HomeBranchId);
        Assert.False(await db.Users.AnyAsync(u => u.PersonId == studentId)); // R-06: no default-password login
    }

    [Fact]
    public async Task ClassFull_IsRejected_OrWaitlistedWithoutInvoiceOrEnrollment()
    {
        var student = await NewStudentAsync("پر");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassFull)), HttpStatusCode.Conflict, "registration.class_full");

        var waitlisted = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassFull, waitlist: true)), HttpStatusCode.Created);
        Assert.Equal("Waitlisted", waitlisted.GetProperty("status").GetString());
        Assert.Equal(JsonValueKind.Null, waitlisted.GetProperty("invoice").ValueKind);
        Assert.Equal(JsonValueKind.Null, waitlisted.GetProperty("enrollment").ValueKind);
        Assert.Equal("Waiting", waitlisted.GetProperty("waitlist").GetProperty("status").GetString());
    }

    [Theory]
    [InlineData("closed", "registration.period_closed")]
    [InlineData("inactiveCourse", "registration.course_inactive")]
    [InlineData("inactiveOffering", "registration.offering_inactive")]
    [InlineData("cancelled", "registration.class_inactive")]
    public async Task ClosedOrInactiveCatalog_IsRejected(string which, string code)
    {
        var cls = which switch
        {
            "closed" => D.ClassClosed,
            "inactiveCourse" => D.ClassInactiveCourse,
            "inactiveOffering" => D.ClassInactiveOffering,
            _ => D.ClassCancelled
        };
        var student = await NewStudentAsync("بسته-" + which);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, cls)), HttpStatusCode.UnprocessableEntity, code);
    }

    // ── §51 Eligibility ──────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Age_ValidAllowed_InvalidDenied()
    {
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentKid, D.ClassAge)), HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentAdult, D.ClassAge)), HttpStatusCode.UnprocessableEntity, "registration.age_not_eligible");
        // Age rule without a birth date cannot be evaluated → the birth date becomes required.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentB, D.ClassAge)), HttpStatusCode.UnprocessableEntity, "registration.birth_date_required");
    }

    [Fact]
    public async Task Minor_NewStudent_WithoutGuardian_IsDenied_WithGuardian_IsAllowed()
    {
        var kid = new { firstName = "کودک", lastName = "بی‌ولی-P3", birthDateUtc = DateTime.UtcNow.AddYears(-8) };
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new { newStudent = kid, classGroupId = D.ClassA3, paymentPlan = "Full" }),
            HttpStatusCode.UnprocessableEntity, "registration.guardian_required");
        var ok = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = kid,
            guardian = new { firstName = "مادر", lastName = "کودک-P3", mobile = "09127776655", relationship = "Mother" },
            classGroupId = D.ClassA3,
            paymentPlan = "Full"
        }), HttpStatusCode.Created);
        Assert.NotEqual(JsonValueKind.Null, ok.GetProperty("guardian").ValueKind);
    }

    [Fact]
    public async Task Placement_Missing_Mismatch_Denied_ValidAllowed()
    {
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentB, D.ClassPlacement)), HttpStatusCode.UnprocessableEntity, "registration.placement_required");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.StudentC, D.ClassPlacement)), HttpStatusCode.UnprocessableEntity, "registration.placement_level_mismatch");
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.StudentA, D.ClassPlacement)), HttpStatusCode.Created);
    }

    [Fact]
    public async Task Prerequisite_MissingDenied_CompletedAllowed()
    {
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentB, D.ClassPrereq)), HttpStatusCode.UnprocessableEntity, "registration.prerequisite_missing");
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.StudentA, D.ClassPrereq)), HttpStatusCode.Created);
    }

    [Fact]
    public async Task Duplicate_SameClassRejected_SameCourseDifferentClassAllowed_ActiveEnrollmentRejected()
    {
        var student = await NewStudentAsync("تکراری");
        var first = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Conflict, "registration.already_submitted");
        // Same course, different class (legitimate).
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA2)), HttpStatusCode.Created);

        await Api.PayCounterAsync(Id(first, "invoice", "id"), Phase3Data.OfferingARials);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Conflict, "registration.already_enrolled");
    }

    // ── §52 Access control ───────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Student_RegistersSelf_Allowed_AnotherStudent_Denied()
    {
        var self = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassA2, paymentPlan = "Full" }), HttpStatusCode.Created);
        Assert.Equal(D.StudentA, Id(self, "student", "id"));
        Assert.Equal("Student", self.GetProperty("channel").GetString());
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", Phase3Api.Existing(D.StudentB, D.ClassA3)), HttpStatusCode.NotFound, "registration.student_not_found");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { newStudent = new { firstName = "x", lastName = "y" }, classGroupId = D.ClassA3 }),
            HttpStatusCode.BadRequest, "registration.new_student_not_allowed");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassNoOnline, paymentPlan = "Full" }),
            HttpStatusCode.UnprocessableEntity, "registration.online_not_allowed");
    }

    [Fact]
    public async Task Guardian_RegistersLinkedChild_Allowed_OtherFamily_Denied()
    {
        var child = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(D.StudentA, D.ClassA3)), HttpStatusCode.Created);
        Assert.Equal("Guardian", child.GetProperty("channel").GetString());
        Assert.Equal(D.GuardianA, Id(child, "guardian", "id"));
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(D.StudentB, D.ClassA3)), HttpStatusCode.NotFound, "registration.student_not_found");
    }

    [Fact]
    public async Task BranchStaff_OwnBranchAllowed_OtherBranchDenied_TeacherAndOtherTenantDenied()
    {
        var student = await NewStudentAsync("شعبه");
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA3)), HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassB)), HttpStatusCode.NotFound, "registration.class_not_found");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_teacher_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Forbidden, "registration.forbidden");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(student, D.TenantBClass)), HttpStatusCode.NotFound, "registration.class_not_found");
    }

    [Fact]
    public async Task RegistrationDetail_And_List_AreScoped()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(D.StudentKid, D.ClassA)), HttpStatusCode.Created);
        var id = Id(reg, "id");
        Assert.Equal(HttpStatusCode.OK, (await Api.GetAsync($"/api/v1/registrations/{id}", "p3_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/registrations/{id}", "p3_guardian_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/registrations/{id}", "p3_student_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_b")).StatusCode);

        var listB = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/registrations?take=100", "p3_recep_b"));
        Assert.DoesNotContain(listB.GetProperty("items").EnumerateArray(), r => r.GetProperty("id").GetGuid() == id);
        var page = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/registrations?take=1", "p3_recep_a"));
        Assert.Equal(1, page.GetProperty("items").GetArrayLength());
        Assert.NotEqual(JsonValueKind.Null, page.GetProperty("nextCursor").ValueKind); // cursor pagination
    }

    [Fact]
    public async Task Catalog_IsScoped_FamiliesSeeOnlyOnlineCourses_TeacherDenied()
    {
        var studentCourses = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/registrations/catalog/courses", "p3_student_a"));
        Assert.DoesNotContain(studentCourses.EnumerateArray(), c => c.GetProperty("title").GetString() == "دوره P3-NOONLINE");
        var classesB = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/catalog/classes?courseId={D.CourseMain}", "p3_recep_b"));
        Assert.All(classesB.EnumerateArray(), c => Assert.Equal(D.BranchB, c.GetProperty("branch").GetProperty("id").GetGuid()));
        var classA = (await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/catalog/classes?courseOfferingId={D.OfferingA}", "p3_recep_a")))
            .EnumerateArray().Single(c => c.GetProperty("id").GetGuid() == D.ClassA);
        Assert.Equal(Phase3Data.OfferingARials, classA.GetProperty("priceRials").GetInt64());
        Assert.False(string.IsNullOrEmpty(classA.GetProperty("teacherName").GetString()));
        Assert.Equal(HttpStatusCode.Forbidden, (await Api.GetAsync("/api/v1/registrations/catalog/classes", "p3_teacher_a")).StatusCode);
    }

    // ── §53 Finance ──────────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task ClientSuppliedAmounts_AreIgnored()
    {
        var student = await NewStudentAsync("قیمت");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            studentPersonId = student,
            classGroupId = D.ClassA3,
            paymentPlan = "Full",
            // None of these exist on the command; a tampering client cannot set them.
            tuitionFeeRials = 1,
            finalPayableRials = 1,
            finalAmountRials = 1,
            discountRials = 80_000_000,
            installmentAmountRials = 1
        }), HttpStatusCode.Created);
        Assert.Equal(Phase3Data.OfferingARials, reg.GetProperty("pricing").GetProperty("finalAmountRials").GetInt64());
        Assert.Equal(0, reg.GetProperty("pricing").GetProperty("discountRials").GetInt64());
        Assert.Equal(Phase3Data.OfferingARials, reg.GetProperty("invoice").GetProperty("totalRials").GetInt64());
    }

    [Fact]
    public async Task Discount_ManualNeedsFinancePermissionAndReason_CouponIsServerValidated_CourseFlagEnforced()
    {
        var student = await NewStudentAsync("تخفیف");
        // Branch manager has students.create but not finance.invoices.manage.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_bm_a", Phase3Api.Existing(student, D.ClassA, manualDiscount: 1_000_000, reason: "همکار")),
            HttpStatusCode.Forbidden, "registration.manual_discount_forbidden");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassA3, manualDiscountRials = 1_000_000, manualDiscountReason = "لطفاً" }),
            HttpStatusCode.Forbidden, "registration.manual_discount_forbidden");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, manualDiscount: 1_000_000)),
            HttpStatusCode.BadRequest, "registration.discount_reason_required");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, manualDiscount: 90_000_000, reason: "بیش از مبلغ")),
            HttpStatusCode.UnprocessableEntity, "registration.discount_exceeds_total");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassNoDiscount, coupon: "P3OFF10")),
            HttpStatusCode.UnprocessableEntity, "registration.discount_not_allowed");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, coupon: "NOPE")),
            HttpStatusCode.UnprocessableEntity, "registration.coupon_invalid");

        var manual = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, manualDiscount: 8_000_000, reason: "تخفیف خانواده همکار")), HttpStatusCode.Created);
        Assert.Equal("Manual", manual.GetProperty("discount").GetProperty("kind").GetString());
        Assert.NotEqual(JsonValueKind.Null, manual.GetProperty("discount").GetProperty("authorizedByUserId").ValueKind);
        Assert.Equal(Phase3Data.OfferingARials - 8_000_000, manual.GetProperty("invoice").GetProperty("totalRials").GetInt64());

        var couponReg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA2, coupon: "p3off10")), HttpStatusCode.Created);
        Assert.Equal(8_800_000, couponReg.GetProperty("pricing").GetProperty("discountRials").GetInt64());
        using var scope = _f.Factory.Services.CreateScope();
        Assert.True((await _f.Db(scope).Coupons.SingleAsync(c => c.Code == "P3OFF10")).CurrentUsageCount >= 1);
    }

    [Fact]
    public async Task Installments_SumToTotal_Validated_AndGatedByCourse()
    {
        var student = await NewStudentAsync("قسط");
        var quote = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p3_recep_a",
            Phase3Api.Existing(student, D.ClassA, plan: "Installments", installments: 3)));
        var installments = quote.GetProperty("pricing").GetProperty("installments").EnumerateArray().ToList();
        Assert.Equal(3, installments.Count);
        Assert.Equal(Phase3Data.OfferingARials, installments.Sum(i => i.GetProperty("amountRials").GetInt64()));
        Assert.All(installments, i => Assert.True(i.GetProperty("amountRials").GetInt64() > 0));
        Assert.True(quote.GetProperty("eligible").GetBoolean());

        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, plan: "Installments", installments: 13)),
            HttpStatusCode.BadRequest, "registration.installment_count_invalid");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassNoDiscount, plan: "Installments", installments: 3)),
            HttpStatusCode.UnprocessableEntity, "registration.installments_not_allowed");
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassA3, paymentPlan = "PayLater" }),
            HttpStatusCode.Forbidden, "registration.pay_later_forbidden");

        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA, plan: "Installments", installments: 3)), HttpStatusCode.Created);
        var stored = reg.GetProperty("invoice").GetProperty("installments").EnumerateArray().ToList();
        Assert.Equal(Phase3Data.OfferingARials, stored.Sum(i => i.GetProperty("amountRials").GetInt64()));

        // Paying the first installment satisfies the installment policy → Approved + one enrollment.
        await Api.PayCounterAsync(Id(reg, "invoice", "id"), stored[0].GetProperty("amountRials").GetInt64());
        var after = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Id(reg, "id")}", "p3_recep_a"));
        Assert.Equal("Approved", after.GetProperty("status").GetString());
        Assert.Equal("Confirmed", after.GetProperty("enrollment").GetProperty("status").GetString());
    }

    [Fact]
    public async Task Payment_Partial_KeepsPendingPayment_Full_ApprovesAndCreatesExactlyOneEnrollment()
    {
        var student = await NewStudentAsync("پرداخت");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Created);
        var id = Id(reg, "id");
        var invoiceId = Id(reg, "invoice", "id");

        await Api.PayCounterAsync(invoiceId, 10_000_000);
        Assert.Equal("PendingPayment", (await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a"))).GetProperty("status").GetString());

        await Api.PayCounterAsync(invoiceId, Phase3Data.OfferingARials - 10_000_000);
        var approved = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a"));
        Assert.Equal("Approved", approved.GetProperty("status").GetString());
        Assert.Equal("Paid", approved.GetProperty("paymentState").GetString());

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var enrollments = await db.Enrollments.Where(e => e.StudentPersonId == student && e.ClassGroupId == D.ClassA).ToListAsync();
        Assert.Single(enrollments);
        Assert.Equal(EnrollmentStatus.Confirmed, enrollments[0].Status);
        Assert.Equal(id, enrollments[0].RegistrationId);

        // Enrollment detail shows THIS registration's invoice.
        var detail = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/academic/enrollments/{enrollments[0].Id}", "p3_recep_a"));
        Assert.Equal(invoiceId, Id(detail, "invoice", "id"));
        Assert.Equal(id, Id(detail, "registrationId"));
    }

    [Fact]
    public async Task WrongInvoice_CannotBePaid_AndPaymentOnlyAdvancesItsOwnRegistration()
    {
        var student = await NewStudentAsync("فاکتور");
        var x = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA)), HttpStatusCode.Created);
        var y = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA2)), HttpStatusCode.Created);
        var invoiceX = Id(x, "invoice", "id");

        // Another family cannot initiate payment for this invoice.
        var foreign = await Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_b",
            new { invoiceId = invoiceX, amountTomans = 1000, gateway = "SANDBOX", idempotencyKey = Guid.NewGuid().ToString() });
        Assert.Equal(HttpStatusCode.NotFound, foreign.StatusCode);
        // Overpayment and unknown invoices are refused.
        var over = await Api.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceX}/payments", "p3_recep_a",
            new { amountRials = Phase3Data.OfferingARials + 1, idempotencyKey = Guid.NewGuid().ToString() });
        await Phase3Api.AssertErrorAsync(over, HttpStatusCode.UnprocessableEntity, "invoice.overpayment");
        var unknown = await Api.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{Guid.NewGuid()}/payments", "p3_manager",
            new { amountRials = 1000, idempotencyKey = Guid.NewGuid().ToString() });
        Assert.Equal(HttpStatusCode.NotFound, unknown.StatusCode);

        await Api.PayCounterAsync(invoiceX, Phase3Data.OfferingARials);
        Assert.Equal("Approved", (await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Id(x, "id")}", "p3_recep_a"))).GetProperty("status").GetString());
        Assert.Equal("PendingPayment", (await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Id(y, "id")}", "p3_recep_a"))).GetProperty("status").GetString());

        // A settled invoice cannot be paid again.
        var again = await Api.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceX}/payments", "p3_recep_a",
            new { amountRials = 1000, idempotencyKey = Guid.NewGuid().ToString() });
        await Phase3Api.AssertErrorAsync(again, HttpStatusCode.Conflict, "invoice.not_payable");
    }

    [Fact]
    public async Task DuplicatePaymentCallback_IsIdempotent_OneSettlementOneEnrollment()
    {
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_a", Phase3Api.Existing(D.StudentKid, D.ClassA2)), HttpStatusCode.Created);
        var invoiceId = Id(reg, "invoice", "id");
        var init = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p3_guardian_a",
            new { invoiceId, amountTomans = Phase3Data.OfferingARials / 10, gateway = "SANDBOX", idempotencyKey = Guid.NewGuid().ToString() }));
        var code = init.GetProperty("paymentCode").GetString()!;

        for (var i = 0; i < 2; i++)
        {
            var verify = await Api.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/verify", "p3_guardian_a",
                new { paymentCode = code, refId = "TRK-P3", idempotencyKey = Guid.NewGuid().ToString() });
            Assert.Equal(HttpStatusCode.OK, verify.StatusCode);
        }

        var after = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Id(reg, "id")}", "p3_guardian_a"));
        Assert.Equal("Approved", after.GetProperty("status").GetString());
        // Phase 4: StudentKid's sibling (StudentA, same guardian) may already be enrolled, so the automatic sibling discount can
        // lower the invoice below the list price — "paid once, not twice" is therefore checked against the invoice total.
        var invoiceTotal = after.GetProperty("invoice").GetProperty("totalRials").GetInt64();
        Assert.Equal(invoiceTotal, after.GetProperty("invoice").GetProperty("paidRials").GetInt64()); // paid once, not twice
        using var scope = _f.Factory.Services.CreateScope();
        Assert.Equal(1, await _f.Db(scope).Enrollments.CountAsync(e => e.StudentPersonId == D.StudentKid && e.ClassGroupId == D.ClassA2));
    }

    [Fact]
    public async Task PaidInvoice_And_Registration_KeepHistoricalPrice_WhenOfferingPriceChanges()
    {
        var student = await NewStudentAsync("تاریخی", branchB: true);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_b", Phase3Api.Existing(student, D.ClassB)), HttpStatusCode.Created);
        await Api.PayCounterAsync(Id(reg, "invoice", "id"), Phase3Data.OfferingBRials, "p3_recep_b");

        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var offering = await db.CourseOfferings.SingleAsync(o => o.Id == D.OfferingB);
            offering.Update(offering.AcademicTermId, offering.StartDateUtc, offering.EndDateUtc, offering.SessionCount, offering.SessionDurationMinutes,
                offering.Capacity, Money.FromTomans(9_000_000), offering.RegistrationFee, offering.MaterialFee, offering.Notes, offering.IsActive);
            await db.SaveChangesAsync();
        }

        var after = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Id(reg, "id")}", "p3_recep_b"));
        Assert.Equal(Phase3Data.OfferingBRials, after.GetProperty("pricing").GetProperty("finalAmountRials").GetInt64());
        Assert.Equal(Phase3Data.OfferingBRials, after.GetProperty("invoice").GetProperty("totalRials").GetInt64());
        var newer = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations/quote", "p3_recep_b", Phase3Api.Existing(await NewStudentAsync("قیمت-جدید", branchB: true), D.ClassB)));
        Assert.Equal(90_000_000, newer.GetProperty("pricing").GetProperty("finalAmountRials").GetInt64());
    }

    // ── §54 Multi-branch finance (mandatory) ────────────────────────────────────────────────────

    [Fact]
    public async Task MultiBranchStudent_EachInvoiceCountsOnlyForItsEnrollmentBranch()
    {
        var a = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentMulti, D.ClassA)), HttpStatusCode.Created);
        var b = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_manager", Phase3Api.Existing(D.StudentMulti, D.ClassB)), HttpStatusCode.Created);
        Assert.Equal(D.BranchA, Id(a, "branch", "id"));
        Assert.Equal(D.BranchB, Id(b, "branch", "id"));

        var revenueA0 = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/finance/cashflow-summary", "p3_bm_a"))).GetProperty("totalRevenueTomans").GetInt64();
        var revenueB0 = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/finance/cashflow-summary", "p3_bm_b"))).GetProperty("totalRevenueTomans").GetInt64();
        var kpiA0 = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/analytics/kpis", "p3_bm_a"))).GetProperty("totalRevenueTomans").GetInt64();

        await Api.PayCounterAsync(Id(a, "invoice", "id"), Phase3Data.OfferingARials, "p3_manager");
        await Api.PayCounterAsync(Id(b, "invoice", "id"), Phase3Data.OfferingBRials, "p3_manager");

        var revenueA = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/finance/cashflow-summary", "p3_bm_a"))).GetProperty("totalRevenueTomans").GetInt64();
        var revenueB = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/finance/cashflow-summary", "p3_bm_b"))).GetProperty("totalRevenueTomans").GetInt64();
        Assert.Equal(Phase3Data.OfferingARials / 10, revenueA - revenueA0);   // includes invoice A, excludes invoice B
        Assert.Equal(Phase3Data.OfferingBRials / 10, revenueB - revenueB0);   // includes invoice B, excludes invoice A

        // Billed revenue (KPIs) follows the same attribution.
        var kpiA = (await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/analytics/kpis", "p3_bm_a"))).GetProperty("totalRevenueTomans").GetInt64();
        Assert.Equal(kpiA0, kpiA); // invoices were already counted when issued; payment does not move them between branches
        Assert.True(kpiA0 >= Phase3Data.OfferingARials / 10);
    }

    // ── §55 Idempotency, state machine, cancellation, waitlist ──────────────────────────────────

    [Fact]
    public async Task SubmitTwice_SameKey_OneRegistrationOneInvoice_DifferentBody_Conflict_MissingKey_BadRequest()
    {
        var student = await NewStudentAsync("دوبار");
        var key = Guid.NewGuid().ToString();
        var body = Phase3Api.Existing(student, D.ClassA);
        var first = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", body, key), HttpStatusCode.Created);
        var second = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", body, key), HttpStatusCode.OK);
        Assert.Equal(Id(first, "id"), Id(second, "id"));
        Assert.Equal(Id(first, "invoice", "id"), Id(second, "invoice", "id"));

        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA2), key), HttpStatusCode.Conflict, "registration.idempotency_key_conflict");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, "/api/v1/registrations", "p3_recep_a", body), HttpStatusCode.BadRequest, "registration.idempotency_key_required");

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        Assert.Equal(1, await db.Registrations.CountAsync(r => r.StudentPersonId == student && r.ClassGroupId == D.ClassA));
        Assert.Equal(1, await db.Invoices.CountAsync(i => i.StudentPersonId == student));
    }

    [Fact]
    public async Task ApprovalRequired_PendingApproval_NoInvoice_OnlyStaffApproves_RejectNeedsReason()
    {
        var student = await NewStudentAsync("تأیید");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassApproval)), HttpStatusCode.Created);
        var id = Id(reg, "id");
        Assert.Equal("PendingApproval", reg.GetProperty("status").GetString());
        Assert.Equal(JsonValueKind.Null, reg.GetProperty("invoice").ValueKind);

        Assert.Equal(HttpStatusCode.Forbidden, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/approve", "p3_teacher_a")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/approve", "p3_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/approve", "p3_bm_b")).StatusCode);

        var approved = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/approve", "p3_bm_a"));
        Assert.Equal("PendingPayment", approved.GetProperty("status").GetString());
        Assert.NotEqual(JsonValueKind.Null, approved.GetProperty("invoice").ValueKind);
        // Approving twice is idempotent.
        Assert.Equal(Id(approved, "invoice", "id"), Id(await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/approve", "p3_bm_a")), "invoice", "id"));

        var other = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(await NewStudentAsync("رد"), D.ClassApproval)), HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(other, "id")}/reject", "p3_bm_a", new { reason = "" }),
            HttpStatusCode.BadRequest, "registration.reason_required");
        var rejected = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(other, "id")}/reject", "p3_bm_a", new { reason = "ظرفیت آموزشی" }));
        Assert.Equal("Rejected", rejected.GetProperty("status").GetString());
        // Rejected → Approved is not a valid transition.
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(other, "id")}/approve", "p3_bm_a"), HttpStatusCode.Conflict, "registration.invalid_transition");
    }

    [Fact]
    public async Task Cancel_ReleasesSeatAndCancelsUnpaidInvoice_CancelledCannotBeApproved_PaidCannotBeCancelled()
    {
        var student = await NewStudentAsync("لغو");
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_student_a", new { classGroupId = D.ClassA3, paymentPlan = "Full" }), HttpStatusCode.Created);
        var cancelled = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(reg, "id")}/cancel", "p3_student_a", new { reason = "تغییر برنامه" }));
        Assert.Equal("Cancelled", cancelled.GetProperty("status").GetString());
        Assert.Equal("Cancelled", cancelled.GetProperty("invoice").GetProperty("status").GetString());
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(reg, "id")}/approve", "p3_bm_a"), HttpStatusCode.Conflict, "registration.invalid_transition");
        Assert.Equal(HttpStatusCode.NotFound, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(reg, "id")}/cancel", "p3_student_b", new { reason = "x" })).StatusCode);

        var paid = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassA3)), HttpStatusCode.Created);
        await Api.PayCounterAsync(Id(paid, "invoice", "id"), 1_000_000);
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Id(paid, "id")}/cancel", "p3_recep_a", new { reason = "انصراف" }),
            HttpStatusCode.Conflict, "registration.cancel_has_payment");
    }

    [Fact]
    public async Task Waitlist_SeatReleased_OfferWithNotification_AcceptContinuesToPayment()
    {
        var student = await NewStudentAsync("انتظار");
        var waiting = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassWaitlist, waitlist: true)), HttpStatusCode.Created);
        var id = Id(waiting, "id");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/accept-waitlist-offer", "p3_recep_a"), HttpStatusCode.Conflict, "registration.waitlist_no_offer");

        // The seat holder drops → the seat is offered to the waitlisted registration.
        var drop = await Api.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/{D.WaitlistSeatEnrollment}/drop", "p3_recep_a", new { reason = "انصراف", droppedAtUtc = DateTime.UtcNow });
        Assert.Equal(HttpStatusCode.OK, drop.StatusCode);
        var offered = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a"));
        Assert.Equal("OfferedSeat", offered.GetProperty("waitlist").GetProperty("status").GetString());
        Assert.NotEqual(JsonValueKind.Null, offered.GetProperty("waitlist").GetProperty("offerExpiresAtUtc").ValueKind);
        using (var scope = _f.Factory.Services.CreateScope())
            Assert.True(await _f.Db(scope).NotificationMessages.AnyAsync(n => n.RecipientPersonId == student && n.TemplateKey!.StartsWith("registration.waitlist_offer:"))); // Phase 4: key = offer + entry id (dedup)

        // Another student cannot take the held seat.
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(await NewStudentAsync("مزاحم"), D.ClassWaitlist)), HttpStatusCode.Conflict, "registration.class_full");

        var accepted = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/accept-waitlist-offer", "p3_recep_a"));
        Assert.Equal("PendingPayment", accepted.GetProperty("status").GetString());
        Assert.NotEqual(JsonValueKind.Null, accepted.GetProperty("invoice").ValueKind);
    }

    [Fact]
    public async Task LegacyRegistrationEndpoints_AreRetired()
    {
        foreach (var url in new[] { "/api/v1/academic/enrollments", "/api/v1/academic/enrollments/wizard", "/api/v1/academic/enrollment-contracts/full-registration" })
            await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, url, "p3_manager", new { }), HttpStatusCode.Gone, "registration.use_registrations_api");
    }
}

/// <summary>
/// Phase 3 §17/§55 — concurrency on a real PostgreSQL 16 as the restricted (NOBYPASSRLS) application role: the last
/// seat and a double-submitted command must each produce exactly one logical result. Requires Docker.
/// </summary>
public sealed class Phase3PostgresFixture : IAsyncLifetime
{
    public AcadoraRestrictedRoleApiTestFactory Factory { get; } = new();
    public Phase3Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        await ((IAsyncLifetime)Factory).InitializeAsync();
        Data = await Phase3Data.SeedAsync(Factory.Services);
        Api = new Phase3Api(Factory.CreateClient());
    }

    public async Task DisposeAsync()
    {
        await ((IAsyncLifetime)Factory).DisposeAsync();
        await Factory.DisposeAsync();
    }
}

public class Phase3RegistrationConcurrencyTests : IClassFixture<Phase3PostgresFixture>
{
    private readonly Phase3PostgresFixture _f;

    public Phase3RegistrationConcurrencyTests(Phase3PostgresFixture fixture) => _f = fixture;

    [Fact]
    public async Task LastSeat_TwoConcurrentRequests_ExactlyOneWins_NoOverEnrollment()
    {
        var d = _f.Data;
        await _f.Api.TokenAsync("p3_recep_a");
        var results = await Task.WhenAll(
            _f.Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(d.StudentRace1, d.ClassLastSeat)),
            _f.Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(d.StudentRace2, d.ClassLastSeat)));

        Assert.Equal(1, results.Count(r => r.StatusCode == HttpStatusCode.Created));
        var loser = results.Single(r => r.StatusCode != HttpStatusCode.Created);
        await Phase3Api.AssertErrorAsync(loser, HttpStatusCode.Conflict, "registration.class_full");

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(1, await db.Registrations.CountAsync(r => r.ClassGroupId == d.ClassLastSeat && r.Status == RegistrationApplicationStatus.PendingPayment));
        Assert.Equal(1, await db.Invoices.CountAsync(i => db.Registrations.Any(r => r.Id == i.RegistrationId && r.ClassGroupId == d.ClassLastSeat)));
    }

    [Fact]
    public async Task SameCommandTwice_Concurrently_OneRegistration_OneInvoice_ThenOneEnrollment()
    {
        var d = _f.Data;
        await _f.Api.TokenAsync("p3_recep_b");
        var key = Guid.NewGuid().ToString();
        var body = Phase3Api.Existing(d.StudentB, d.ClassB);
        var results = await Task.WhenAll(_f.Api.RegisterAsync("p3_recep_b", body, key), _f.Api.RegisterAsync("p3_recep_b", body, key));

        Assert.All(results, r => Assert.True(r.StatusCode is HttpStatusCode.Created or HttpStatusCode.OK, $"{(int)r.StatusCode}: {r.Content.ReadAsStringAsync().Result}"));
        var ids = new List<Guid>();
        foreach (var r in results) ids.Add((await Phase3Api.JsonAsync(r)).GetProperty("id").GetGuid());
        Assert.Single(ids.Distinct());

        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            Assert.Equal(1, await db.Registrations.CountAsync(r => r.StudentPersonId == d.StudentB && r.ClassGroupId == d.ClassB));
            var invoice = await db.Invoices.SingleAsync(i => i.RegistrationId == ids[0]);
            Assert.Equal(Phase3Data.OfferingBRials, invoice.TotalAmount.Rials);
        }

        // Two concurrent counter payments of the whole amount with the same idempotency key → one payment, one enrollment.
        Guid invoiceId;
        using (var scope = _f.Factory.Services.CreateScope())
            invoiceId = (await scope.ServiceProvider.GetRequiredService<AppDbContext>().Invoices.SingleAsync(i => i.RegistrationId == ids[0])).Id;
        var payKey = Guid.NewGuid().ToString();
        var pays = await Task.WhenAll(
            _f.Api.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/payments", "p3_recep_b", new { amountRials = Phase3Data.OfferingBRials, idempotencyKey = payKey }),
            _f.Api.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/payments", "p3_recep_b", new { amountRials = Phase3Data.OfferingBRials, idempotencyKey = payKey }));
        Assert.Contains(pays, p => p.StatusCode == HttpStatusCode.OK);

        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            Assert.Equal(1, await db.Enrollments.CountAsync(e => e.StudentPersonId == d.StudentB && e.ClassGroupId == d.ClassB));
            Assert.Equal(Phase3Data.OfferingBRials, (await db.Invoices.SingleAsync(i => i.Id == invoiceId)).PaidAmount.Rials);
        }
    }

    [Fact]
    public async Task SameStudentSameClass_DifferentKeys_Concurrently_OnlyOneOpenRegistration()
    {
        var d = _f.Data;
        await _f.Api.TokenAsync("p3_recep_a");
        var results = await Task.WhenAll(
            _f.Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(d.StudentC, d.ClassA)),
            _f.Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(d.StudentC, d.ClassA)));
        Assert.Equal(1, results.Count(r => r.StatusCode == HttpStatusCode.Created));
        Assert.Contains(results, r => r.StatusCode == HttpStatusCode.Conflict);

        using var scope = _f.Factory.Services.CreateScope();
        Assert.Equal(1, await scope.ServiceProvider.GetRequiredService<AppDbContext>().Registrations.CountAsync(r => r.StudentPersonId == d.StudentC && r.ClassGroupId == d.ClassA));
    }
}
