using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Deterministic Phase 1 fixture (prompt §42): Tenant A (demo tenant) with branches A1/A2, Tenant B with branch B1,
/// students A/B, guardians A/B (+ a second guardian of child A and a grandparent without financial access),
/// teachers A/B, classes A (branch A1, teacher A) and B (branch A2, teacher B), one session and one invoice each.
/// Every account is created through the real domain factories and logs in through the real /auth/login.
/// </summary>
public sealed class Phase1ScopeFixture : IAsyncLifetime
{
    public const string Password = "Ph1!Scope#Passw0rd";
    public AcadoraApiTestFactory Factory { get; } = new();
    public HttpClient Client { get; private set; } = null!;

    public Guid TenantA => DbSeeder.DemoTenantId;
    public Guid TenantB { get; private set; }
    public Guid BranchA1 { get; private set; }
    public Guid BranchA2 { get; private set; }
    public Guid BranchB1 { get; private set; }

    public Guid StudentA { get; private set; }
    public Guid StudentB { get; private set; }
    public Guid StudentUnassigned { get; private set; }
    public Guid StudentTenantB { get; private set; }
    public Guid GuardianA { get; private set; }
    public Guid GuardianA2 { get; private set; }
    public Guid GuardianB { get; private set; }
    public Guid Grandparent { get; private set; }
    public Guid TeacherA { get; private set; }
    public Guid TeacherB { get; private set; }

    public Guid ClassA { get; private set; }
    public Guid ClassB { get; private set; }
    public Guid SessionA { get; private set; }
    public Guid SessionB { get; private set; }
    public Guid EnrollmentA { get; private set; }
    public Guid EnrollmentB { get; private set; }
    public Guid InvoiceA { get; private set; }
    public Guid InvoiceB { get; private set; }
    public Guid AttendanceA { get; private set; }
    public Guid AttendanceB { get; private set; }

    private readonly Dictionary<string, string> _tokens = new();

