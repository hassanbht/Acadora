using System.Net;
using System.Text.Json;
using Acadora.Modules.Core.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Person directory (<c>/api/v1/persons</c>): registered-people list, person-table view and audited edit.
/// Out-of-scope ids are 404, missing capability / non-staff scope is 403, invalid input is 400, duplicates 409.
/// </summary>
public class PersonDirectoryApiTests : IClassFixture<Phase3RegistrationFixture>
{
    private const string ValidNationalCode = "0499370899";
    private const string OtherValidNationalCode = "0010350829";

    private readonly Phase3RegistrationFixture _f;
    private Phase3Data D => _f.Data;
    private Phase3Api Api => _f.Api;

    public PersonDirectoryApiTests(Phase3RegistrationFixture fixture) => _f = fixture;

    private static IEnumerable<JsonElement> Items(JsonElement page) => page.GetProperty("items").EnumerateArray();
    private static IEnumerable<Guid> Ids(JsonElement page) => Items(page).Select(i => i.GetProperty("id").GetGuid());

    private async Task EnsureRegisteredAsync(Guid student, Guid cls)
    {
        using var scope = _f.Factory.Services.CreateScope();
        if (await _f.Db(scope).Registrations.AnyAsync(r => r.StudentPersonId == student)) return;
        await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, cls)));
    }

    [Fact]
    public async Task RegisteredOnly_ListsStudentsWithRegistrations_WithinBranchScope()
    {
        await EnsureRegisteredAsync(D.StudentMulti, D.ClassA2);

        var page = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/persons?registeredOnly=true&pageSize=100", "p3_recep_a"));
        var ids = Ids(page).ToList();
        Assert.Contains(D.StudentMulti, ids);
        Assert.DoesNotContain(D.StudentB, ids);           // branch B student: out of scope
        Assert.DoesNotContain(D.GuardianA, ids);          // registered-only = students
        var row = Items(page).First(i => i.GetProperty("id").GetGuid() == D.StudentMulti);
        Assert.True(row.GetProperty("registrationCount").GetInt32() >= 1);
        Assert.Equal("Student", row.GetProperty("type").GetString());

        // Registrations list now says who registered.
        var regs = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations?studentPersonId={D.StudentMulti}", "p3_recep_a"));
        Assert.Equal("هنرجو P3-Multi", regs.GetProperty("items")[0].GetProperty("studentFullName").GetString());
    }

    [Fact]
    public async Task AllPersons_FilterByType_AndCapabilityPerType()
    {
        // Academy manager sees every type, including staff.
        var staff = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/persons?type=Staff&pageSize=100", "p3_manager"));
        Assert.All(Items(staff), i => Assert.Equal("Staff", i.GetProperty("type").GetString()));
        Assert.NotEmpty(Items(staff));

        // Receptionist lacks staff.manage → staff persons are forbidden; guardians in scope are visible.
        await Phase3Api.AssertErrorAsync(await Api.GetAsync("/api/v1/persons?type=Staff", "p3_recep_a"), HttpStatusCode.Forbidden, "person.forbidden");
        var guardians = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/persons?type=Guardian&pageSize=100", "p3_recep_a"));
        var gIds = Ids(guardians).ToList();
        Assert.Contains(D.GuardianA, gIds);
        Assert.DoesNotContain(D.GuardianB, gIds); // linked only to a branch-B student

        // Search by name (Persian-normalized) and list masks the national code.
        var search = await Phase3Api.JsonAsync(await Api.GetAsync("/api/v1/persons?q=P3-Adult", "p3_manager"));
        Assert.Contains(D.StudentAdult, Ids(search));

        await Phase3Api.AssertErrorAsync(await Api.GetAsync("/api/v1/persons?type=Alien", "p3_manager"), HttpStatusCode.BadRequest, "person.invalid_type");
    }

    [Fact]
    public async Task NonStaffCallers_AreForbidden()
    {
        await Phase3Api.AssertErrorAsync(await Api.GetAsync("/api/v1/persons", "p3_teacher_a"), HttpStatusCode.Forbidden, "person.forbidden");
        await Phase3Api.AssertErrorAsync(await Api.GetAsync("/api/v1/persons", "p3_guardian_a"), HttpStatusCode.Forbidden, "person.forbidden");
        await Phase3Api.AssertErrorAsync(await Api.GetAsync($"/api/v1/persons/{D.StudentA}", "p3_student_a"), HttpStatusCode.Forbidden, "person.forbidden");
    }

    [Fact]
    public async Task Update_PersistsOnServer_AndIsAudited()
    {
        var body = new
        {
            firstName = "هنرجوی", lastName = "ویرایش‌شده", mobile = "09121112233", nationalCode = ValidNationalCode,
            birthDateUtc = new DateTime(2015, 3, 21, 0, 0, 0, DateTimeKind.Utc), email = "Kid@Example.com",
            address = "تهران", emergencyContact = "مادر: 09120000000"
        };
        var res = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentKid}", "p3_recep_a", body));
        Assert.Equal("هنرجوی ویرایش شده", res.GetProperty("fullName").GetString());
        Assert.Equal(ValidNationalCode, res.GetProperty("nationalCode").GetString());
        Assert.True(res.GetProperty("canEdit").GetBoolean());

        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var person = await db.Persons.AsNoTracking().SingleAsync(p => p.Id == D.StudentKid);
        Assert.Equal("ویرایش شده", person.LastName);
        Assert.Equal("09121112233", person.MobilePhone!.Value);
        Assert.Equal("kid@example.com", person.Email);
        Assert.True(await db.AuditLogs.AnyAsync(a => a.EntityName == nameof(Person) && a.EntityId == D.StudentKid.ToString()));

        // Detail reads back the server state.
        var detail = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/persons/{D.StudentKid}", "p3_manager"));
        Assert.Equal("تهران", detail.GetProperty("address").GetString());
        Assert.Contains(detail.GetProperty("relatives").EnumerateArray(), r => r.GetProperty("id").GetGuid() == D.GuardianA);
    }

    [Fact]
    public async Task Update_RejectsInvalidInput_Duplicates_AndOutOfScope()
    {
        object Body(string? nc = null, string? mobile = null, string first = "هنرجو") =>
            new { firstName = first, lastName = "P3-Adult", mobile, nationalCode = nc };

        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentAdult}", "p3_manager", Body(nc: "1234567890")),
            HttpStatusCode.BadRequest, "person.validation");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentAdult}", "p3_manager", Body(mobile: "123")),
            HttpStatusCode.BadRequest, "person.validation");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentAdult}", "p3_manager", Body(first: "")),
            HttpStatusCode.BadRequest, "person.validation");

        // Duplicate national code among students → 409 (the second student keeps its old value).
        var r1 = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentRace1}", "p3_manager",
            new { firstName = "هنرجو", lastName = "P3-Race1", nationalCode = OtherValidNationalCode }));
        Assert.Equal(OtherValidNationalCode, r1.GetProperty("nationalCode").GetString());

        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentRace2}", "p3_manager",
            new { firstName = "هنرجو", lastName = "P3-Race2", nationalCode = OtherValidNationalCode }), HttpStatusCode.Conflict, "person.duplicate_national_code");

        // Branch A receptionist: branch-B student does not exist for them (GET and PUT), teachers are read-only.
        await Phase3Api.AssertErrorAsync(await Api.GetAsync($"/api/v1/persons/{D.StudentB}", "p3_recep_a"), HttpStatusCode.NotFound, "person.not_found");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.StudentB}", "p3_recep_a",
            new { firstName = "x", lastName = "y" }), HttpStatusCode.NotFound, "person.not_found");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Put, $"/api/v1/persons/{D.TeacherA}", "p3_bm_a",
            new { firstName = "مدرس", lastName = "P3-A" }), HttpStatusCode.Forbidden, "person.forbidden");
    }
}
