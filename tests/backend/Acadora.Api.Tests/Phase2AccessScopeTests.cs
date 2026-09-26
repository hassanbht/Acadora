using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Deterministic Phase 2 fixture. Tenant A (demo tenant) with branches A1/A2 (+ Tenant B with branch B1):
/// <list type="bullet">
/// <item>Students: A, C (class A → branch A1), B (class B → branch A2), Multi (classes A and B), Unassigned + Unassigned2
/// (no enrollment, no home branch), HomeA1 (no enrollment, home branch A1).</item>
/// <item>Guardian A ↔ children A and B; grandparent ↔ A without financial access. Child C is unrelated to both.</item>
/// <item>Teacher A ↔ class A, teacher B ↔ class B. Sessions: A (today), B (today), A-cancelled, A-finalized, A-conflict.</item>
/// <item>Invoices (issued): A 500k (overdue), B 700k (overdue), C 300k, Multi 900k (overdue) tomans; expenses A1 100k, A2 250k.</item>
/// <item>Rooms A1/A2, placements A (assessor teacher A) / B (assessor teacher B), renewal offers A / B.</item>
/// </list>
/// Expected branch A1 aggregates (exclusive attribution): revenue 800k (A + C; Multi excluded), expenses 100k, overdue 1.
/// </summary>
public sealed class Phase2ScopeFixture : IAsyncLifetime
{
    public const string Password = "Ph2!Scope#Passw0rd";
    public AcadoraApiTestFactory Factory { get; } = new();
    public HttpClient Client { get; private set; } = null!;

    public Guid TenantA => DbSeeder.DemoTenantId;
    public Guid TenantB { get; private set; }
    public Guid BranchA1 { get; private set; }
    public Guid BranchA2 { get; private set; }

    public Guid StudentA { get; private set; }
    public Guid StudentB { get; private set; }
    public Guid StudentC { get; private set; }
    public Guid StudentMulti { get; private set; }
    public Guid StudentUnassigned { get; private set; }
    public Guid StudentUnassigned2 { get; private set; }
    public Guid StudentHomeA1 { get; private set; }
    public Guid GuardianA { get; private set; }
    public Guid TeacherA { get; private set; }
    public Guid TeacherB { get; private set; }

    public Guid ClassA { get; private set; }
    public Guid ClassB { get; private set; }
    public Guid SessionA { get; private set; }
    public Guid SessionB { get; private set; }
    public Guid SessionACancelled { get; private set; }
    public Guid SessionAFinalized { get; private set; }
    public Guid SessionAConflict { get; private set; }
    public Guid RoomA1 { get; private set; }
    public Guid RoomA2 { get; private set; }
    public Guid PlacementA { get; private set; }
    public Guid PlacementB { get; private set; }
    public Guid OfferA { get; private set; }
    public Guid OfferB { get; private set; }

    private readonly Dictionary<string, string> _tokens = new();

