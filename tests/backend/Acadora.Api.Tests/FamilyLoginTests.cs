using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Modules.Core.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Family login: a student and guardian entered by reception in the registration wizard can sign in to the academy app
/// (username = own mobile, else national code; password = the academy's initial password 123456, flagged
/// mustChangePassword) and see only their own data (student: self; guardian: linked children).
/// </summary>
public class FamilyLoginTests : IClassFixture<Phase3RegistrationFixture>
{
    private const string InitialPassword = "123456";
    private readonly Phase3RegistrationFixture _f;
    private Phase3Data D => _f.Data;
    private Phase3Api Api => _f.Api;

    public FamilyLoginTests(Phase3RegistrationFixture fixture) => _f = fixture;

    private static string Mobile() => "0915" + Random.Shared.Next(1000000, 9999999);

    /// <summary>Random national code with a valid check digit.</summary>
    private static string NationalCode(int? firstDigit = null)
    {
        while (true)
        {
            var digits = Enumerable.Range(0, 9).Select(_ => Random.Shared.Next(0, 10)).ToArray();
            if (firstDigit.HasValue) digits[0] = firstDigit.Value;
            if (digits.Distinct().Count() == 1) continue;
            var sum = digits.Select((d, i) => d * (10 - i)).Sum() % 11;
            return string.Concat(digits) + (sum < 2 ? sum : 11 - sum);
        }
    }

    private static string ToPersianDigits(string s) => string.Concat(s.Select(c => char.IsDigit(c) ? (char)('۰' + (c - '0')) : c));

    private Task<HttpResponseMessage> LoginRawAsync(string username, string password, string? tenantSlug = null) =>
        _f.Factory.CreateClient().PostAsJsonAsync("/api/v1/auth/login", new { username, password, tenantSlug });

    private async Task<(string Token, JsonElement Body)> LoginAsync(string username, string password = InitialPassword, string? tenantSlug = null)
    {
        var res = await LoginRawAsync(username, password, tenantSlug);
        var body = await Phase3Api.JsonAsync(res, HttpStatusCode.OK);
        return (body.GetProperty("accessToken").GetString()!, body);
    }

    private async Task<HttpResponseMessage> GetWithTokenAsync(string url, string token)
    {
        using var req = new HttpRequestMessage(HttpMethod.Get, url);
        req.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", token);
        return await _f.Factory.CreateClient().SendAsync(req);
    }

