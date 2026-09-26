using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class StudentAndGuardian360ApiTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public StudentAndGuardian360ApiTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> LoginAdminAsync()
    {
        var res = await _client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        res.EnsureSuccessStatusCode();
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        return body.GetProperty("accessToken").GetString()!;
    }

    [Fact]
    public async Task StudentDuplicateDetection_Api_ShouldReturnCandidateMatches()
    {
        var adminToken = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        // 1. Create a student with known national code and phone
        var uniqueSuffix = Guid.NewGuid().ToString("N")[..4];
        var createStudentRes = await _client.PostAsJsonAsync("/api/v1/people/students", new
        {
            firstName = "نیما",
            lastName = "صادقی" + uniqueSuffix,
            mobile = "09123456789",
            nationalCode = "0077993047",
            schoolName = "دبستان رازی"
        });
        createStudentRes.EnsureSuccessStatusCode();
        var studentData = await createStudentRes.Content.ReadFromJsonAsync<JsonElement>();
        var studentPersonId = studentData.GetProperty("personId").GetGuid();

        // 2. Check duplicate with same national code
        var checkRes = await _client.PostAsJsonAsync("/api/v1/people/students/duplicate-check", new
        {
            firstName = "نیما",
            lastName = "صادقی",
            nationalCode = "0077993047"
        });
        Assert.Equal(HttpStatusCode.OK, checkRes.StatusCode);
        var checkData = await checkRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(checkData.GetProperty("hasPotentialDuplicate").GetBoolean());
        // Phase 6: the API serialises every enum as its name (global JsonStringEnumConverter); this test predates that.
        Assert.Equal("ExactMatch", checkData.GetProperty("highestRiskLevel").GetString());

        // 3. Check duplicate with excludePersonId -> should not flag self
        var checkSelfRes = await _client.PostAsJsonAsync("/api/v1/people/students/duplicate-check", new
        {
            firstName = "نیما",
            lastName = "صادقی",
            nationalCode = "0077993047",
            excludePersonId = studentPersonId
        });
        var checkSelfData = await checkSelfRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.False(checkSelfData.GetProperty("hasPotentialDuplicate").GetBoolean());
    }

    [Fact]
    public async Task StudentActivityTimeline_Api_ShouldRecordAndRetrieveActivities()
    {
        var adminToken = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        // 1. Create a student
        var createStudentRes = await _client.PostAsJsonAsync("/api/v1/people/students", new
        {
            firstName = "روژان",
            lastName = "فرهمند",
            mobile = "09351234567"
        });
        createStudentRes.EnsureSuccessStatusCode();
        var studentData = await createStudentRes.Content.ReadFromJsonAsync<JsonElement>();
        var studentPersonId = studentData.GetProperty("personId").GetGuid();

        // 2. Add activity to student timeline
        var addActivityRes = await _client.PostAsJsonAsync($"/api/v1/people/students/{studentPersonId}/timeline", new
        {
            activityType = 12, // MedicalOrSafetyAlert
            title = "هشدار آلرژی به آجیل",
            description = "کودک نباید در تماس با بادام‌زمینی قرار گیرد",
            metadataJson = "{\"emergencyAction\": \"Call Parent Immediately\"}"
        });
        Assert.Equal(HttpStatusCode.Created, addActivityRes.StatusCode);

        // 3. Get timeline
        var getTimelineRes = await _client.GetAsync($"/api/v1/people/students/{studentPersonId}/timeline");
        Assert.Equal(HttpStatusCode.OK, getTimelineRes.StatusCode);
        var timelineData = await getTimelineRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(timelineData.GetProperty("totalCount").GetInt32() >= 1);
        var items = timelineData.GetProperty("items").EnumerateArray().ToList();
        Assert.Contains(items, item => item.GetProperty("title").GetString() == "هشدار آلرژی به آجیل");
    }

    [Fact]
    public async Task GuardianGranularPermissions_Api_ShouldLinkAndManagePermissions()
    {
        var adminToken = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        // 1. Create student & guardian
        var createStudentRes = await _client.PostAsJsonAsync("/api/v1/people/students", new
        {
            firstName = "آرش",
            lastName = "مقدم",
            mobile = "09129990011"
        });
        var studentPersonId = (await createStudentRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("personId").GetGuid();

        var createGuardianRes = await _client.PostAsJsonAsync("/api/v1/people/guardians", new
        {
            firstName = "سعید",
            lastName = "مقدم",
            mobile = "09129990022"
        });
        var guardianPersonId = (await createGuardianRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("guardianPersonId").GetGuid();

        // 2. Link guardian with custom permissions
        var linkRes = await _client.PostAsJsonAsync($"/api/v1/people/students/{studentPersonId}/guardians", new
        {
            guardianPersonId = guardianPersonId,
            studentPersonId = studentPersonId,
            relationship = "پدر",
            isPrimaryContact = true,
            canPickup = true,
            hasFinancialAccess = true,
            hasEducationalAccess = true,
            isEmergencyContact = true,
            canConsentMedia = false,
            priorityOrder = 1,
            notes = "تماس اول در صورت بروز هرگونه نیاز"
        });
        Assert.Equal(HttpStatusCode.Created, linkRes.StatusCode);

        // 3. List linked guardians
        var listRes = await _client.GetAsync($"/api/v1/people/students/{studentPersonId}/guardians");
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        var list = await listRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        var linked = list!.First(l => l.GetProperty("guardianPersonId").GetGuid() == guardianPersonId);
        Assert.Equal("پدر", linked.GetProperty("relationship").GetString());
        Assert.False(linked.GetProperty("canConsentMedia").GetBoolean());
        Assert.True(linked.GetProperty("hasFinancialAccess").GetBoolean());

        // 4. Update permissions
        var updateRes = await _client.PutAsJsonAsync($"/api/v1/people/students/{studentPersonId}/guardians/{guardianPersonId}", new
        {
            relationship = "پدر",
            isPrimaryContact = false,
            canPickup = false,
            hasFinancialAccess = false,
            hasEducationalAccess = true,
            isEmergencyContact = true,
            canConsentMedia = true,
            priorityOrder = 2,
            notes = "فقط دسترسی آموزشی دارد"
        });
        Assert.Equal(HttpStatusCode.OK, updateRes.StatusCode);

        // 5. Verify updated
        var listResAfter = await _client.GetAsync($"/api/v1/people/students/{studentPersonId}/guardians");
        var listAfter = await listResAfter.Content.ReadFromJsonAsync<List<JsonElement>>();
        var updatedLink = listAfter!.First(l => l.GetProperty("guardianPersonId").GetGuid() == guardianPersonId);
        Assert.False(updatedLink.GetProperty("canPickup").GetBoolean());
        Assert.False(updatedLink.GetProperty("hasFinancialAccess").GetBoolean());
        Assert.True(updatedLink.GetProperty("hasEducationalAccess").GetBoolean());
    }

    [Fact]
    public async Task CustomFields_Api_ShouldSupportFullDefinitionAndValueStorage()
    {
        var adminToken = await LoginAdminAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);

        var key = "blood_type_" + Guid.NewGuid().ToString("N")[..4];

        // 1. Create definition
        var createDefRes = await _client.PostAsJsonAsync("/api/v1/custom-fields/definitions", new
        {
            entityType = "Student",
            fieldKey = key,
            labelFa = "گروه خونی",
            labelEn = "Blood Type",
            dataType = 6, // Select
            isRequired = false,
            optionsJson = "[\"A+\", \"B+\", \"O+\", \"AB+\"]",
            displayOrder = 1
        });
        Assert.Equal(HttpStatusCode.Created, createDefRes.StatusCode);
        var defData = await createDefRes.Content.ReadFromJsonAsync<JsonElement>();
        var defId = defData.GetProperty("id").GetGuid();

        // 2. Query definitions
        var getDefsRes = await _client.GetAsync("/api/v1/custom-fields/definitions?entityType=Student");
        Assert.Equal(HttpStatusCode.OK, getDefsRes.StatusCode);
        var defs = await getDefsRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        Assert.Contains(defs!, d => d.GetProperty("id").GetGuid() == defId);

        // 3. Set value on an entity
        var dummyStudentId = Guid.NewGuid();
        var setValRes = await _client.PostAsJsonAsync($"/api/v1/custom-fields/values/{dummyStudentId}", new
        {
            values = new[]
            {
                new { definitionId = defId, valueText = "O+" }
            }
        });
        Assert.Equal(HttpStatusCode.OK, setValRes.StatusCode);

        // 4. Retrieve value
        var getValRes = await _client.GetAsync($"/api/v1/custom-fields/values/{dummyStudentId}");
        Assert.Equal(HttpStatusCode.OK, getValRes.StatusCode);
        var valList = await getValRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        var entry = valList!.First(v => v.GetProperty("definitionId").GetGuid() == defId);
        Assert.Equal("O+", entry.GetProperty("value").GetString());
        Assert.Equal("گروه خونی", entry.GetProperty("labelFa").GetString());
    }
}