    public async Task InitializeAsync()
    {
        Client = Factory.CreateClient();
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var now = DateTime.UtcNow;

        var roles = await EnsureSystemRolesAsync(db, TenantA);
        // Branch-scoped accountant: the Accountant defaults minus scope.all_branches.
        var accountantPerms = AppRole.CreateDefaultSystemRoles(TenantA).Single(r => r.Name == "Accountant").Permissions
            .Where(p => p != AppPermissions.ScopeAllBranches).ToArray();
        var branchAccountant = AppRole.CreateCustom(TenantA, "P2BranchAccountant", "حسابدار شعبه", "حسابدار محدود به شعبه", accountantPerms).Value;
        db.Roles.Add(branchAccountant);

        var a1 = Branch.Create(TenantA, "شعبه P2-A1", "P2-A1").Value;
        var a2 = Branch.Create(TenantA, "شعبه P2-A2", "P2-A2").Value;
        db.Branches.AddRange(a1, a2);
        BranchA1 = a1.Id; BranchA2 = a2.Id;

        var roomA1 = Room.Create(TenantA, BranchA1, "کارگاه A1", "P2-R1", 12).Value;
        var roomA2 = Room.Create(TenantA, BranchA2, "کارگاه A2", "P2-R2", 12).Value;
        db.Rooms.AddRange(roomA1, roomA2);
        RoomA1 = roomA1.Id; RoomA2 = roomA2.Id;

        StudentA = AddStudent(db, "الف");
        StudentB = AddStudent(db, "ب");
        StudentC = AddStudent(db, "ج");
        StudentMulti = AddStudent(db, "چندشعبه");
        StudentUnassigned = AddStudent(db, "بی‌شعبه");
        StudentUnassigned2 = AddStudent(db, "بی‌شعبه۲");
        StudentHomeA1 = AddStudent(db, "خانه‌A1", homeBranch: BranchA1);
        GuardianA = AddPerson(db, "ولی", "P2", PersonType.Guardian);
        var grandparent = AddPerson(db, "مادربزرگ", "P2", PersonType.Guardian);
        TeacherA = AddPerson(db, "مدرس", "P2-A", PersonType.Teacher);
        TeacherB = AddPerson(db, "مدرس", "P2-B", PersonType.Teacher);
        db.TeacherProfiles.Add(TeacherProfile.Create(TenantA, TeacherA, assignedBranches: new[] { BranchA1 }).Value);
        db.TeacherProfiles.Add(TeacherProfile.Create(TenantA, TeacherB, assignedBranches: new[] { BranchA2 }).Value);

        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, GuardianA, StudentA, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, GuardianA, StudentB, "Mother"));
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(TenantA, grandparent, StudentA, "Grandparent", isPrimary: false, financialAccess: false));

        var courseId = Guid.NewGuid();
        var classA = ClassGroup.Create(TenantA, BranchA1, Guid.NewGuid(), TeacherA, "کلاس P2-A", "P2-CA", 1, 10, now.AddDays(-30)).Value;
        var classB = ClassGroup.Create(TenantA, BranchA2, Guid.NewGuid(), TeacherB, "کلاس P2-B", "P2-CB", 1, 10, now.AddDays(-30)).Value;
        db.ClassGroups.AddRange(classA, classB);
        ClassA = classA.Id; ClassB = classB.Id;

        var start = now.Date.AddHours(Math.Min(now.Hour + 1, 22));
        var sessionA = ClassSession.Create(TenantA, ClassA, 1, start, start.AddMinutes(50), TeacherA, RoomA1).Value;
        var sessionB = ClassSession.Create(TenantA, ClassB, 1, start, start.AddMinutes(50), TeacherB, RoomA2).Value;
        var cancelled = ClassSession.Create(TenantA, ClassA, 2, start.AddDays(1), start.AddDays(1).AddMinutes(50), TeacherA).Value;
        cancelled.CancelSession("تعطیلی");
        var finalized = ClassSession.Create(TenantA, ClassA, 3, start.AddDays(2), start.AddDays(2).AddMinutes(50), TeacherA).Value;
        typeof(ClassSession).GetProperty(nameof(ClassSession.Status))!.SetValue(finalized, SessionStatus.Finalized);
        var conflictSession = ClassSession.Create(TenantA, ClassA, 4, start.AddDays(3), start.AddDays(3).AddMinutes(50), TeacherA).Value;
        db.ClassSessions.AddRange(sessionA, sessionB, cancelled, finalized, conflictSession);
        SessionA = sessionA.Id; SessionB = sessionB.Id; SessionACancelled = cancelled.Id; SessionAFinalized = finalized.Id; SessionAConflict = conflictSession.Id;

        foreach (var (student, cls) in new[] { (StudentA, ClassA), (StudentC, ClassA), (StudentB, ClassB), (StudentMulti, ClassA), (StudentMulti, ClassB) })
        {
            var e = Enrollment.Create(TenantA, student, cls, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 12).Value;
            e.Confirm();
            db.Enrollments.Add(e);
        }

        db.AttendanceRecords.Add(new AttendanceRecord(TenantA, SessionA, StudentA, AttendanceStatus.Present, AttendanceChannelType.TeacherApp, now, 0, null, null, null));
        db.AttendanceRecords.Add(new AttendanceRecord(TenantA, SessionA, StudentC, AttendanceStatus.Absent, AttendanceChannelType.TeacherApp, now, 0, null, null, null));
        db.AttendanceRecords.Add(new AttendanceRecord(TenantA, SessionB, StudentB, AttendanceStatus.Present, AttendanceChannelType.TeacherApp, now, 0, null, null, null));

        AddInvoice(db, StudentA, 500_000, now.AddDays(-5));
        AddInvoice(db, StudentB, 700_000, now.AddDays(-5));
        AddInvoice(db, StudentC, 300_000, now.AddDays(10));
        AddInvoice(db, StudentMulti, 900_000, now.AddDays(-5));

        var creator = AddPerson(db, "کارمند", "P2", PersonType.Staff);
        db.Expenses.Add(Expense.Create(TenantA, "اجاره A1", ExpenseCategory.Rent, Money.FromTomans(100_000), now, creator, BranchA1).Value);
        db.Expenses.Add(Expense.Create(TenantA, "اجاره A2", ExpenseCategory.Rent, Money.FromTomans(250_000), now, creator, BranchA2).Value);

        var placementA = PlacementTest.Create(TenantA, StudentA, courseId, TeacherA, now.AddDays(2)).Value;
        var placementB = PlacementTest.Create(TenantA, StudentB, courseId, TeacherB, now.AddDays(2)).Value;
        db.PlacementTests.AddRange(placementA, placementB);
        PlacementA = placementA.Id; PlacementB = placementB.Id;

        var offerA = RenewalOffer.Create(TenantA, StudentA, ClassA, courseId, null, 10, Money.FromTomans(900_000)).Value;
        var offerB = RenewalOffer.Create(TenantA, StudentB, ClassB, courseId, null, 10, Money.FromTomans(900_000)).Value;
        db.RenewalOffers.AddRange(offerA, offerB);
        OfferA = offerA.Id; OfferB = offerB.Id;

        // Change feed rows the teacher devices would pull.
        db.SyncChangeFeed.Add(new SyncChangeFeedEntry { TenantId = TenantA, EntityType = "ClassSession", EntityId = SessionAFinalized, Action = "Upsert", DataJson = "{}", OccurredAtUtc = now });
        db.SyncChangeFeed.Add(new SyncChangeFeedEntry { TenantId = TenantA, EntityType = "ClassSession", EntityId = SessionB, Action = "Upsert", DataJson = "{}", OccurredAtUtc = now });

        AddUser(db, hasher, StudentA, "p2_student_a", roles["Student"]);
        AddUser(db, hasher, StudentB, "p2_student_b", roles["Student"]);
        AddUser(db, hasher, StudentC, "p2_student_c", roles["Student"]);
        AddUser(db, hasher, GuardianA, "p2_guardian_a", roles["Guardian"]);
        AddUser(db, hasher, grandparent, "p2_grandparent", roles["Guardian"]);
        AddUser(db, hasher, TeacherA, "p2_teacher_a", roles["Teacher"]);
        AddUser(db, hasher, TeacherB, "p2_teacher_b", roles["Teacher"]);
        AddUser(db, hasher, AddPerson(db, "مدیر", "A1", PersonType.Staff), "p2_bm_a1", roles["BranchManager"], new[] { BranchA1 });
        AddUser(db, hasher, AddPerson(db, "مدیر", "A2", PersonType.Staff), "p2_bm_a2", roles["BranchManager"], new[] { BranchA2 });
        AddUser(db, hasher, AddPerson(db, "حسابدار", "A1", PersonType.Staff), "p2_acct_a1", branchAccountant.Id, new[] { BranchA1 });
        AddUser(db, hasher, AddPerson(db, "مدیر", "کل", PersonType.Staff), "p2_academy_manager", roles["AcademyManager"]);

        var tenantB = Tenant.Create("آموزشگاه P2-B", "p2-tenant-b-" + Guid.NewGuid().ToString("N")[..6]).Value;
        db.Tenants.Add(tenantB);
        TenantB = tenantB.Id;
        var rolesB = await EnsureSystemRolesAsync(db, TenantB);
        var ownerB = Person.Create(TenantB, "مالک", "P2-B", PersonType.Staff, PhoneNumber.Create("0912" + Random.Shared.Next(1000000, 9999999)).Value).Value;
        db.Persons.Add(ownerB);
        db.Users.Add(AppUser.Create(TenantB, ownerB.Id, "p2_owner_b", hasher.HashPassword(Password), roleIds: new[] { rolesB["AcademyOwner"] }).Value);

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
        var res = await Client.PostAsJsonAsync("/api/v1/auth/login", new { username, password = Password });
        Assert.True(res.IsSuccessStatusCode, $"login {username}: {(int)res.StatusCode} {await res.Content.ReadAsStringAsync()}");
        var token = (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;
        _tokens[username] = token;
        return token;
    }

    public async Task<HttpResponseMessage> SendAsync(HttpMethod method, string url, string username, object? body = null, HttpContent? content = null)
    {
        var token = await TokenAsync(username);
        using var req = new HttpRequestMessage(method, url);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        if (content != null) req.Content = content;
        else if (body != null) req.Content = JsonContent.Create(body);
        return await Client.SendAsync(req);
    }

    public Task<HttpResponseMessage> GetAsync(string url, string username) => SendAsync(HttpMethod.Get, url, username);

    public async Task<Guid> UploadAsync(string username, string category, Guid? ownerPersonId = null, string? visibility = null, Guid? classGroupId = null)
    {
        var form = new MultipartFormDataContent
        {
            { new ByteArrayContent(Encoding.UTF8.GetBytes("phase2 " + Guid.NewGuid())), "file", "doc.pdf" },
            { new StringContent(category), "category" }
        };
        if (ownerPersonId != null) form.Add(new StringContent(ownerPersonId.Value.ToString()), "ownerPersonId");
        if (visibility != null) form.Add(new StringContent(visibility), "visibility");
        if (classGroupId != null) form.Add(new StringContent(classGroupId.Value.ToString()), "classGroupId");
        var res = await SendAsync(HttpMethod.Post, "/api/v1/storage/upload", username, content: form);
        var text = await res.Content.ReadAsStringAsync();
        Assert.True(res.StatusCode == HttpStatusCode.Created, $"upload by {username}: {(int)res.StatusCode} {text}");
        return JsonDocument.Parse(text).RootElement.GetProperty("fileId").GetGuid();
    }

    public async Task<HttpResponseMessage> TryUploadAsync(string username, string category, Guid? ownerPersonId)
    {
        var form = new MultipartFormDataContent
        {
            { new ByteArrayContent(Encoding.UTF8.GetBytes("x")), "file", "x.pdf" },
            { new StringContent(category), "category" }
        };
        if (ownerPersonId != null) form.Add(new StringContent(ownerPersonId.Value.ToString()), "ownerPersonId");
        return await SendAsync(HttpMethod.Post, "/api/v1/storage/upload", username, content: form);
    }

    public async Task<JsonElement> PushAsync(string username, params object[] commands)
    {
        var res = await SendAsync(HttpMethod.Post, "/api/v1/sync/commands", username, new { deviceId = "p2-device", commands });
        var text = await res.Content.ReadAsStringAsync();
        Assert.True(res.IsSuccessStatusCode, $"sync push {username}: {(int)res.StatusCode} {text}");
        return JsonDocument.Parse(text).RootElement;
    }

    public static object MarkCommand(Guid commandId, Guid sessionId, Guid studentId, string status) => new
    {
        commandId,
        commandType = "MarkAttendance",
        aggregateId = sessionId,
        payloadJson = JsonSerializer.Serialize(new { attendance = new[] { new { studentId, status, lateMinutes = 0 } } }),
        clientCreatedAtUtc = DateTime.UtcNow,
        deviceId = "p2-device"
    };

    private static async Task<Dictionary<string, Guid>> EnsureSystemRolesAsync(AppDbContext db, Guid tenantId)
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

    private Guid AddStudent(AppDbContext db, string last, Guid? homeBranch = null)
    {
        var id = AddPerson(db, "هنرجو", "P2-" + last, PersonType.Student);
        var profile = StudentProfile.Create(TenantA, id, StudentStatus.Active).Value;
        if (homeBranch is { } b) profile.AssignHomeBranch(b);
        db.StudentProfiles.Add(profile);
        return id;
    }

    private Guid AddPerson(AppDbContext db, string first, string last, PersonType type)
    {
        var p = Person.Create(TenantA, first, last, type, PhoneNumber.Create("0912" + Random.Shared.Next(1000000, 9999999)).Value).Value;
        db.Persons.Add(p);
        return p.Id;
    }

    private void AddUser(AppDbContext db, IPasswordHasher hasher, Guid personId, string username, Guid roleId, IEnumerable<Guid>? branches = null) =>
        db.Users.Add(AppUser.Create(TenantA, personId, username, hasher.HashPassword(Password), roleIds: new[] { roleId }, assignedBranchIds: branches).Value);

    private void AddInvoice(AppDbContext db, Guid studentId, long tomans, DateTime due)
    {
        var invoice = Invoice.Create(TenantA, Guid.NewGuid(), studentId, "P2-" + Guid.NewGuid().ToString("N")[..8]).Value;
        invoice.AddItem("شهریه", Money.FromTomans(tomans));
        invoice.Issue(due);
        db.Invoices.Add(invoice);
    }
}