    private async Task<JsonElement> RegisterFamilyAsync(object newStudent, object? guardian, Guid? classId = null) =>
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            newStudent,
            guardian,
            classGroupId = classId ?? D.ClassA,
            paymentPlan = "Full"
        }), HttpStatusCode.Created);

    private static JsonElement Login(JsonElement registration, string role) =>
        registration.GetProperty("familyLogins").EnumerateArray().Single(l => l.GetProperty("role").GetString() == role);

    [Fact]
    public async Task NewStudentAndGuardian_GetLogins_UsernameIsOwnMobile_InitialPassword_MustChange_AndOwnScopeOnly()
    {
        var studentMobile = Mobile();
        var guardianMobile = Mobile();
        var reg = await RegisterFamilyAsync(
            new { firstName = "سارا", lastName = "خانواده‌ورود-۱", mobile = studentMobile, nationalCode = NationalCode() },
            new { firstName = "مریم", lastName = "خانواده‌ورود-۱", mobile = guardianMobile, nationalCode = NationalCode(), relationship = "Mother" });

        var studentLogin = Login(reg, "Student");
        var guardianLogin = Login(reg, "Guardian");
        Assert.Equal(studentMobile, studentLogin.GetProperty("username").GetString());
        Assert.Equal(guardianMobile, guardianLogin.GetProperty("username").GetString());
        Assert.True(studentLogin.GetProperty("isNew").GetBoolean());
        Assert.Equal(InitialPassword, studentLogin.GetProperty("initialPassword").GetString());
        Assert.Equal(InitialPassword, guardianLogin.GetProperty("initialPassword").GetString());

        // Student: signs in (Persian digits accepted), must change password, sees own registration only.
        var (studentToken, studentBody) = await LoginAsync(ToPersianDigits(studentMobile));
        Assert.True(studentBody.GetProperty("mustChangePassword").GetBoolean());
        var registrationId = reg.GetProperty("id").GetGuid();
        Assert.Equal(HttpStatusCode.OK, (await GetWithTokenAsync($"/api/v1/registrations/{registrationId}", studentToken)).StatusCode);
        var other = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.StudentC, D.ClassA2)), HttpStatusCode.Created);
        Assert.Equal(HttpStatusCode.NotFound, (await GetWithTokenAsync($"/api/v1/registrations/{other.GetProperty("id").GetGuid()}", studentToken)).StatusCode);

        // Guardian: signs in and sees exactly the registered child.
        var (guardianToken, guardianBody) = await LoginAsync(guardianMobile);
        Assert.True(guardianBody.GetProperty("mustChangePassword").GetBoolean());
        var me = await Phase3Api.JsonAsync(await GetWithTokenAsync("/api/v1/me/guardian", guardianToken), HttpStatusCode.OK);
        var children = me.GetProperty("children").EnumerateArray().Select(c => c.GetProperty("studentPersonId").GetGuid()).ToList();
        Assert.Equal(new[] { reg.GetProperty("student").GetProperty("id").GetGuid() }, children);
        Assert.Equal(HttpStatusCode.NotFound, (await GetWithTokenAsync($"/api/v1/registrations/{other.GetProperty("id").GetGuid()}", guardianToken)).StatusCode);

        // Staff re-reading the registration see the usernames, never the password.
        var detail = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{registrationId}", "p3_recep_a"), HttpStatusCode.OK);
        var staffView = Login(detail, "Student");
        Assert.Equal(studentMobile, staffView.GetProperty("username").GetString());
        Assert.Equal(JsonValueKind.Null, staffView.GetProperty("initialPassword").ValueKind);
    }

    [Fact]
    public async Task StudentWithParentsMobile_SignsInWithNationalCode_GuardianKeepsTheMobile()
    {
        var sharedMobile = Mobile();
        var studentCode = NationalCode();
        var reg = await RegisterFamilyAsync(
            new { firstName = "علی", lastName = "خانواده‌ورود-۲", mobile = sharedMobile, nationalCode = studentCode },
            new { firstName = "رضا", lastName = "خانواده‌ورود-۲", mobile = sharedMobile, relationship = "Father" });

        Assert.Equal(studentCode, Login(reg, "Student").GetProperty("username").GetString());
        Assert.Equal(sharedMobile, Login(reg, "Guardian").GetProperty("username").GetString());

        var (_, studentBody) = await LoginAsync(ToPersianDigits(studentCode));
        Assert.Equal(reg.GetProperty("student").GetProperty("id").GetGuid(), studentBody.GetProperty("user").GetProperty("personId").GetGuid());
        var (_, guardianBody) = await LoginAsync(sharedMobile);
        Assert.Equal(reg.GetProperty("guardian").GetProperty("id").GetGuid(), guardianBody.GetProperty("user").GetProperty("personId").GetGuid());
    }

    [Fact]
    public async Task StudentWithOwnMobile_CanAlsoSignInWithNationalCode()
    {
        var mobile = Mobile();
        var code = NationalCode();
        var reg = await RegisterFamilyAsync(new { firstName = "نگار", lastName = "خانواده‌ورود-۳", mobile, nationalCode = code }, null);
        Assert.Equal(mobile, Login(reg, "Student").GetProperty("username").GetString());

        var (_, body) = await LoginAsync(code);
        Assert.Equal(reg.GetProperty("student").GetProperty("id").GetGuid(), body.GetProperty("user").GetProperty("personId").GetGuid());
    }

    [Fact]
    public async Task NationalCodeStartingWith9_IsNotMistakenForAMobile()
    {
        // "9xxxxxxxxx" is also a mobile without its leading 0; both forms are tried.
        var code = NationalCode(firstDigit: 9);
        var reg = await RegisterFamilyAsync(new { firstName = "نه", lastName = "خانواده‌ورود-۸", nationalCode = code }, null);
        Assert.Equal(code, Login(reg, "Student").GetProperty("username").GetString());

        var (_, body) = await LoginAsync(ToPersianDigits(code));
        Assert.Equal(reg.GetProperty("student").GetProperty("id").GetGuid(), body.GetProperty("user").GetProperty("personId").GetGuid());
    }

    [Fact]
    public async Task SameParent_SecondChild_ReusesGuardian_OneLoginSeesBothChildren()
    {
        var parentMobile = Mobile();
        var first = await RegisterFamilyAsync(
            new { firstName = "کودک‌اول", lastName = "خانواده‌ورود-۴", nationalCode = NationalCode() },
            new { firstName = "پروین", lastName = "خانواده‌ورود-۴", mobile = parentMobile, relationship = "Mother" });
        var second = await RegisterFamilyAsync(
            new { firstName = "کودک‌دوم", lastName = "خانواده‌ورود-۴", nationalCode = NationalCode() },
            new { firstName = "پروین", lastName = "خانواده‌ورود-۴", mobile = parentMobile, relationship = "Mother" }, D.ClassA2);

        var guardianId = first.GetProperty("guardian").GetProperty("id").GetGuid();
        Assert.Equal(guardianId, second.GetProperty("guardian").GetProperty("id").GetGuid());
        Assert.False(Login(second, "Guardian").GetProperty("isNew").GetBoolean());
        Assert.Equal(JsonValueKind.Null, Login(second, "Guardian").GetProperty("initialPassword").ValueKind);

        var (token, _) = await LoginAsync(parentMobile);
        var me = await Phase3Api.JsonAsync(await GetWithTokenAsync("/api/v1/me/guardian", token), HttpStatusCode.OK);
        var children = me.GetProperty("children").EnumerateArray().Select(c => c.GetProperty("studentPersonId").GetGuid()).ToHashSet();
        Assert.Equal(new HashSet<Guid> { first.GetProperty("student").GetProperty("id").GetGuid(), second.GetProperty("student").GetProperty("id").GetGuid() }, children);

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        Assert.Equal(1, await db.Persons.IgnoreQueryFilters().CountAsync(p => p.Type == PersonType.Guardian && p.LastName == "خانواده‌ورود-۴"));
    }

    [Fact]
    public async Task ExistingAccount_IsNeverTakenOver_ByRegistration()
    {
        // p3_student_a already has a login: registering them again must not add or change an account.
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(D.StudentA, D.ClassA3)), HttpStatusCode.Created);
        var login = Login(reg, "Student");
        Assert.Equal("p3_student_a", login.GetProperty("username").GetString());
        Assert.False(login.GetProperty("isNew").GetBoolean());
        Assert.Equal(HttpStatusCode.Unauthorized, (await LoginRawAsync("p3_student_a", InitialPassword)).StatusCode);
    }

    [Fact]
    public async Task StudentWithoutMobileOrNationalCode_GetsNoLogin()
    {
        var reg = await RegisterFamilyAsync(new { firstName = "بی‌شناسه", lastName = "خانواده‌ورود-۵" }, null);
        Assert.Empty(reg.GetProperty("familyLogins").EnumerateArray());
    }

    [Fact]
    public async Task InvalidGuardianNationalCode_IsRejected()
    {
        await Phase3Api.AssertErrorAsync(await Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "هنرجو", lastName = "خانواده‌ورود-۶" },
            guardian = new { firstName = "ولی", lastName = "خانواده‌ورود-۶", mobile = Mobile(), nationalCode = "1234567890" },
            classGroupId = D.ClassA,
            paymentPlan = "Full"
        }), HttpStatusCode.BadRequest, "registration.guardian_national_code_invalid");
    }

    [Fact]
    public async Task TenantSlug_RestrictsLoginToThatAcademy()
    {
        var mobile = Mobile();
        await RegisterFamilyAsync(new { firstName = "آرش", lastName = "خانواده‌ورود-۷", mobile }, null);

        await LoginAsync(mobile, tenantSlug: "seeb");
        // An app built with a slug the server does not know keeps working (global lookup), rather than locking everyone out.
        Assert.Equal(HttpStatusCode.OK, (await LoginRawAsync(mobile, InitialPassword, "no-such-academy")).StatusCode);

        string otherSlug;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            otherSlug = await _f.Db(scope).Tenants.IgnoreQueryFilters().Where(t => t.Slug.StartsWith("p3-tenant-b-")).Select(t => t.Slug).FirstAsync();
        }
        Assert.Equal(HttpStatusCode.Unauthorized, (await LoginRawAsync(mobile, InitialPassword, otherSlug)).StatusCode);
    }

    [Fact]
    public async Task StudentAndGuardian_CanReadPublishedReportCards_Without403()
    {
        var studentMobile = Mobile();
        var guardianMobile = Mobile();
        var reg = await RegisterFamilyAsync(
            new { firstName = "مهدی", lastName = "خانواده‌کارنامه-۱", mobile = studentMobile, nationalCode = NationalCode() },
            new { firstName = "احمد", lastName = "خانواده‌کارنامه-۱", mobile = guardianMobile, nationalCode = NationalCode(), relationship = "Father" });

        var studentPersonId = reg.GetProperty("student").GetProperty("id").GetGuid();
        var classId = D.ClassA;

        // Persist a progress report card for this student
        Guid reportCardId;
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var card = Acadora.Modules.Academic.Domain.ProgressReportCard.Generate(
                D.TenantA,
                studentPersonId,
                classId,
                "ترم پاییز",
                attendancePercentage: 95.0,
                averageGradePercent: 90.0,
                totalAssessmentsCount: 5,
                teacherSummaryNotes: "{\"reportCardId\":\"" + Guid.NewGuid() + "\",\"courseTitle\":\"نقاشی\",\"isPublishedToParents\":true}"
            );
            db.ProgressReportCards.Add(card);
            await db.SaveChangesAsync();
            reportCardId = card.Id;
        }

        var (studentToken, _) = await LoginAsync(studentMobile);
        var (guardianToken, _) = await LoginAsync(guardianMobile);

        // Student reads evaluations -> 200 OK (previously 403 Forbidden!)
        var studentRes = await GetWithTokenAsync("/api/v1/academic/evaluations", studentToken);
        Assert.Equal(HttpStatusCode.OK, studentRes.StatusCode);
        var studentCards = await studentRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(studentCards.GetArrayLength() >= 1);

        // Guardian reads evaluations -> 200 OK (previously 403 Forbidden!)
        var guardianRes = await GetWithTokenAsync("/api/v1/academic/evaluations", guardianToken);
        Assert.Equal(HttpStatusCode.OK, guardianRes.StatusCode);
        var guardianCards = await guardianRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(guardianCards.GetArrayLength() >= 1);

        // Anonymous reads -> 401 Unauthorized
        var anonRes = await _f.Factory.CreateClient().GetAsync("/api/v1/academic/evaluations");
        Assert.Equal(HttpStatusCode.Unauthorized, anonRes.StatusCode);
    }
}
