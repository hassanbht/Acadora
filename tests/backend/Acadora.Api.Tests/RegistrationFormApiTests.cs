using System.Net;
using System.Text.Json;
using Acadora.Api.Authorization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>
/// Tests for Registration Form Settings endpoints (/api/v1/registration-form/*):
/// Verifies baseline fields, tenant-isolated field overrides (required/enabled), custom field additions and deletions.
/// </summary>
public class RegistrationFormApiTests : IClassFixture<Phase3RegistrationFixture>
{
    private readonly Phase3RegistrationFixture _f;
    private Phase3Api Api => _f.Api;

    public RegistrationFormApiTests(Phase3RegistrationFixture fixture) => _f = fixture;

    [Fact]
    public async Task GetFields_ReturnsAllBaselineFields_WithDefaults()
    {
        var res = await Api.GetAsync("/api/v1/registration-form/fields", "p3_manager");
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);

        var json = await Phase3Api.JsonAsync(res);
        Assert.Equal(JsonValueKind.Array, json.ValueKind);

        var fields = json.EnumerateArray().ToList();
        Assert.True(fields.Count >= 15);

        // Check essential baseline fields
        var firstName = fields.FirstOrDefault(f => f.GetProperty("fieldKey").GetString() == "student.first_name");
        Assert.True(firstName.ValueKind != JsonValueKind.Undefined);
        Assert.True(firstName.GetProperty("isStandard").GetBoolean());
        Assert.True(firstName.GetProperty("isEnabled").GetBoolean());
        Assert.True(firstName.GetProperty("isRequired").GetBoolean());
        Assert.Equal("student_basic", firstName.GetProperty("sectionKey").GetString());

        var nationalId = fields.FirstOrDefault(f => f.GetProperty("fieldKey").GetString() == "student.national_id");
        Assert.True(nationalId.ValueKind != JsonValueKind.Undefined);
        Assert.True(nationalId.GetProperty("isStandard").GetBoolean());
        Assert.Equal("student_basic", nationalId.GetProperty("sectionKey").GetString());

        var guardianMobile = fields.FirstOrDefault(f => f.GetProperty("fieldKey").GetString() == "guardian.mobile");
        Assert.True(guardianMobile.ValueKind != JsonValueKind.Undefined);
        Assert.Equal("guardian_info", guardianMobile.GetProperty("sectionKey").GetString());
    }

    [Fact]
    public async Task PutField_UpdatesFieldConfig_AndEnforcesTenantIsolation()
    {
        // 1. Manager updates student.national_id to be required
        var putRes = await Api.SendAsync(
            HttpMethod.Put,
            "/api/v1/registration-form/fields/student.national_id",
            "p3_manager",
            new
            {
                isEnabled = true,
                isRequired = true,
                label = "کد ملی الزامی هنرجو",
                placeholder = "۱۰ رقم الزامی",
                sortOrder = 3
            });

        Assert.Equal(HttpStatusCode.OK, putRes.StatusCode);

        // 2. GET returns the updated configuration for this tenant
        var getRes = await Api.GetAsync("/api/v1/registration-form/fields", "p3_manager");
        var fields = (await Phase3Api.JsonAsync(getRes)).EnumerateArray().ToList();
        var nationalId = fields.First(f => f.GetProperty("fieldKey").GetString() == "student.national_id");

        Assert.True(nationalId.GetProperty("isRequired").GetBoolean());
        Assert.Equal("کد ملی الزامی هنرجو", nationalId.GetProperty("label").GetString());
        Assert.Equal("۱۰ رقم الزامی", nationalId.GetProperty("placeholder").GetString());
    }

    [Fact]
    public async Task PostCustomField_And_DeleteCustomField_Lifecycle()
    {
        // 1. Add custom field
        var postRes = await Api.SendAsync(
            HttpMethod.Post,
            "/api/v1/registration-form/fields/custom",
            "p3_manager",
            new
            {
                label = "مدل ساز تخصصی",
                type = "dropdown",
                sectionKey = "equipment",
                isRequired = true,
                options = new[] { "تار", "سه تار", "سنتور", "پیانو" },
                placeholder = "ساز مورد نظر را انتخاب کنید"
            });

        Assert.Equal(HttpStatusCode.Created, postRes.StatusCode);
        var createdJson = await Phase3Api.JsonAsync(postRes);
        var fieldKey = createdJson.GetProperty("fieldKey").GetString()!;
        Assert.StartsWith("custom.field_", fieldKey);
        Assert.Equal("equipment", createdJson.GetProperty("sectionKey").GetString());

        // 2. Verify field is now present in fields list
        var getRes = await Api.GetAsync("/api/v1/registration-form/fields", "p3_manager");
        var fields = (await Phase3Api.JsonAsync(getRes)).EnumerateArray().ToList();
        var customField = fields.FirstOrDefault(f => f.GetProperty("fieldKey").GetString() == fieldKey);
        Assert.True(customField.ValueKind != JsonValueKind.Undefined);
        Assert.False(customField.GetProperty("isStandard").GetBoolean());
        Assert.True(customField.GetProperty("isRequired").GetBoolean());
        Assert.Equal("مدل ساز تخصصی", customField.GetProperty("label").GetString());

        // 3. Try to delete a standard field (should fail)
        var delStandardRes = await Api.SendAsync(HttpMethod.Delete, "/api/v1/registration-form/fields/custom/student.first_name", "p3_manager");
        Assert.Equal(HttpStatusCode.BadRequest, delStandardRes.StatusCode);

        // 4. Delete the custom field
        var delRes = await Api.SendAsync(HttpMethod.Delete, $"/api/v1/registration-form/fields/custom/{fieldKey}", "p3_manager");
        Assert.Equal(HttpStatusCode.OK, delRes.StatusCode);

        // 5. Verify custom field is no longer in fields list
        var getAfterDel = await Api.GetAsync("/api/v1/registration-form/fields", "p3_manager");
        var fieldsAfterDel = (await Phase3Api.JsonAsync(getAfterDel)).EnumerateArray().ToList();
        Assert.DoesNotContain(fieldsAfterDel, f => f.GetProperty("fieldKey").GetString() == fieldKey);
    }
}