/// <summary>
/// Phase 2 — complete data scope regression suite (prompt §23–§29): file ownership, offline attendance, branch
/// analytics (numbers, not only rows), unassigned students, placement, renewal, export scope and tenant isolation.
/// Object denials are 404 (existence not revealed); missing capability / aggregate scope is 403.
/// </summary>
public class Phase2AccessScopeTests : IClassFixture<Phase2ScopeFixture>
{
    private readonly Phase2ScopeFixture _f;

    public Phase2AccessScopeTests(Phase2ScopeFixture fixture) => _f = fixture;

    private static async Task<JsonElement> JsonAsync(HttpResponseMessage res)
    {
        var text = await res.Content.ReadAsStringAsync();
        Assert.True(res.IsSuccessStatusCode, $"{(int)res.StatusCode}: {text}");
        return JsonDocument.Parse(text).RootElement;
    }

    private static List<Guid> Ids(JsonElement array, string property) =>
        array.EnumerateArray().Select(e => e.GetProperty(property).GetGuid()).ToList();

    private static object Presign(Guid fileId) => new { mode = "download", fileId, expiryMinutes = 5 };

    // ── P0 File ownership (§24) ───────────────────────────────────────────────────────────────────

    [Fact]
    public async Task File_StudentOwnAllowed_OtherStudentDenied_OnEveryReadPath()
    {
        var fileA = await _f.UploadAsync("p2_student_a", "documents");

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{fileA}?inline=true", "p2_student_a")).StatusCode);
        var meta = await JsonAsync(await _f.GetAsync($"/api/v1/storage/files/{fileA}/metadata", "p2_student_a"));
        Assert.Equal(_f.StudentA, meta.GetProperty("ownerPersonId").GetGuid());
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Post, "/api/v1/storage/presigned-url", "p2_student_a", Presign(fileA))).StatusCode);

        // Student B tampering with the id: download, preview, metadata, presigned link — all 404.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_student_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{fileA}?inline=true", "p2_student_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/files/{fileA}/metadata", "p2_student_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, "/api/v1/storage/presigned-url", "p2_student_b", Presign(fileA))).StatusCode);
        // …and cannot delete it (no files.manage → 403 regardless of existence).
        Assert.Equal(HttpStatusCode.Forbidden, (await _f.SendAsync(HttpMethod.Delete, $"/api/v1/storage/files/{fileA}", "p2_student_b")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_student_a")).StatusCode);
    }

    [Fact]
    public async Task File_GuardianFollowsLinkAndFlags()
    {
        var childDoc = await _f.UploadAsync("p2_student_a", "documents");
        var childReceipt = await _f.UploadAsync("p2_student_a", "receipts");
        var unrelatedDoc = await _f.UploadAsync("p2_student_c", "documents");

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{childDoc}", "p2_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{childReceipt}", "p2_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{unrelatedDoc}", "p2_guardian_a")).StatusCode);
        // Grandparent: educational yes, financial papers no.
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{childDoc}", "p2_grandparent")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{childReceipt}", "p2_grandparent")).StatusCode);
    }

    [Fact]
    public async Task File_TeacherOnlyLearningArtefactsOfOwnStudents()
    {
        var homework = await _f.UploadAsync("p2_student_a", "assignments");
        var identity = await _f.UploadAsync("p2_student_a", "documents");

        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{homework}", "p2_teacher_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{homework}", "p2_teacher_b")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{identity}", "p2_teacher_a")).StatusCode);
    }

    [Fact]
    public async Task File_StaffFollowBranchScope_AndOtherTenantDenied()
    {
        var fileA = await _f.UploadAsync("p2_student_a", "documents");
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_bm_a1")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_bm_a2")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_academy_manager")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{fileA}", "p2_owner_b")).StatusCode);
    }

    [Fact]
    public async Task File_Delete_IsScopedAndSoft()
    {
        var own = await _f.UploadAsync("p2_student_a", "documents");
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Delete, $"/api/v1/storage/files/{own}", "p2_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{own}", "p2_student_a")).StatusCode);

        var other = await _f.UploadAsync("p2_student_a", "documents");
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Delete, $"/api/v1/storage/files/{other}", "p2_bm_a2")).StatusCode); // files.manage, other branch
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Delete, $"/api/v1/storage/files/{other}", "p2_bm_a1")).StatusCode);   // files.manage, in scope

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var rows = await db.StoredFiles.IgnoreQueryFilters().Where(f => f.Id == own || f.Id == other).ToListAsync();
        Assert.Equal(2, rows.Count);                                  // never physically deleted
        Assert.All(rows, r => Assert.NotNull(r.DeletedAtUtc));
        Assert.NotNull(rows.Single(r => r.Id == other).DeletedByUserId);
    }

    [Fact]
    public async Task File_UploadOwnershipCannotBeSpoofed()
    {
        // A student cannot attach a file to another student; a guardian may attach to a linked child only.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.TryUploadAsync("p2_student_a", "documents", _f.StudentB)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.TryUploadAsync("p2_guardian_a", "documents", _f.StudentC)).StatusCode);
        var forChild = await _f.UploadAsync("p2_guardian_a", "documents", _f.StudentA);
        var meta = await JsonAsync(await _f.GetAsync($"/api/v1/storage/files/{forChild}/metadata", "p2_student_a"));
        Assert.Equal(_f.StudentA, meta.GetProperty("ownerPersonId").GetGuid());

        // Family accounts cannot make a file academy-wide.
        var widened = await _f.UploadAsync("p2_student_a", "documents", visibility: "Academy");
        var widenedMeta = await JsonAsync(await _f.GetAsync($"/api/v1/storage/files/{widened}/metadata", "p2_student_a"));
        Assert.Equal("Private", widenedMeta.GetProperty("visibility").GetString());
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/storage/download/{widened}", "p2_student_b")).StatusCode);
    }

    [Fact]
    public async Task PersonDocuments_PersistedAndScoped()
    {
        var fileId = await _f.UploadAsync("p2_guardian_a", "documents", _f.StudentA);
        var created = await JsonAsync(await _f.SendAsync(HttpMethod.Post, "/api/v1/documents/upload", "p2_guardian_a", new
        {
            personId = _f.StudentA, docType = (int)DocumentType.BirthCertificate, title = "شناسنامه",
            fileStoragePath = fileId.ToString(), fileSha256Hash = "sha256-p2", expiryDate = (string?)null
        }));
        var docId = created.GetProperty("id").GetGuid();

        // A document cannot point at somebody else's file.
        var otherFile = await _f.UploadAsync("p2_student_c", "documents");
        var spoof = await _f.SendAsync(HttpMethod.Post, "/api/v1/documents/upload", "p2_guardian_a", new
        {
            personId = _f.StudentA, docType = (int)DocumentType.BirthCertificate, title = "جعلی",
            fileStoragePath = otherFile.ToString(), fileSha256Hash = "sha256-p2", expiryDate = (string?)null
        });
        Assert.Equal(HttpStatusCode.BadRequest, spoof.StatusCode);

        Assert.Contains(docId, Ids(await JsonAsync(await _f.GetAsync($"/api/v1/documents/person/{_f.StudentA}", "p2_student_a")), "id"));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/documents/person/{_f.StudentC}", "p2_guardian_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/documents/person/{_f.StudentA}", "p2_teacher_a")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/documents/{docId}", "p2_bm_a2")).StatusCode);

        var verified = await JsonAsync(await _f.SendAsync(HttpMethod.Put, $"/api/v1/documents/{docId}/verify", "p2_bm_a1", new { status = (int)DocumentVerificationStatus.Approved }));
        Assert.Equal("Approved", verified.GetProperty("status").GetString());
        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var doc = await db.PersonDocuments.SingleAsync(d => d.Id == docId);
        var bmUserId = await db.Users.Where(u => u.Username == "p2_bm_a1").Select(u => u.Id).SingleAsync();
        Assert.Equal(bmUserId, doc.VerifiedByUserId); // reviewer from the token
    }

    // ── P1 Offline attendance (§25) ───────────────────────────────────────────────────────────────

    [Fact]
    public async Task Offline_OwnSessionEnrolledStudent_AppliedAndWritten_UnrelatedStudentRejected()
    {
        var ok = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionA, _f.StudentA, "late"));
        Assert.Equal("Applied", ok.GetProperty("results")[0].GetProperty("status").GetString());

        var unrelated = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionA, _f.StudentB, "present"));
        Assert.Equal("Rejected", unrelated.GetProperty("results")[0].GetProperty("status").GetString());

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(AttendanceStatus.Late, (await db.AttendanceRecords.SingleAsync(a => a.ClassSessionId == _f.SessionA && a.StudentPersonId == _f.StudentA)).Status);
        Assert.False(await db.AttendanceRecords.AnyAsync(a => a.ClassSessionId == _f.SessionA && a.StudentPersonId == _f.StudentB));
    }

    [Fact]
    public async Task Offline_OtherTeachersCancelledAndFinalizedSessions()
    {
        var other = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionB, _f.StudentB, "present"));
        Assert.Equal("Rejected", other.GetProperty("results")[0].GetProperty("status").GetString());

        var cancelled = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionACancelled, _f.StudentA, "present"));
        Assert.Equal("Rejected", cancelled.GetProperty("results")[0].GetProperty("status").GetString());

        var finalized = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionAFinalized, _f.StudentA, "present"));
        Assert.Equal("Conflict", finalized.GetProperty("results")[0].GetProperty("status").GetString());

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.False(await db.AttendanceRecords.AnyAsync(a => a.ClassSessionId == _f.SessionACancelled || a.ClassSessionId == _f.SessionAFinalized));
        Assert.False(await db.AttendanceRecords.AnyAsync(a => a.ClassSessionId == _f.SessionB && a.RecordedByUserId != null));
    }

    [Fact]
    public async Task Offline_DuplicateCommand_IsIdempotent()
    {
        var commandId = Guid.NewGuid();
        var cmd = Phase2ScopeFixture.MarkCommand(commandId, _f.SessionA, _f.StudentC, "absent");

        var first = await _f.PushAsync("p2_teacher_a", cmd, cmd); // same command twice in one batch
        Assert.Equal(new[] { "Applied", "Duplicate" }, first.GetProperty("results").EnumerateArray().Select(r => r.GetProperty("status").GetString()).ToArray());
        var retry = await _f.PushAsync("p2_teacher_a", cmd);
        Assert.Equal("Duplicate", retry.GetProperty("results")[0].GetProperty("status").GetString());

        // The same commandId from another user is refused and does not reveal the stored result.
        var hijack = await _f.PushAsync("p2_bm_a1", cmd);
        Assert.Equal("Rejected", hijack.GetProperty("results")[0].GetProperty("status").GetString());

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(1, await db.SyncCommandLogs.CountAsync(c => c.CommandId == commandId));
        Assert.Equal(1, await db.AttendanceRecords.CountAsync(a => a.ClassSessionId == _f.SessionA && a.StudentPersonId == _f.StudentC));
    }

    [Fact]
    public async Task Offline_PresentVsNewerOnlineAbsentBySomeoneElse_IsConflictNotOverwrite()
    {
        // Admin records Absent online, then the teacher's offline "Present" arrives.
        var online = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionAConflict}/mark", "p2_bm_a1", new
        {
            studentPersonId = _f.StudentA, status = (int)AttendanceStatus.Absent, channel = (int)AttendanceChannelType.Reception, lateMinutes = 0, notes = "online"
        });
        Assert.Equal(HttpStatusCode.OK, online.StatusCode);

        var offline = await _f.PushAsync("p2_teacher_a", Phase2ScopeFixture.MarkCommand(Guid.NewGuid(), _f.SessionAConflict, _f.StudentA, "present"));
        var result = offline.GetProperty("results")[0];
        Assert.Equal("Conflict", result.GetProperty("status").GetString());
        Assert.Contains("Absent", result.GetProperty("serverState").GetString());

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(AttendanceStatus.Absent, (await db.AttendanceRecords.SingleAsync(a => a.ClassSessionId == _f.SessionAConflict && a.StudentPersonId == _f.StudentA)).Status);
    }

    [Fact]
    public async Task OnlineMark_SameGateAsOffline()
    {
        var unrelated = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionA}/mark", "p2_teacher_a", new
        {
            studentPersonId = _f.StudentB, status = (int)AttendanceStatus.Present, channel = (int)AttendanceChannelType.TeacherApp, lateMinutes = 0
        });
        Assert.Equal(HttpStatusCode.UnprocessableEntity, unrelated.StatusCode);

        var finalized = await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/attendance/sessions/{_f.SessionAFinalized}/mark", "p2_teacher_a", new
        {
            studentPersonId = _f.StudentA, status = (int)AttendanceStatus.Present, channel = (int)AttendanceChannelType.TeacherApp, lateMinutes = 0
        });
        Assert.Equal(HttpStatusCode.Conflict, finalized.StatusCode);
    }

    [Fact]
    public async Task OfflinePull_TeacherReceivesOnlyOwnSessionChanges()
    {
        var pull = await JsonAsync(await _f.GetAsync("/api/v1/sync/pull?cursor=0&limit=500", "p2_teacher_a"));
        var entityIds = pull.GetProperty("changes").EnumerateArray().Select(c => c.GetProperty("entityId").GetGuid()).ToList();
        Assert.Contains(_f.SessionAFinalized, entityIds);
        Assert.DoesNotContain(_f.SessionB, entityIds);
    }

    // ── P2 Branch analytics (§26) — numbers, not rows ─────────────────────────────────────────────

    [Fact]
    public async Task BranchKpis_ExcludeOtherBranchesFromTotals()
    {
        var a1 = await JsonAsync(await _f.GetAsync("/api/v1/analytics/kpis", "p2_acct_a1"));
        Assert.Equal("Branch", a1.GetProperty("dataScope").GetString());
        Assert.Equal(800_000, a1.GetProperty("totalRevenueTomans").GetInt64());   // A 500k + C 300k; B and Multi excluded
        Assert.Equal(100_000, a1.GetProperty("directExpensesTomans").GetInt64());
        Assert.False(a1.GetProperty("teacherPayoutsIncluded").GetBoolean());

        var bmA2 = await JsonAsync(await _f.GetAsync("/api/v1/analytics/kpis", "p2_bm_a2"));
        Assert.Equal(700_000, bmA2.GetProperty("totalRevenueTomans").GetInt64());
        Assert.Equal(250_000, bmA2.GetProperty("directExpensesTomans").GetInt64());

        var academy = await JsonAsync(await _f.GetAsync("/api/v1/analytics/kpis", "p2_academy_manager"));
        Assert.True(academy.GetProperty("totalRevenueTomans").GetInt64() >= 2_400_000);
    }

    [Fact]
    public async Task BranchDashboard_RealScopedNumbers()
    {
        var a1 = await JsonAsync(await _f.GetAsync("/api/v1/admin/operations/dashboard-summary", "p2_bm_a1"));
        Assert.Equal(1, a1.GetProperty("overdueInvoicesCount").GetInt32());   // A only (Multi excluded, C not due)
        Assert.Equal(1, a1.GetProperty("todayAbsencesCount").GetInt32());     // C absent in session A
        var a2 = await JsonAsync(await _f.GetAsync("/api/v1/admin/operations/dashboard-summary", "p2_bm_a2"));
        Assert.Equal(1, a2.GetProperty("overdueInvoicesCount").GetInt32());   // B only
        Assert.Equal(0, a2.GetProperty("todayAbsencesCount").GetInt32());
    }

    [Fact]
    public async Task BranchReports_RoomsTeachersAndAcademyOnlyEndpoints()
    {
        var rooms = Ids(await JsonAsync(await _f.GetAsync("/api/v1/analytics/room-utilization", "p2_bm_a1")), "roomId");
        Assert.Contains(_f.RoomA1, rooms);
        Assert.DoesNotContain(_f.RoomA2, rooms);

        var teachers = Ids(await JsonAsync(await _f.GetAsync("/api/v1/analytics/teacher-performance", "p2_bm_a1")), "teacherPersonId");
        Assert.Contains(_f.TeacherA, teachers);
        Assert.DoesNotContain(_f.TeacherB, teachers);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/analytics/teacher-performance/{_f.TeacherB}", "p2_bm_a1")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/analytics/teacher-performance?branchId={_f.BranchA2}", "p2_bm_a1")).StatusCode);

        // Academy-wide-only aggregates stay closed to branch scope; teachers get no aggregates.
        Assert.Equal(HttpStatusCode.Forbidden, (await _f.GetAsync($"/api/v1/analytics/advanced/churn-risk/{_f.StudentA}", "p2_bm_a1")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await _f.GetAsync("/api/v1/admin/operations/dashboard-summary", "p2_teacher_a")).StatusCode);
    }

    // ── P3 Unassigned students (§16, §17) ─────────────────────────────────────────────────────────

    [Fact]
    public async Task Unassigned_NotVisibleThroughBranchLists_OnlyThroughIntakeQueue()
    {
        var list = Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p2_bm_a1")), "personId");
        Assert.Contains(_f.StudentA, list);
        Assert.Contains(_f.StudentHomeA1, list);
        Assert.DoesNotContain(_f.StudentUnassigned, list);
        Assert.DoesNotContain(_f.StudentHomeA1, Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p2_bm_a2")), "personId"));

        var queue = await JsonAsync(await _f.GetAsync("/api/v1/people/students/unassigned", "p2_bm_a1"));
        var queued = Ids(queue, "personId");
        Assert.Contains(_f.StudentUnassigned, queued);
        Assert.DoesNotContain(_f.StudentA, queued);
        Assert.False(queue[0].TryGetProperty("nationalCode", out _)); // minimal fields only

        foreach (var family in new[] { "p2_student_a", "p2_guardian_a", "p2_teacher_a" })
            Assert.Equal(HttpStatusCode.Forbidden, (await _f.GetAsync("/api/v1/people/students/unassigned", family)).StatusCode);
    }

    [Fact]
    public async Task Unassigned_AssignBranch_AuthorizedAndAudited()
    {
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/people/students/{_f.StudentUnassigned2}/assign-branch", "p2_bm_a1", new { branchId = _f.BranchA2 })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/people/students/{_f.StudentUnassigned2}/assign-branch", "p2_bm_a1", new { branchId = _f.BranchA1 })).StatusCode);

        Assert.Contains(_f.StudentUnassigned2, Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p2_bm_a1")), "personId"));
        // Branch A2 cannot take it over.
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/people/students/{_f.StudentUnassigned2}/assign-branch", "p2_bm_a2", new { branchId = _f.BranchA2 })).StatusCode);

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var profileId = (await db.StudentProfiles.SingleAsync(s => s.PersonId == _f.StudentUnassigned2)).Id.ToString();
        Assert.True(await db.AuditLogs.AnyAsync(a => a.EntityName == nameof(StudentProfile) && a.EntityId == profileId));
    }

    [Fact]
    public async Task NewStudent_BySingleBranchStaff_IsAttributedToThatBranch()
    {
        var res = await _f.SendAsync(HttpMethod.Post, "/api/v1/people/students", "p2_bm_a1", new
        {
            firstName = "تازه", lastName = "واردA1", mobile = "0913" + Random.Shared.Next(1000000, 9999999), nationalCode = (string?)null
        });
        var created = await JsonAsync(res);
        var id = created.TryGetProperty("personId", out var pid) ? pid.GetGuid() : created.GetProperty("id").GetGuid();
        Assert.Contains(id, Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p2_bm_a1")), "personId"));
        Assert.DoesNotContain(id, Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students", "p2_bm_a2")), "personId"));
    }

    // ── P4 Placement (§18) ────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Placement_ScopedPerRole()
    {
        Assert.Equal(new[] { _f.PlacementA }, Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/placements", "p2_student_a")), "id"));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/academic/placements/{_f.PlacementB}", "p2_student_a")).StatusCode);

        var guardian = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/placements", "p2_guardian_a")), "id");
        Assert.Contains(_f.PlacementA, guardian);
        Assert.Contains(_f.PlacementB, guardian);

        Assert.Equal(new[] { _f.PlacementA }, Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/placements", "p2_teacher_a")), "id"));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/academic/placements/{_f.PlacementB}", "p2_teacher_a")).StatusCode);

        var bm = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/placements", "p2_bm_a1")), "id");
        Assert.Contains(_f.PlacementA, bm);
        Assert.DoesNotContain(_f.PlacementB, bm);

        var complete = new { recommendedLevelId = Guid.NewGuid(), score = 80m, notes = "ok" };
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/placements/{_f.PlacementA}/complete", "p2_teacher_b", complete)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/placements/{_f.PlacementA}/complete", "p2_bm_a2", complete)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/placements/{_f.PlacementA}/complete", "p2_teacher_a", complete)).StatusCode);
    }

    // ── P5 Renewal (§19) ──────────────────────────────────────────────────────────────────────────

    [Fact]
    public async Task Renewal_ListsAndOffersScoped()
    {
        var upcoming = Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/renewals/upcoming", "p2_bm_a1")), "studentPersonId");
        Assert.Contains(_f.StudentA, upcoming);
        Assert.DoesNotContain(_f.StudentB, upcoming);

        Assert.Equal(new[] { _f.OfferA }, Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/renewals/offers", "p2_bm_a1")), "id"));
        Assert.Equal(new[] { _f.OfferA }, Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/renewals/offers", "p2_student_a")), "id"));
        Assert.Empty(Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/renewals/offers", "p2_grandparent")), "id")); // no financial access

        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/renewals/offers/{_f.OfferB}/accept", "p2_student_a")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/academic/renewals/offers/{_f.OfferA}/accept", "p2_student_a")).StatusCode);
    }

    // ── P6 Export / report scope ──────────────────────────────────────────────────────────────────

    [Fact]
    public void EveryExportReportOrDownloadRoute_DeclaresADataScope()
    {
        var pattern = new Regex(@"(export|report|download|receipt|csv|xlsx|pdf)", RegexOptions.IgnoreCase);
        var endpoints = _f.Factory.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>();
        var undeclared = endpoints
            .Where(e => e.RoutePattern.RawText is { } raw && pattern.IsMatch(raw) && raw.StartsWith("/api/"))
            .Where(e => e.Metadata.GetMetadata<Microsoft.AspNetCore.Authorization.IAllowAnonymous>() == null)
            .Where(e => e.Metadata.GetMetadata<ScopeEndpointFilters.DataScopeMetadata>() == null)
            .Select(e => $"{string.Join(",", e.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? Array.Empty<string>())} {e.RoutePattern.RawText}")
            .ToList();
        Assert.True(undeclared.Count == 0, "Export/report/download routes without a declared data scope:\n" + string.Join("\n", undeclared));
    }

    // ── Tenant isolation across the new areas ─────────────────────────────────────────────────────

    [Fact]
    public async Task OtherTenant_CannotReachPhase2Objects()
    {
        Assert.Equal(HttpStatusCode.NotFound, (await _f.GetAsync($"/api/v1/academic/placements/{_f.PlacementA}", "p2_owner_b")).StatusCode);
        Assert.DoesNotContain(_f.OfferA, Ids(await JsonAsync(await _f.GetAsync("/api/v1/academic/renewals/offers", "p2_owner_b")), "id"));
        Assert.DoesNotContain(_f.StudentUnassigned, Ids(await JsonAsync(await _f.GetAsync("/api/v1/people/students/unassigned", "p2_owner_b")), "personId"));
        Assert.Equal(HttpStatusCode.NotFound, (await _f.SendAsync(HttpMethod.Post, $"/api/v1/people/students/{_f.StudentUnassigned}/assign-branch", "p2_owner_b", new { branchId = _f.BranchA1 })).StatusCode);
    }
}
