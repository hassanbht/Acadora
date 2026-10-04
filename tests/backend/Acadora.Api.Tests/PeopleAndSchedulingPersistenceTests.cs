using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class PeopleAndSchedulingPersistenceTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public PeopleAndSchedulingPersistenceTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token, object? body = null) => new(method, url)
    {
        Content = body == null ? null : JsonContent.Create(body),
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task CreateGuardian_ThenCreateTeacher_ActuallyPersistToDatabase()
    {
        var token = await GetAdminTokenAsync();

        var guardianRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/people/guardians", token, new
        {
            firstName = "زهرا",
            lastName = "تست‌ولی",
            mobile = "09121110001"
        }));
        Assert.Equal(HttpStatusCode.Created, guardianRes.StatusCode);
        var guardianId = (await guardianRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("guardianPersonId").GetGuid();

        var teacherRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/people/teachers", token, new
        {
            firstName = "رضا",
            lastName = "تست‌استاد",
            mobile = "09121110002",
            paymentModel = (int)TeacherPaymentModel.PerSession,
            perSessionRateRials = 5_000_000L,
            skills = new[] { "نقاشی آبرنگ", "طراحی" }
        }));
        Assert.Equal(HttpStatusCode.Created, teacherRes.StatusCode);
        var teacherProfileId = (await teacherRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("teacherProfileId").GetGuid();

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var guardianPerson = await db.Persons.FirstOrDefaultAsync(p => p.Id == guardianId);
        Assert.NotNull(guardianPerson);
        Assert.Equal("زهرا", guardianPerson!.FirstName);

        var teacherProfile = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == teacherProfileId);
        Assert.NotNull(teacherProfile);

        // اصلاح بحرانی: skills قبلاً map نشده بود و بعد از reload از DB همیشه خالی برمی‌گشت
        Assert.Contains("نقاشی آبرنگ", teacherProfile!.Skills);
    }

    [Fact]
    public async Task CreateStaff_ActuallyPersistsToDatabase_WithAssignedBranches()
    {
        var token = await GetAdminTokenAsync();
        Guid branchId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست پرسنل", "BR-STAFF", "آدرس", "02100000006").Value;
            db.Branches.Add(branch);
            await db.SaveChangesAsync();
            branchId = branch.Id;
        }

        var staffRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/people/staff", token, new
        {
            firstName = "مریم",
            lastName = "تست‌پرسنل",
            mobile = "09121110003",
            roleType = (int)StaffRoleType.Receptionist,
            jobTitle = "مسئول پذیرش",
            assignedBranchIds = new[] { branchId }
        }));
        Assert.Equal(HttpStatusCode.Created, staffRes.StatusCode);
        var staffProfileId = (await staffRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("staffProfileId").GetGuid();

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var staffProfile = await readDb.StaffProfiles.FirstOrDefaultAsync(s => s.Id == staffProfileId);
        Assert.NotNull(staffProfile);
        Assert.Contains(branchId, staffProfile!.AssignedBranchIds);

        var listRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/people/staff", token));
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        Assert.Contains("مریم", await listRes.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task CreateRoom_ActuallyPersists_AndListReflectsRealRooms()
    {
        var token = await GetAdminTokenAsync();
        Guid branchId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست اتاق واقعی", "BR-REALROOM", "آدرس", "02100000003").Value;
            db.Branches.Add(branch);
            await db.SaveChangesAsync();
            branchId = branch.Id;
        }

        var roomName = "اتاق واقعی " + Guid.NewGuid().ToString("N")[..6];
        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/admin/branches/{branchId}/rooms", token, new
        {
            name = roomName,
            code = "RM-" + Guid.NewGuid().ToString("N")[..6].ToUpper(),
            capacity = 10,
            type = (int)RoomType.Standard
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var listRes = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/admin/branches/{branchId}/rooms", token));
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        var listBody = await listRes.Content.ReadAsStringAsync();
        Assert.Contains(roomName, listBody);
    }

    [Fact]
    public async Task CreateTerm_ActuallyPersists_AndListReflectsRealTerms()
    {
        var token = await GetAdminTokenAsync();
        var termName = "ترم تست " + Guid.NewGuid().ToString("N")[..6];

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/academic/terms", token, new
        {
            name = termName,
            startsOn = "2026-09-23",
            endsOn = "2026-12-20"
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var listRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/academic/terms", token));
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        Assert.Contains(termName, await listRes.Content.ReadAsStringAsync());

        var invalidRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/academic/terms", token, new
        {
            name = "ترم نامعتبر",
            startsOn = "2026-12-20",
            endsOn = "2026-09-23"
        }));
        Assert.Equal(HttpStatusCode.BadRequest, invalidRes.StatusCode);
    }

    [Fact]
    public async Task AddSchedulePattern_ActuallyPersists_AcrossFreshDbContextScope()
    {
        var token = await GetAdminTokenAsync();
        Guid classGroupId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست الگو", "BR-PATTERN", "آدرس", "02100000004").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌الگو", PersonType.Teacher,
                PhoneNumber.Create("09121230077").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست الگو", "cat-pattern-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست الگو", "CRS-PATTERN", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست الگو", "LVL-PATTERN", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست الگو", "CLS-PATTERN", 5, 15, DateTime.UtcNow.AddDays(7)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();
            classGroupId = classGroup.Id;
        }

        var patternRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupId}/patterns", token, new
        {
            dayOfWeek = (int)DayOfWeek.Saturday,
            startTime = "16:00:00",
            endTime = "17:30:00"
        }));
        Assert.Equal(HttpStatusCode.OK, patternRes.StatusCode);

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var patterns = await readDb.ClassSchedulePatterns.Where(p => p.ClassGroupId == classGroupId).ToListAsync();
        Assert.Single(patterns);
    }

    [Fact]
    public async Task GenerateSessions_SkipsHolidaysStoredInDatabase()
    {
        var token = await GetAdminTokenAsync();
        var startDate = DateTime.UtcNow.Date.AddDays(30);
        while (startDate.DayOfWeek != DayOfWeek.Saturday) startDate = startDate.AddDays(1);
        var holidayDate = startDate; // اولین شنبه را تعطیل رسمی اعلام می‌کنیم
        Guid classGroupId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست تعطیلی", "BR-HOL", "آدرس", "02100000007").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌تعطیلی", PersonType.Teacher,
                PhoneNumber.Create("09121230055").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست تعطیلی", "cat-hol-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست تعطیلی", "CRS-HOL", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست تعطیلی", "LVL-HOL", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست تعطیلی", "CLS-HOL", 5, 15, startDate).Value;
            db.ClassGroups.Add(classGroup);
            var holiday = Holiday.Create(DbSeeder.DemoTenantId, DateOnly.FromDateTime(holidayDate), "تعطیل تست").Value;
            db.Holidays.Add(holiday);
            await db.SaveChangesAsync();
            classGroupId = classGroup.Id;
        }

        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupId}/patterns", token, new
        {
            dayOfWeek = (int)DayOfWeek.Saturday,
            startTime = "16:00:00",
            endTime = "17:30:00"
        }));

        var genRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupId}/generate-sessions", token,
            new { startDateUtc = startDate, totalSessions = 2 }));
        Assert.Equal(HttpStatusCode.OK, genRes.StatusCode);

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var sessions = await readDb.ClassSessions.Where(s => s.ClassGroupId == classGroupId).ToListAsync();
        Assert.Equal(2, sessions.Count);
        Assert.DoesNotContain(sessions, s => s.ScheduledStartUtc.Date == holidayDate.Date);
    }

    [Fact]
    public async Task CancelSession_ThenRescheduleAnother_ActuallyPersistNewState()
    {
        var token = await GetAdminTokenAsync();
        var startDate = DateTime.UtcNow.Date.AddDays(45);
        while (startDate.DayOfWeek != DayOfWeek.Saturday) startDate = startDate.AddDays(1);
        Guid classGroupId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست لغو", "BR-CANCEL", "آدرس", "02100000008").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌لغو", PersonType.Teacher,
                PhoneNumber.Create("09121230044").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست لغو", "cat-cancel-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست لغو", "CRS-CANCEL", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست لغو", "LVL-CANCEL", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست لغو", "CLS-CANCEL", 5, 15, startDate).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();
            classGroupId = classGroup.Id;
        }

        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupId}/patterns", token, new
        {
            dayOfWeek = (int)DayOfWeek.Saturday,
            startTime = "16:00:00",
            endTime = "17:30:00"
        }));
        var genRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupId}/generate-sessions", token,
            new { startDateUtc = startDate, totalSessions = 2 }));
        var genJson = await genRes.Content.ReadFromJsonAsync<JsonElement>();
        var sessionIds = genJson.GetProperty("sessions").EnumerateArray().Select(s => s.GetProperty("id").GetGuid()).ToList();

        var cancelRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/sessions/{sessionIds[0]}/cancel", token,
            new { reason = "بیماری استاد" }));
        Assert.Equal(HttpStatusCode.OK, cancelRes.StatusCode);

        var newStart = startDate.AddDays(1).AddHours(16);
        var rescheduleRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/sessions/{sessionIds[1]}/reschedule", token,
            new { newStartUtc = newStart, newEndUtc = newStart.AddHours(1.5), reason = "تعطیلی غیرمنتظره" }));
        Assert.Equal(HttpStatusCode.OK, rescheduleRes.StatusCode);
        var rescheduleJson = await rescheduleRes.Content.ReadFromJsonAsync<JsonElement>();
        var newSessionId = rescheduleJson.GetProperty("newSessionId").GetGuid();

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var cancelledSession = await readDb.ClassSessions.FirstAsync(s => s.Id == sessionIds[0]);
        Assert.Equal(SessionStatus.Cancelled, cancelledSession.Status);

        var oldRescheduledSession = await readDb.ClassSessions.FirstAsync(s => s.Id == sessionIds[1]);
        Assert.Equal(SessionStatus.Rescheduled, oldRescheduledSession.Status);
        Assert.Equal(newSessionId, oldRescheduledSession.RescheduledToSessionId);

        var newSession = await readDb.ClassSessions.FirstAsync(s => s.Id == newSessionId);
        Assert.Equal(newStart, newSession.ScheduledStartUtc);
    }

    [Fact]
    public async Task GenerateSessions_CreatesRealPersistedSessions_AndRejectsTeacherDoubleBooking()
    {
        var token = await GetAdminTokenAsync();
        Guid classGroupAId, classGroupBId, teacherPersonId;
        var startDate = DateTime.UtcNow.Date.AddDays(7);
        while (startDate.DayOfWeek != DayOfWeek.Saturday) startDate = startDate.AddDays(1);

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست تولید جلسه", "BR-GEN", "آدرس", "02100000005").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌تولید", PersonType.Teacher,
                PhoneNumber.Create("09121230066").Value).Value;
            db.Persons.Add(teacherPerson);
            teacherPersonId = teacherPerson.Id;
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست تولید", "cat-gen-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست تولید", "CRS-GEN", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست تولید", "LVL-GEN", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);

            var classGroupA = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPersonId,
                "کلاس تولید A", "CLS-GEN-A", 5, 15, startDate).Value;
            db.ClassGroups.Add(classGroupA);
            var classGroupB = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPersonId,
                "کلاس تولید B", "CLS-GEN-B", 5, 15, startDate).Value;
            db.ClassGroups.Add(classGroupB);
            await db.SaveChangesAsync();
            classGroupAId = classGroupA.Id;
            classGroupBId = classGroupB.Id;
        }

        // الگوی هفتگی هر دو کلاس: شنبه‌ها ۱۶ تا ۱۷:۳۰ — عمداً یکسان تا تداخل استاد رخ دهد
        var patternPayload = new { dayOfWeek = (int)DayOfWeek.Saturday, startTime = "16:00:00", endTime = "17:30:00" };
        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupAId}/patterns", token, patternPayload));
        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupBId}/patterns", token, patternPayload));

        var genARes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupAId}/generate-sessions", token,
            new { startDateUtc = startDate, totalSessions = 3 }));
        Assert.Equal(HttpStatusCode.OK, genARes.StatusCode);
        var genAJson = await genARes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(3, genAJson.GetProperty("generatedCount").GetInt32());

        // همان استاد، همان روز/ساعت، کلاس دیگر → باید رد شود
        var genBRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/academic/classes/{classGroupBId}/generate-sessions", token,
            new { startDateUtc = startDate, totalSessions = 3 }));
        Assert.Equal(HttpStatusCode.Conflict, genBRes.StatusCode);

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var persistedSessions = await readDb.ClassSessions.Where(s => s.ClassGroupId == classGroupAId).ToListAsync();
        Assert.Equal(3, persistedSessions.Count);
    }

    // ===========================================================================
    // Rule 4 (Phase 3): حذف نرم — ردیف‌ها باید فیزیکی باقی بمانند و DeletedAtUtc پر شود
    // ===========================================================================

    [Fact]
    public async Task DeleteGuardianLink_SoftDeletes_RowSurvivesWithDeletedAtUtc()
    {
        var token = await GetAdminTokenAsync();

        var studentRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/people/students", token, new
        {
            firstName = "حسین",
            lastName = "تست‌حذف‌نرم",
            mobile = "09121150001"
        }));
        Assert.Equal(HttpStatusCode.Created, studentRes.StatusCode);
        var studentId = (await studentRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("personId").GetGuid();

        var guardianRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/people/guardians", token, new
        {
            firstName = "فاطمه",
            lastName = "تست‌حذف‌نرم",
            mobile = "09121150002"
        }));
        Assert.Equal(HttpStatusCode.Created, guardianRes.StatusCode);
        var guardianId = (await guardianRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("guardianPersonId").GetGuid();

        var linkRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/people/students/{studentId}/guardians", token, new
        {
            guardianPersonId = guardianId,
            studentPersonId = studentId,
            relationship = "مادر",
            isPrimaryContact = true,
            canPickup = true,
            hasFinancialAccess = true,
            hasEducationalAccess = true,
            isEmergencyContact = true,
            canConsentMedia = false,
            priorityOrder = 1,
            notes = "برای آزمون حذف نرم"
        }));
        Assert.Equal(HttpStatusCode.Created, linkRes.StatusCode);

        var deleteRes = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/people/students/{studentId}/guardians/{guardianId}", token));
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);

        // Rule 4: ردیف باید فیزیکی باقی بماند
        using (var readScope = _factory.Services.CreateScope())
        {
            var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var row = await readDb.GuardianStudentLinks.IgnoreQueryFilters().SingleOrDefaultAsync(l => l.StudentPersonId == studentId && l.GuardianPersonId == guardianId);
            Assert.NotNull(row);
            Assert.NotNull(row!.DeletedAtUtc);
        }

        // بعد از حذف نرم، لینک دیگر در لیست دیده نمی‌شود (fail-closed query filter)
        var listAfter = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/people/students/{studentId}/guardians", token));
        Assert.Equal(HttpStatusCode.OK, listAfter.StatusCode);
        var listAfterJson = await listAfter.Content.ReadFromJsonAsync<JsonElement>();
        var remaining = listAfterJson.EnumerateArray().Where(l => l.GetProperty("guardianPersonId").GetGuid() == guardianId).ToList();
        Assert.Empty(remaining);

        // دوباره DELETE → یافت نشد (فیلتر fail-closed)
        var deleteAgain = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/people/students/{studentId}/guardians/{guardianId}", token));
        Assert.Equal(HttpStatusCode.NotFound, deleteAgain.StatusCode);

        // وصل مجدد همان ولی → باید 201 دهد نه 409 (دومبار با حذف نرم رفع شد)
        var relinkRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/people/students/{studentId}/guardians", token, new
        {
            guardianPersonId = guardianId,
            studentPersonId = studentId,
            relationship = "مادر",
            isPrimaryContact = true,
            canPickup = true,
            hasFinancialAccess = true,
            hasEducationalAccess = true,
            isEmergencyContact = true,
            canConsentMedia = false,
            priorityOrder = 1
        }));
        Assert.Equal(HttpStatusCode.Created, relinkRes.StatusCode);
    }

    [Fact]
    public async Task DeleteAssignment_SoftDeletes_RowSurvivesWithDeletedAtUtc_And404OnMissingRow()
    {
        var token = await GetAdminTokenAsync();

        Guid classGroupId, courseId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست تکلیف", "BR-HW4", "آدرس", "02100000071").Value;
            db.Branches.Add(branch);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌تکلیف", PersonType.Teacher,
                PhoneNumber.Create("09121230071").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست تکلیف", "cat-hw4-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست تکلیف", "CRS-HW4", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست تکلیف", "LVL-HW4", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست تکلیف", "CLS-HW4", 5, 15, DateTime.UtcNow.Date.AddDays(7)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();
            classGroupId = classGroup.Id;
            courseId = course.Id;
        }

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/academic/assignments", token, new
        {
            classGroupId,
            courseId,
            title = "تکلیف آزمون حذف نرم",
            description = "برای آزمون قانون ۴",
            dueDateUtc = DateTime.UtcNow.AddDays(7)
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var assignmentId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var deleteRes = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/academic/assignments/{assignmentId}", token));
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);

        // Rule 4: ردیف باید فیزیکی باقی بماند
        using (var readScope = _factory.Services.CreateScope())
        {
            var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var row = await readDb.HomeworkAssignments.IgnoreQueryFilters().SingleOrDefaultAsync(x => x.Id == assignmentId);
            Assert.NotNull(row);
            Assert.NotNull(row!.DeletedAtUtc);
        }

        // GET پس از حذف نرم → 404 (fail-closed)
        var getAfter = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/academic/assignments/{assignmentId}", token));
        Assert.Equal(HttpStatusCode.NotFound, getAfter.StatusCode);

        // حذف ردیف ناموجود → 404 واقعی (قبلاً 200 جعلی بود)
        var missingId = Guid.NewGuid();
        var missingRes = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/academic/assignments/{missingId}", token));
        Assert.Equal(HttpStatusCode.NotFound, missingRes.StatusCode);
    }

    [Fact]
    public async Task DeleteEvaluation_SoftDeletes_RowSurvivesWithDeletedAtUtc_And404OnMissingRow_And400OnBadId()
    {
        var token = await GetAdminTokenAsync();

        Guid studentId, classGroupId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست کارنامه", "BR-EV4", "آدرس", "02100000072").Value;
            db.Branches.Add(branch);
            var studentPerson = Person.Create(DbSeeder.DemoTenantId, "هنرجو", "تست‌کارنامه", PersonType.Student,
                PhoneNumber.Create("09121230072").Value).Value;
            db.Persons.Add(studentPerson);
            var teacherPerson = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌کارنامه", PersonType.Teacher,
                PhoneNumber.Create("09121230073").Value).Value;
            db.Persons.Add(teacherPerson);
            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست کارنامه", "cat-ev4-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست کارنامه", "CRS-EV4", category.Id, "توضیح").Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست کارنامه", "LVL-EV4", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacherPerson.Id,
                "کلاس تست کارنامه", "CLS-EV4", 5, 15, DateTime.UtcNow.Date.AddDays(7)).Value;
            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();
            studentId = studentPerson.Id;
            classGroupId = classGroup.Id;
        }

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/academic/evaluations", token, new
        {
            studentId = studentId.ToString(),
            classId = classGroupId.ToString(),
            termJalali = "ترم آزمون حذف نرم",
            gpaOutOf100 = 92.5
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var reportCardId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("reportCardId").GetGuid();

        var deleteRes = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/academic/evaluations/{reportCardId}", token));
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);

        // Rule 4: ردیف باید فیزیکی باقی بماند
        using (var readScope = _factory.Services.CreateScope())
        {
            var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var row = await readDb.ProgressReportCards.IgnoreQueryFilters().SingleOrDefaultAsync(r => r.Id == reportCardId);
            Assert.NotNull(row);
            Assert.NotNull(row!.DeletedAtUtc);
        }

        // حذف ردیف ناموجود → 404 واقعی (قبلاً 200 جعلی بود)
        var missingId = Guid.NewGuid();
        var missingRes = await _client.SendAsync(Authorized(HttpMethod.Delete, $"/api/v1/academic/evaluations/{missingId}", token));
        Assert.Equal(HttpStatusCode.NotFound, missingRes.StatusCode);

        // شناسه غیر GUID → 400 (قبلاً 200 جعلی بود)
        var badRes = await _client.SendAsync(Authorized(HttpMethod.Delete, "/api/v1/academic/evaluations/not-a-guid", token));
        Assert.Equal(HttpStatusCode.BadRequest, badRes.StatusCode);
    }
}