    public async Task InitializeAsync()
    {
        Client = Factory.CreateClient();
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var now = DateTime.UtcNow;

        // ── Tenant A (demo) roles, branches ─────────────────────────────────────────────────────
        var rolesA = await EnsureSystemRolesAsync(db, TenantA);
        var a1 = Branch.Create(TenantA, "شعبه A1", "P1-A1").Value;
        var a2 = Branch.Create(TenantA, "شعبه A2", "P1-A2").Value;
        db.Branches.AddRange(a1, a2);
        BranchA1 = a1.Id; BranchA2 = a2.Id;

        // ── People ──────────────────────────────────────────────────────────────────────────────
        StudentA = AddPerson(db, TenantA, "هنرجو", "الف", PersonType.Student);
        StudentB = AddPerson(db, TenantA, "هنرجو", "ب", PersonType.Student);
        StudentUnassigned = AddPerson(db, TenantA, "هنرجو", "بی‌شعبه", PersonType.Student);
        GuardianA = AddPerson(db, TenantA, "ولی", "الف", PersonType.Guardian);
        GuardianA2 = AddPerson(db, TenantA, "ولی‌دوم", "الف", PersonType.Guardian);
        GuardianB = AddPerson(db, TenantA, "ولی", "ب", PersonType.Guardian);
        Grandparent = AddPerson(db, TenantA, "مادربزرگ", "الف", PersonType.Guardian);
        TeacherA = AddPerson(db, TenantA, "مدرس", "الف", PersonType.Teacher);
        TeacherB = AddPerson(db, TenantA, "مدرس", "ب", PersonType.Teacher);
        foreach (var sid in new[] { StudentA, StudentB, StudentUnassigned })
            db.StudentProfiles.Add(StudentProfile.Create(TenantA, sid, StudentStatus.Active).Value);

        // Multi-guardian child A (mother + father), grandparent without financial access; guardian B ↔ child B.
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, GuardianA, StudentA, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, GuardianA2, StudentA, "Father", isPrimary: false));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, Grandparent, StudentA, "Grandparent", isPrimary: false, financialAccess: false));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, GuardianB, StudentB, "Mother"));

        // ── Classes, sessions, enrollments, attendance, invoices ────────────────────────────────
        var classA = ClassGroup.Create(TenantA, BranchA1, Guid.NewGuid(), TeacherA, "کلاس الف", "P1-CA", 1, 10, now.AddDays(-10)).Value;
        var classB = ClassGroup.Create(TenantA, BranchA2, Guid.NewGuid(), TeacherB, "کلاس ب", "P1-CB", 1, 10, now.AddDays(-10)).Value;
        db.ClassGroups.AddRange(classA, classB);
        ClassA = classA.Id; ClassB = classB.Id;

        var today = now.Date.AddHours(Math.Min(now.Hour + 1, 22));
        var sessionA = ClassSession.Create(TenantA, ClassA, 1, today, today.AddMinutes(50), TeacherA).Value;
        var sessionB = ClassSession.Create(TenantA, ClassB, 1, today, today.AddMinutes(50), TeacherB).Value;
        db.ClassSessions.AddRange(sessionA, sessionB);
        SessionA = sessionA.Id; SessionB = sessionB.Id;

        var enrollmentA = Enrollment.Create(TenantA, StudentA, ClassA, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        var enrollmentB = Enrollment.Create(TenantA, StudentB, ClassB, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
        db.Enrollments.AddRange(enrollmentA, enrollmentB);
        EnrollmentA = enrollmentA.Id; EnrollmentB = enrollmentB.Id;

        var attA = new AttendanceRecord(TenantA, SessionA, StudentA, AttendanceStatus.Present, AttendanceChannelType.TeacherApp, now, 0, null, null, null);
        var attB = new AttendanceRecord(TenantA, SessionB, StudentB, AttendanceStatus.Absent, AttendanceChannelType.TeacherApp, now, 0, null, null, null);
        db.AttendanceRecords.AddRange(attA, attB);
        AttendanceA = attA.Id; AttendanceB = attB.Id;

        InvoiceA = AddIssuedInvoice(db, TenantA, StudentA, "P1-INV-A");
        InvoiceB = AddIssuedInvoice(db, TenantA, StudentB, "P1-INV-B");

        // ── Accounts (Tenant A) ─────────────────────────────────────────────────────────────────
        AddUser(db, hasher, TenantA, StudentA, "p1_student_a", rolesA["Student"]);
        AddUser(db, hasher, TenantA, StudentB, "p1_student_b", rolesA["Student"]);
        AddUser(db, hasher, TenantA, GuardianA, "p1_guardian_a", rolesA["Guardian"]);
        AddUser(db, hasher, TenantA, GuardianA2, "p1_guardian_a2", rolesA["Guardian"]);
        AddUser(db, hasher, TenantA, GuardianB, "p1_guardian_b", rolesA["Guardian"]);
        AddUser(db, hasher, TenantA, Grandparent, "p1_grandparent", rolesA["Guardian"]);
        AddUser(db, hasher, TenantA, TeacherA, "p1_teacher_a", rolesA["Teacher"]);
        AddUser(db, hasher, TenantA, TeacherB, "p1_teacher_b", rolesA["Teacher"]);
        var bmPerson = AddPerson(db, TenantA, "مدیر", "شعبه‌الف", PersonType.Staff);
        AddUser(db, hasher, TenantA, bmPerson, "p1_branch_manager_a1", rolesA["BranchManager"], new[] { BranchA1 });
        var bmUnassigned = AddPerson(db, TenantA, "مدیر", "بی‌شعبه", PersonType.Staff);
        AddUser(db, hasher, TenantA, bmUnassigned, "p1_branch_manager_none", rolesA["BranchManager"]);
        var managerPerson = AddPerson(db, TenantA, "مدیر", "کل", PersonType.Staff);
        AddUser(db, hasher, TenantA, managerPerson, "p1_academy_manager", rolesA["AcademyManager"]);
        var disabledPerson = AddPerson(db, TenantA, "کاربر", "غیرفعال‌شونده", PersonType.Staff);
        AddUser(db, hasher, TenantA, disabledPerson, "p1_soon_disabled", rolesA["Receptionist"], new[] { BranchA1 });

        // ── Tenant B ───────────────────────────────────────────────────────────────────────────
        var tenantB = Tenant.Create("آموزشگاه ب", "p1-tenant-b-" + Guid.NewGuid().ToString("N")[..6]).Value;
        db.Tenants.Add(tenantB);
        TenantB = tenantB.Id;
        var rolesB = await EnsureSystemRolesAsync(db, TenantB);
        var b1 = Branch.Create(TenantB, "شعبه B1", "P1-B1").Value;
        db.Branches.Add(b1);
        BranchB1 = b1.Id;
        StudentTenantB = AddPerson(db, TenantB, "هنرجو", "آموزشگاه‌ب", PersonType.Student);
        db.StudentProfiles.Add(StudentProfile.Create(TenantB, StudentTenantB, StudentStatus.Active).Value);
        var ownerB = AddPerson(db, TenantB, "مالک", "آموزشگاه‌ب", PersonType.Staff);
        AddUser(db, hasher, TenantB, ownerB, "p1_owner_b", rolesB["AcademyOwner"]);

        await db.SaveChangesAsync();
    }

    public Task DisposeAsync()
    {
        Client.Dispose();
        return Factory.DisposeAsync().AsTask();
    }

    public async Task<string> TokenAsync(string username)
    {
        if (_tokens.TryGetValue(username, out var cached)) return cached;
        var res = await Client.PostAsJsonAsync("/api/v1/auth/login", new { username, password = username == "admin" ? "Admin@123456" : Password });
        Assert.True(res.IsSuccessStatusCode, $"login {username}: {(int)res.StatusCode} {await res.Content.ReadAsStringAsync()}");
        var token = (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;
        _tokens[username] = token;
        return token;
    }

    public async Task<HttpResponseMessage> SendAsync(HttpMethod method, string url, string username, object? body = null, Action<HttpRequestMessage>? configure = null)
    {
        var token = await TokenAsync(username);
        using var req = new HttpRequestMessage(method, url);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        if (body != null) req.Content = JsonContent.Create(body);
        configure?.Invoke(req);
        return await Client.SendAsync(req);
    }

    public Task<HttpResponseMessage> GetAsync(string url, string username) => SendAsync(HttpMethod.Get, url, username);

    private static async Task<Dictionary<string, Guid>> EnsureSystemRolesAsync(AppDbContext db, Guid tenantId)
    {
        var existing = await db.Roles.IgnoreQueryFilters().Where(r => r.TenantId == tenantId).ToListAsync();
        var result = new Dictionary<string, Guid>();
        foreach (var def in AppRole.CreateDefaultSystemRoles(tenantId))
        {
            var match = existing.FirstOrDefault(r => r.Name == def.Name);
            if (match == null)
            {
                db.Roles.Add(def);
                match = def;
            }
            else
            {
                match.SetPermissions(def.Permissions); // make the fixture use the Phase 1 defaults
            }
            result[def.Name] = match.Id;
        }
        return result;
    }

    private static Guid AddPerson(AppDbContext db, Guid tenantId, string first, string last, PersonType type)
    {
        var p = Person.Create(tenantId, first, last, type, PhoneNumber.Create("0912" + Random.Shared.Next(1000000, 9999999)).Value).Value;
        db.Persons.Add(p);
        return p.Id;
    }

    private static void AddUser(AppDbContext db, IPasswordHasher hasher, Guid tenantId, Guid personId, string username, Guid roleId, IEnumerable<Guid>? branches = null)
    {
        db.Users.Add(AppUser.Create(tenantId, personId, username, hasher.HashPassword(Password), roleIds: new[] { roleId }, assignedBranchIds: branches).Value);
    }

    private static Guid AddIssuedInvoice(AppDbContext db, Guid tenantId, Guid studentId, string number)
    {
        var invoice = Invoice.Create(tenantId, Guid.NewGuid(), studentId, number + "-" + Guid.NewGuid().ToString("N")[..4]).Value;
        invoice.AddItem("شهریه", Money.FromTomans(500_000));
        invoice.Issue(DateTime.UtcNow.AddDays(10));
        db.Invoices.Add(invoice);
        return invoice.Id;
    }
}

/// <summary>
/// Phase 1 — Identity &amp; Access Scope security matrix (prompt §43–§48, §52). Each test names the cross-user access
/// that used to succeed. Denials on a specific object are 404 (existence not revealed); missing capabilities are 403.
/// </summary>
public class Phase1AccessScopeTests : IClassFixture<Phase1ScopeFixture>
{
    private readonly Phase1ScopeFixture _f;

    public Phase1AccessScopeTests(Phase1ScopeFixture fixture) => _f = fixture;

    private static async Task<JsonElement> JsonAsync(HttpResponseMessage res)
    {
        var text = await res.Content.ReadAsStringAsync();
        Assert.True(res.IsSuccessStatusCode, $"{(int)res.StatusCode}: {text}");
        return JsonDocument.Parse(text).RootElement;
    }

    private static bool IsDenied(HttpResponseMessage res) =>
        res.StatusCode is HttpStatusCode.Forbidden or HttpStatusCode.NotFound;

    private static List<Guid> Ids(JsonElement array, string property) =>
        array.EnumerateArray().Select(e => e.GetProperty(property).GetGuid()).ToList();

    // ── Identity (§4, §5, §41) ────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Me_ResolvesUserPersonTenantAndScopeFromServer()
    {
        var me = await JsonAsync(await _f.GetAsync("/api/v1/me", "p1_student_a"));
        Assert.Equal(_f.StudentA, me.GetProperty("personId").GetGuid());
        Assert.Equal(_f.TenantA, me.GetProperty("tenantId").GetGuid());
        Assert.Equal("Student", me.GetProperty("dataScope").GetString());

        var bm = await JsonAsync(await _f.GetAsync("/api/v1/me", "p1_branch_manager_a1"));
        Assert.Equal("Branch", bm.GetProperty("dataScope").GetString());
        Assert.Equal(new[] { _f.BranchA1 }, bm.GetProperty("branchIds").EnumerateArray().Select(x => x.GetGuid()).ToArray());

        var manager = await JsonAsync(await _f.GetAsync("/api/v1/me", "p1_academy_manager"));
        Assert.Equal("AcademyWide", manager.GetProperty("dataScope").GetString());
    }

    [Fact]
    public async Task AccessToken_CarriesPersonClaim()
    {
        var token = await _f.TokenAsync("p1_teacher_a");
        var payload = token.Split('.')[1].Replace('-', '+').Replace('_', '/');
        payload = payload.PadRight(payload.Length + (4 - payload.Length % 4) % 4, '=');
        var json = JsonDocument.Parse(Convert.FromBase64String(payload)).RootElement;
        Assert.Equal(_f.TeacherA.ToString(), json.GetProperty("pid").GetString());
    }

    [Fact]
    public async Task BranchManagerWithoutAssignment_IsFlaggedAndSeesNoBranchData()
    {
        var me = await JsonAsync(await _f.GetAsync("/api/v1/me", "p1_branch_manager_none"));
        Assert.Contains("scope.branch_assignment_required", me.GetProperty("warnings").EnumerateArray().Select(w => w.GetString()));

        var students = Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p1_branch_manager_none")), "personId");
        Assert.DoesNotContain(_f.StudentA, students);
        Assert.DoesNotContain(_f.StudentB, students);

        var classes = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/classes", "p1_branch_manager_none")), "id");
        Assert.Empty(classes.Intersect(new[] { _f.ClassA, _f.ClassB }));

        var review = await JsonAsync(await _f.GetAsync("/api/v1/admin/identity-review", "p1_academy_manager"));
        Assert.Contains(review.GetProperty("items").EnumerateArray(),
            i => i.GetProperty("username").GetString() == "p1_branch_manager_none");
    }

    // ── Student (§43) ─────────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Student_OwnProfileEnrollmentAttendanceInvoice_Allowed()
    {
        var profile = await JsonAsync(await _f.GetAsync("/api/v1/me/student", "p1_student_a"));
        Assert.Equal(_f.StudentA, profile.GetProperty("personId").GetGuid());

        var enrollments = Ids(await JsonAsync(await _f.GetAsync("/api/v1/me/student/enrollments", "p1_student_a")), "enrollmentId");
        Assert.Equal(new[] { _f.EnrollmentA }, enrollments);

        var attendance = Ids(await JsonAsync(await _f.GetAsync("/api/v1/me/student/attendance", "p1_student_a")), "attendanceId");
        Assert.Equal(new[] { _f.AttendanceA }, attendance);

        var invoices = Ids(await JsonAsync(await _f.GetAsync("/api/v1/me/student/invoices", "p1_student_a")), "invoiceId");
        Assert.Equal(new[] { _f.InvoiceA }, invoices);

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/me/student/invoices/{_f.InvoiceA}", "p1_student_a")).StatusCode);
    }

    [Fact]
    public async Task Student_OtherStudentsData_Denied()
    {
        Assert.True(IsDenied(await _f.GetAsync($"/api/v1/people/students/{_f.StudentB}/360", "p1_student_a")));
        Assert.True(IsDenied(await _f.GetAsync($"/api/v1/academic/enrollments/{_f.EnrollmentB}", "p1_student_a")));
        Assert.True(IsDenied(await _f.GetAsync("/api/v1/finance/invoices", "p1_student_a")));
        Assert.True(IsDenied(await _f.GetAsync("/api/v1/people/students", "p1_student_a")));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/student/invoices/{_f.InvoiceB}", "p1_student_a")).StatusCode);
        // Previously any finance.read holder (incl. every student) could fetch any family's receipt by id.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/parent/invoices/{_f.InvoiceB}/receipt", "p1_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/parent/invoices/{_f.InvoiceA}/receipt", "p1_student_a")).StatusCode);
    }

    [Fact]
    public async Task Student_CannotStartOnlinePaymentForAnotherStudentsInvoice()
    {
        var res = await _f.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p1_student_a",
            new { invoiceId = _f.InvoiceB, idempotencyKey = Guid.NewGuid().ToString(), amountRials = 1000 });
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    [Fact]
    public async Task Student_ClassListAndOtherRoleEndpoints_NotAcademyWide()
    {
        // classes.read was removed from the Student role — own classes come from /me/student/enrollments.
        Assert.True(IsDenied(await _f.GetAsync("/api/v1/academic/classes", "p1_student_a")));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync("/api/v1/me/guardian", "p1_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync("/api/v1/me/teacher", "p1_student_a")).StatusCode);
    }

    // ── Guardian (§14–§16, §33, §44) ──────────────────────────────────────────────────────────────

    [Fact]
    public async Task Guardian_SeesOnlyLinkedChildren()
    {
        var me = await JsonAsync(await _f.GetAsync("/api/v1/me/guardian", "p1_guardian_a"));
        Assert.Equal(new[] { _f.StudentA }, Ids(me.GetProperty("children"), "studentPersonId"));

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentA}", "p1_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentB}", "p1_guardian_a")).StatusCode);
    }

    [Fact]
    public async Task Guardian_ChildAttendanceAndInvoice_AllowedOnlyForLinkedChild()
    {
        var att = Ids(await JsonAsync(await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentA}/attendance", "p1_guardian_a")), "attendanceId");
        Assert.Equal(new[] { _f.AttendanceA }, att);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentB}/attendance", "p1_guardian_a")).StatusCode);

        var inv = Ids(await JsonAsync(await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentA}/invoices", "p1_guardian_a")), "invoiceId");
        Assert.Equal(new[] { _f.InvoiceA }, inv);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentB}/invoices", "p1_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/guardian/invoices/{_f.InvoiceB}", "p1_guardian_a")).StatusCode);
    }

    [Fact]
    public async Task Guardian_LegacyParentEndpoints_ScopedToLinkedChildren()
    {
        // Previously ?studentPersonId= returned any family's installments and no parameter returned all of them.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/parent/installments?studentPersonId={_f.StudentB}", "p1_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync("/api/v1/parent/installments", "p1_guardian_a")).StatusCode);

        // Previously the first five students of the tenant with fabricated balances.
        var overview = await JsonAsync(await _f.GetAsync("/api/v1/parent/family-overview", "p1_guardian_a"));
        Assert.Equal(new[] { _f.StudentA }, Ids(overview.GetProperty("children"), "personId"));

        // Previously any guardian could open another family's dashboard by changing the id in the URL.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/b2c/parents/{_f.GuardianB}/dashboard", "p1_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/b2c/parents/{_f.GuardianA}/dashboard", "p1_guardian_a")).StatusCode);

        Assert.True(IsDenied(await _f.GetAsync("/api/v1/finance/invoices", "p1_guardian_a")));
        Assert.True(IsDenied(await _f.GetAsync("/api/v1/people/students", "p1_guardian_a")));
    }

    [Fact]
    public async Task MultiGuardian_BothParentsSeeTheSameChild()
    {
        var mother = await JsonAsync(await _f.GetAsync("/api/v1/me/guardian", "p1_guardian_a"));
        var father = await JsonAsync(await _f.GetAsync("/api/v1/me/guardian", "p1_guardian_a2"));
        Assert.Contains(_f.StudentA, Ids(mother.GetProperty("children"), "studentPersonId"));
        Assert.Contains(_f.StudentA, Ids(father.GetProperty("children"), "studentPersonId"));
    }

    [Fact]
    public async Task Guardian_RelationshipWithoutFinancialAccess_SeesAttendanceButNotInvoices()
    {
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentA}/attendance", "p1_grandparent")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/guardian/children/{_f.StudentA}/invoices", "p1_grandparent")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/parent/invoices/{_f.InvoiceA}/receipt", "p1_grandparent")).StatusCode);
        var res = await _f.SendAsync(HttpMethod.Post, "/api/v1/finance/payments/initiate", "p1_grandparent",
            new { invoiceId = _f.InvoiceA, idempotencyKey = Guid.NewGuid().ToString(), amountRials = 1000 });
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    // ── Teacher (§17–§19, §45) ────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Teacher_ClassListIsAssignmentBased()
    {
        var classes = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/classes", "p1_teacher_a")), "id");
        Assert.Contains(_f.ClassA, classes);
        Assert.DoesNotContain(_f.ClassB, classes);

        var mine = Ids(await JsonAsync(await _f.GetAsync("/api/v1/me/teacher/classes", "p1_teacher_a")), "id");
        Assert.Equal(new[] { _f.ClassA }, mine);
    }

    [Fact]
    public async Task Teacher_RosterOnlyForOwnClass()
    {
        var roster = Ids(await JsonAsync(await _f.GetAsync($"/api/v1/me/teacher/classes/{_f.ClassA}/students", "p1_teacher_a")), "studentPersonId");
        Assert.Equal(new[] { _f.StudentA }, roster);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/me/teacher/classes/{_f.ClassB}/students", "p1_teacher_a")).StatusCode);
    }

    [Fact]
    public async Task Teacher_CannotWriteAttendanceOrFinalizeAnotherTeachersSession()
    {
        var foreign = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionB}/mark", "p1_teacher_a",
            new { studentPersonId = _f.StudentB, status = 1 });
        Assert.Equal(HttpStatusCode.NotFound, foreign.StatusCode);

        var finalize = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionB}/finalize", "p1_teacher_a");
        Assert.Equal(HttpStatusCode.NotFound, finalize.StatusCode);

        var own = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionA}/mark", "p1_teacher_a",
            new { studentPersonId = _f.StudentA, status = 1 });
        Assert.Equal(HttpStatusCode.OK, own.StatusCode);
    }

    [Fact]
    public async Task Teacher_WeeklyScheduleAndTodaySessions_IgnoreForeignTeacherId()
    {
        var schedule = await JsonAsync(await _f.GetAsync($"/api/v1/academic/classes/weekly-schedule?teacherId={_f.TeacherB}", "p1_teacher_a"));
        Assert.Equal(0, schedule.GetProperty("totalClasses").GetInt32());

        var today = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/attendance/sessions/today", "p1_teacher_a")), "id");
        Assert.Contains(_f.SessionA, today);
        Assert.DoesNotContain(_f.SessionB, today);
    }

    // ── Branch manager (§20, §46) ─────────────────────────────────────────────────────────────────

    [Fact]
    public async Task BranchManager_ListDetailSearchLimitedToAssignedBranch()
    {
        var students = Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p1_branch_manager_a1")), "personId");
        Assert.Contains(_f.StudentA, students);
        Assert.DoesNotContain(_f.StudentB, students);
        Assert.DoesNotContain(_f.StudentTenantB, students);

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/people/students/{_f.StudentA}/360", "p1_branch_manager_a1")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/people/students/{_f.StudentB}/360", "p1_branch_manager_a1")).StatusCode);

        var classes = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/classes", "p1_branch_manager_a1")), "id");
        Assert.Contains(_f.ClassA, classes);
        Assert.DoesNotContain(_f.ClassB, classes);

        var invoices = Ids(await JsonAsync(await _f.GetAsync("/api/v1/finance/invoices", "p1_branch_manager_a1")), "id");
        Assert.Contains(_f.InvoiceA, invoices);
        Assert.DoesNotContain(_f.InvoiceB, invoices);

        var enrollments = await JsonAsync(await _f.GetAsync("/api/v1/academic/enrollments?pageSize=100", "p1_branch_manager_a1"));
        var enrollmentIds = Ids(enrollments.GetProperty("items"), "id");
        Assert.Contains(_f.EnrollmentA, enrollmentIds);
        Assert.DoesNotContain(_f.EnrollmentB, enrollmentIds);
    }

    [Fact]
    public async Task BranchManager_SearchDoesNotRevealOtherBranchStudents()
    {
        var res = await JsonAsync(await _f.SendAsync(HttpMethod.Post, "/api/v1/people/students/duplicate-check", "p1_branch_manager_a1",
            new { firstName = "هنرجو", lastName = "ب" }));
        Assert.DoesNotContain(_f.StudentB.ToString(), res.GetRawText());
    }

    [Fact]
    public async Task BranchManager_WritesOutsideBranch_Denied()
    {
        var foreignSession = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionB}/mark", "p1_branch_manager_a1",
            new { studentPersonId = _f.StudentB, status = 1 });
        Assert.Equal(HttpStatusCode.NotFound, foreignSession.StatusCode);

        var foreignInvoice = await _f.SendAsync(HttpMethod.Post, $"/api/v1/finance/invoices/{_f.InvoiceB}/cancel", "p1_branch_manager_a1", new { reason = "x" });
        Assert.Equal(HttpStatusCode.NotFound, foreignInvoice.StatusCode);

        var statusChange = await _f.SendAsync(HttpMethod.Put, $"/api/v1/people/students/{_f.StudentB}/status", "p1_branch_manager_a1", new { newStatus = 2 });
        Assert.Equal(HttpStatusCode.NotFound, statusChange.StatusCode);

        var createClass = await _f.SendAsync(HttpMethod.Post, "/api/v1/academic/classes", "p1_branch_manager_a1", new
        {
            branchId = _f.BranchA2, courseLevelId = Guid.NewGuid(), teacherPersonId = _f.TeacherB,
            title = "کلاس غیرمجاز", code = "P1-X", minCapacity = 1, maxCapacity = 5, startDateUtc = DateTime.UtcNow.AddDays(3)
        });
        Assert.True(IsDenied(createClass) || createClass.StatusCode == HttpStatusCode.BadRequest);
        Assert.NotEqual(HttpStatusCode.Created, createClass.StatusCode);
        Assert.NotEqual(HttpStatusCode.OK, createClass.StatusCode);
    }

    [Fact]
    public async Task BranchManager_DashboardScopedAndAcademyAggregatesClosed()
    {
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync("/api/v1/admin/operations/dashboard-summary", "p1_branch_manager_a1")).StatusCode);
        // Phase 2 (P2) replaces Phase 1's temporary 403: the branch manager now gets a cash-flow summary computed over
        // their own branch only (numbers verified in Phase2AccessScopeTests); academy-wide aggregates stay closed.
        var branchCashflow = await _f.GetAsync("/api/v1/finance/cashflow-summary", "p1_branch_manager_a1");
        Assert.Equal(HttpStatusCode.OK, branchCashflow.StatusCode);
        Assert.Equal("Branch", (await JsonAsync(branchCashflow)).GetProperty("dataScope").GetString());
        Assert.Equal(HttpStatusCode.Forbidden, (await _f.GetAsync("/api/v1/tenants/export", "p1_branch_manager_a1")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync("/api/v1/finance/cashflow-summary", "p1_academy_manager")).StatusCode);
    }

    // ── Tenant (§22, §23, §47) ────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Tenant_HeaderCannotSwitchAuthenticatedTenant()
    {
        var res = await _f.SendAsync(HttpMethod.Get, "/api/v1/people/students", "p1_academy_manager",
            configure: r => r.Headers.Add("X-Tenant-Id", _f.TenantB.ToString()));
        Assert.Equal(HttpStatusCode.Forbidden, res.StatusCode);

        var same = await _f.SendAsync(HttpMethod.Get, "/api/v1/people/students", "p1_academy_manager",
            configure: r => r.Headers.Add("X-Tenant-Id", _f.TenantA.ToString()));
        Assert.Equal(HttpStatusCode.OK, same.StatusCode);
    }

    [Fact]
    public async Task Tenant_CrossTenantIdsAreNotFound()
    {
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/people/students/{_f.StudentTenantB}/360", "p1_academy_manager")).StatusCode);
        var list = Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p1_owner_b")), "personId");
        Assert.Contains(_f.StudentTenantB, list);
        Assert.DoesNotContain(_f.StudentA, list);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/people/students/{_f.StudentA}/360", "p1_owner_b")).StatusCode);
    }

    [Fact]
    public async Task Tenant_AnonymousHeaderDoesNotOpenProtectedData()
    {
        using var req = new HttpRequestMessage(HttpMethod.Get, "/api/v1/people/students");
        req.Headers.Add("X-Tenant-Id", _f.TenantA.ToString());
        var res = await _f.Client.SendAsync(req);
        Assert.Equal(HttpStatusCode.Unauthorized, res.StatusCode);
    }

    [Fact]
    public async Task Tenant_EfFiltersFailClosedWithoutTenantContext()
    {
        using var scope = _f.Factory.Services.CreateScope();
        var tenantContext = scope.ServiceProvider.GetRequiredService<TenantContext>();
        tenantContext.IsSystemContext = false; // an ordinary scope that forgot to set a tenant
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(0, await db.Persons.CountAsync());
        Assert.Equal(0, await db.Invoices.CountAsync());
    }

    [Fact]
    public async Task DeactivatedUser_ExistingAccessTokenStopsWorkingImmediately()
    {
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync("/api/v1/me", "p1_soon_disabled")).StatusCode);
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var user = await db.Users.IgnoreQueryFilters().FirstAsync(u => u.Username == "p1_soon_disabled");
            user.SetStatus(false);
            await db.SaveChangesAsync();
        }
        Assert.Equal(HttpStatusCode.Unauthorized, (await _f.GetAsync("/api/v1/me", "p1_soon_disabled")).StatusCode);
    }

    // ── ID tampering on writes / actor from claims (§6, §32, §48) ──────────────────────────────────

    [Fact]
    public async Task Guardian_CannotSubmitRequestForUnlinkedChild()
    {
        var res = await _f.SendAsync(HttpMethod.Post, "/api/v1/forms/requests/submit", "p1_guardian_a",
            new { studentPersonId = _f.StudentB, requestType = 1, reason = "x" });
        Assert.Equal(HttpStatusCode.NotFound, res.StatusCode);
    }

    [Fact]
    public async Task Student_CannotSendFeedbackOrJoinWaitlistAsAnotherStudent()
    {
        var feedback = await _f.SendAsync(HttpMethod.Post, "/api/v1/feedback/nps", "p1_student_a",
            new { studentPersonId = _f.StudentB, score = 10 });
        Assert.Equal(HttpStatusCode.NotFound, feedback.StatusCode);

        var waitlist = await _f.SendAsync(HttpMethod.Post, "/api/v1/waitlist/join", "p1_student_a",
            new { studentId = _f.StudentB, courseId = Guid.NewGuid(), classGroupId = _f.ClassB });
        Assert.Equal(HttpStatusCode.NotFound, waitlist.StatusCode);
    }

    // ── User switch (§52) ─────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task UserSwitch_NoServerSideCarryOverBetweenAccounts()
    {
        var a = await JsonAsync(await _f.GetAsync("/api/v1/me/student/invoices", "p1_student_a"));
        var b = await JsonAsync(await _f.GetAsync("/api/v1/me/student/invoices", "p1_student_b"));
        Assert.Equal(new[] { _f.InvoiceA }, Ids(a, "invoiceId"));
        Assert.Equal(new[] { _f.InvoiceB }, Ids(b, "invoiceId"));
        var again = await JsonAsync(await _f.GetAsync("/api/v1/me", "p1_student_a"));
        Assert.Equal(_f.StudentA, again.GetProperty("personId").GetGuid());
    }
}

