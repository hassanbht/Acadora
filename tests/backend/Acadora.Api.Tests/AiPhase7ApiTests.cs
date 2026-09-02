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

public class AiPhase7ApiTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public AiPhase7ApiTests(AcadoraApiTestFactory factory)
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

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token) => new(method, url)
    {
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task RenewalRecommendations_ReturnsRankedCandidatesFromRealCatalogData()
    {
        var token = await GetAdminTokenAsync();
        Guid enrollmentId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست تمدید", "BR-RNW", "آدرس", "02100000040").Value;
            db.Branches.Add(branch);

            var teacher = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌تمدید", PersonType.Teacher,
                PhoneNumber.Create("09121230200").Value).Value;
            db.Persons.Add(teacher);

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست تمدید", "cat-rnw-test").Value;
            db.CourseCategories.Add(category);

            var courseA = Course.Create(DbSeeder.DemoTenantId, "دوره پایه تست تمدید", "CRS-RNW-A", category.Id,
                difficultyLevel: DifficultyLevel.Beginner).Value;
            var courseB = Course.Create(DbSeeder.DemoTenantId, "دوره سطح بعدی تست تمدید", "CRS-RNW-B", category.Id,
                difficultyLevel: DifficultyLevel.Intermediate).Value;
            var courseC = Course.Create(DbSeeder.DemoTenantId, "دوره بی‌ربط تست تمدید", "CRS-RNW-C").Value;
            db.Courses.AddRange(courseA, courseB, courseC);

            var levelA = CourseLevel.Create(DbSeeder.DemoTenantId, courseA.Id, "سطح الف", "LVL-RNW-A", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(levelA);
            await db.SaveChangesAsync();

            var offeringA1 = CourseOffering.Create(DbSeeder.DemoTenantId, courseA.Id, branch.Id).Value; // current
            var offeringA2 = CourseOffering.Create(DbSeeder.DemoTenantId, courseA.Id, branch.Id).Value; // same-class continuation
            var offeringB = CourseOffering.Create(DbSeeder.DemoTenantId, courseB.Id, branch.Id).Value;  // next level
            var offeringC = CourseOffering.Create(DbSeeder.DemoTenantId, courseC.Id, branch.Id).Value;  // same teacher
            db.CourseOfferings.AddRange(offeringA1, offeringA2, offeringB, offeringC);
            await db.SaveChangesAsync();

            var classGroup1 = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, levelA.Id, teacher.Id,
                "کلاس فعلی تست تمدید", "CLS-RNW-1", 4, 15, DateTime.UtcNow.AddDays(-60),
                courseOfferingId: offeringA1.Id).Value;
            var classGroup3 = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, levelA.Id, teacher.Id,
                "کلاس دیگر همان استاد", "CLS-RNW-3", 4, 15, DateTime.UtcNow,
                courseOfferingId: offeringC.Id).Value;
            classGroup3.TransitionStatus(ClassGroupStatus.Enrolling);
            db.ClassGroups.AddRange(classGroup1, classGroup3);
            await db.SaveChangesAsync();

            var enrollment = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup1.Id,
                EnrollmentType.FullCourse, Money.FromTomans(3_000_000), 10).Value;
            enrollment.Confirm();
            enrollmentId = enrollment.Id;
            db.Enrollments.Add(enrollment);

            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get,
            $"/api/v1/academic/renewals/recommendations/{enrollmentId}", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var recommendations = json.GetProperty("recommendations").EnumerateArray().ToList();
        Assert.True(recommendations.Count >= 3, $"expected at least 3 recommendations, got {recommendations.Count}: {body}");

        var reasons = recommendations.Select(r => r.GetProperty("reason").GetString()).ToList();
        Assert.Contains("SameClassContinuation", reasons);
        Assert.Contains("NextLevel", reasons);
        Assert.Contains("SameTeacher", reasons);

        // بالاترین امتیاز باید مربوط به ادامه همان دوره باشد
        Assert.Equal("SameClassContinuation", recommendations[0].GetProperty("reason").GetString());
    }

    [Fact]
    public async Task RenewalsDueForOutreach_FlagsEnrollmentEndingSoonWithCorrectBucket()
    {
        var token = await GetAdminTokenAsync();
        Guid enrollmentId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var branch = Branch.Create(DbSeeder.DemoTenantId, "شعبه تست پیگیری تمدید", "BR-OUT", "آدرس", "02100000041").Value;
            db.Branches.Add(branch);

            var teacher = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌پیگیری", PersonType.Teacher,
                PhoneNumber.Create("09121230201").Value).Value;
            db.Persons.Add(teacher);

            var category = CourseCategory.Create(DbSeeder.DemoTenantId, "دسته تست پیگیری", "cat-out-test").Value;
            db.CourseCategories.Add(category);
            var course = Course.Create(DbSeeder.DemoTenantId, "دوره تست پیگیری", "CRS-OUT", category.Id).Value;
            db.Courses.Add(course);
            var level = CourseLevel.Create(DbSeeder.DemoTenantId, course.Id, "سطح تست پیگیری", "LVL-OUT", 1, 10, Money.FromTomans(1_000_000)).Value;
            db.CourseLevels.Add(level);
            await db.SaveChangesAsync();

            var classGroup = ClassGroup.Create(DbSeeder.DemoTenantId, branch.Id, level.Id, teacher.Id,
                "کلاس تست پیگیری", "CLS-OUT", 4, 15, DateTime.UtcNow, totalPlannedSessions: 1).Value;

            // یک الگوی هفتگی برای فردا تعریف و یک جلسه تولید می‌کنیم (قبل از اولین ذخیره) تا EndDateUtc
            // در آینده نزدیک (کمتر از ۷ روز) قرار گیرد
            var tomorrow = DateTime.UtcNow.AddDays(1);
            classGroup.AddSchedulePattern(tomorrow.DayOfWeek, tomorrow.TimeOfDay, tomorrow.TimeOfDay.Add(TimeSpan.FromHours(1)));
            classGroup.GenerateSessions(DateTime.UtcNow, 1);

            db.ClassGroups.Add(classGroup);
            await db.SaveChangesAsync();

            var enrollment = Enrollment.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), classGroup.Id,
                EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 1).Value;
            enrollment.Confirm();
            enrollmentId = enrollment.Id;
            db.Enrollments.Add(enrollment);

            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get,
            "/api/v1/academic/renewals/due-for-outreach?withinDays=30", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var entry = json.EnumerateArray().FirstOrDefault(e => e.GetProperty("enrollmentId").GetGuid() == enrollmentId);
        Assert.True(entry.ValueKind != JsonValueKind.Undefined, $"seeded due enrollment not found in response: {body}");
        Assert.Equal("7-day", entry.GetProperty("outreachBucket").GetString());
    }

    [Fact]
    public async Task SuggestScheduleSlots_ReturnsOnlyConflictFreeSlots()
    {
        var token = await GetAdminTokenAsync();
        Guid teacherId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var teacher = Person.Create(DbSeeder.DemoTenantId, "استاد", "تست‌برنامه‌ریزی", PersonType.Teacher,
                PhoneNumber.Create("09121230202").Value).Value;
            db.Persons.Add(teacher);
            teacherId = teacher.Id;
            await db.SaveChangesAsync();
        }

        var request = Authorized(HttpMethod.Post, "/api/v1/academic/scheduling/suggest-slots", token);
        request.Content = JsonContent.Create(new
        {
            teacherPersonId = teacherId,
            roomId = (Guid?)null,
            branchId = Guid.NewGuid(),
            desiredDurationMinutes = 90,
            maxResults = 5
        });

        var res = await _client.SendAsync(request);
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var slots = json.GetProperty("suggestedSlots").EnumerateArray().ToList();
        Assert.NotEmpty(slots);
        Assert.All(slots, s => Assert.True(s.GetProperty("conflictFree").GetBoolean()));
    }

    [Fact]
    public async Task LeadScore_ReflectsRealActivityAndInterestData()
    {
        var token = await GetAdminTokenAsync();
        Guid leadId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var lead = Lead.Create(DbSeeder.DemoTenantId, "سرنخ تست امتیازدهی", PhoneNumber.Create("09121230203").Value,
                LeadSource.Referral, interestedCourseId: Guid.NewGuid()).Value;
            lead.AddActivity(LeadActivityType.PhoneCall, "تماس اولیه", Guid.NewGuid());
            lead.AddActivity(LeadActivityType.InPersonMeeting, "جلسه حضوری", Guid.NewGuid());
            db.Leads.Add(lead);
            leadId = lead.Id;
            await db.SaveChangesAsync();
        }

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, $"/api/v1/crm/leads/{leadId}/score", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Equal(leadId, json.GetProperty("leadId").GetGuid());
        Assert.True(json.GetProperty("score").GetInt32() >= 70, $"expected hot lead score, got: {body}");
        Assert.Equal("Hot", json.GetProperty("tier").GetString());
    }

    [Fact]
    public async Task ManagerDigest_ComposesPersianSummaryFromRealAggregatedData()
    {
        var token = await GetAdminTokenAsync();

        var res = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/analytics/manager-digest", token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var summaryText = json.GetProperty("summaryText").GetString();
        Assert.False(string.IsNullOrWhiteSpace(summaryText));
        Assert.Contains("تومان", summaryText);
        Assert.True(json.GetProperty("metrics").GetProperty("revenueTomans").GetInt64() >= 0);
    }

    [Fact]
    public async Task AiFaq_ReturnsRelevantAnswerForKnownOperationalQuestion()
    {
        var token = await GetAdminTokenAsync();

        var res = await _client.SendAsync(Authorized(HttpMethod.Get,
            "/api/v1/ai/faq?query=" + Uri.EscapeDataString("چطور دانش‌آموز جدید ثبت کنم"), token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        var results = json.GetProperty("results").EnumerateArray().ToList();
        Assert.NotEmpty(results);
    }

    [Fact]
    public async Task AiFaq_ReturnsEmptyForUnrelatedQuestion()
    {
        var token = await GetAdminTokenAsync();

        var res = await _client.SendAsync(Authorized(HttpMethod.Get,
            "/api/v1/ai/faq?query=" + Uri.EscapeDataString("رنگ آسمان در شب چیست"), token));
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadAsStringAsync();
        var json = JsonSerializer.Deserialize<JsonElement>(body);

        Assert.Empty(json.GetProperty("results").EnumerateArray());
    }
}