/// <summary>Pure decision table of <see cref="AccessScope.Decide"/> (permission ≠ data scope, §9–§10).</summary>
public class AccessScopeDecisionTests
{
    private static IReadOnlySet<string> Perms(params string[] p) => p.ToHashSet();

    [Fact]
    public void FamilyPersonTypes_NeverBecomeTenantWide_EvenWithStaffPermissions()
    {
        Assert.Equal(DataScopeKind.Student, AccessScope.Decide(PersonType.Student, false, Perms(AppPermissions.StudentsRead, AppPermissions.ScopeAllBranches)));
        Assert.Equal(DataScopeKind.Guardian, AccessScope.Decide(PersonType.Guardian, false, Perms(AppPermissions.FinanceRead, "*")));
    }

    [Fact]
    public void StaffPermissionWithoutAllBranches_IsBranchScoped()
    {
        Assert.Equal(DataScopeKind.Branch, AccessScope.Decide(PersonType.Staff, false, Perms(AppPermissions.StudentsRead)));
        Assert.Equal(DataScopeKind.AcademyWide, AccessScope.Decide(PersonType.Staff, false, Perms(AppPermissions.StudentsRead, AppPermissions.ScopeAllBranches)));
    }

    [Fact]
    public void TeacherPermissions_AreAssignmentScoped()
    {
        var teacherPerms = AppRole.CreateDefaultSystemRoles(Guid.NewGuid()).Single(r => r.Name == "Teacher").Permissions.ToHashSet();
        Assert.Equal(DataScopeKind.Teacher, AccessScope.Decide(PersonType.Teacher, true, teacherPerms));
        Assert.Equal(DataScopeKind.None, AccessScope.Decide(PersonType.Staff, false, teacherPerms));
    }

    [Fact]
    public void DefaultFamilyRoles_NoLongerHoldTenantWideReadPermissions()
    {
        var roles = AppRole.CreateDefaultSystemRoles(Guid.NewGuid());
        var student = roles.Single(r => r.Name == "Student").Permissions;
        var guardian = roles.Single(r => r.Name == "Guardian").Permissions;
        foreach (var p in new[] { AppPermissions.StudentsRead, AppPermissions.FinanceRead, AppPermissions.AttendanceRead, AppPermissions.ClassesRead })
        {
            Assert.DoesNotContain(p, student);
            Assert.DoesNotContain(p, guardian);
        }
        Assert.Contains(AppPermissions.ScopeAllBranches, roles.Single(r => r.Name == "AcademyManager").Permissions);
        Assert.DoesNotContain(AppPermissions.ScopeAllBranches, roles.Single(r => r.Name == "BranchManager").Permissions);
    }
}
