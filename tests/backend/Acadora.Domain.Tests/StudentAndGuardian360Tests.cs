using Acadora.Modules.Core.Domain;
using Acadora.Modules.Core.Services;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class StudentAndGuardian360Tests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void GuardianStudentLink_WithGranularPermissions_ShouldPersistAndAllowUpdates()
    {
        var guardianId = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        // Create with full granular permissions
        var link = GuardianStudentLink.Create(
            _tenantId,
            guardianId,
            studentId,
            relationship: "Mother",
            isPrimary: true,
            canPickup: true,
            financialAccess: true,
            educationalAccess: true,
            isEmergencyContact: true,
            canConsentMedia: false,
            priorityOrder: 1,
            notes: "مجوز ترخیص فقط با هماهنگی تلفنی");

        Assert.Equal(guardianId, link.GuardianPersonId);
        Assert.Equal(studentId, link.StudentPersonId);
        Assert.Equal("Mother", link.Relationship);
        Assert.True(link.IsPrimaryContact);
        Assert.True(link.CanPickup);
        Assert.True(link.HasFinancialAccess);
        Assert.True(link.HasEducationalAccess);
        Assert.True(link.IsEmergencyContact);
        Assert.False(link.CanConsentMedia);
        Assert.Equal(1, link.PriorityOrder);
        Assert.Equal("مجوز ترخیص فقط با هماهنگی تلفنی", link.Notes);

        // Update permissions
        link.UpdatePermissions(
            relationship: "Guardian",
            isPrimaryContact: false,
            canPickup: false,
            hasFinancialAccess: false,
            hasEducationalAccess: true,
            isEmergencyContact: true,
            canConsentMedia: true,
            priorityOrder: 2,
            notes: "دسترسی مالی لغو شد");

        Assert.Equal("Guardian", link.Relationship);
        Assert.False(link.IsPrimaryContact);
        Assert.False(link.CanPickup);
        Assert.False(link.HasFinancialAccess);
        Assert.True(link.HasEducationalAccess);
        Assert.True(link.IsEmergencyContact);
        Assert.True(link.CanConsentMedia);
        Assert.Equal(2, link.PriorityOrder);
        Assert.Equal("دسترسی مالی لغو شد", link.Notes);
    }

    [Fact]
    public void StudentActivityTimeline_ShouldValidateInvariantsAndCreateSuccessfully()
    {
        var studentId = Guid.NewGuid();

        // Failure when studentId is empty
        var failStudent = StudentActivityTimeline.Create(
            _tenantId,
            Guid.Empty,
            StudentActivityType.GeneralNote,
            "یادداشت تستی");
        Assert.True(failStudent.IsFailure);
        Assert.Equal("timeline.student_required", failStudent.Error.Code);

        // Failure when title is empty
        var failTitle = StudentActivityTimeline.Create(
            _tenantId,
            studentId,
            StudentActivityType.MedicalOrSafetyAlert,
            "");
        Assert.True(failTitle.IsFailure);
        Assert.Equal("timeline.title_required", failTitle.Error.Code);

        // Success
        var success = StudentActivityTimeline.Create(
            _tenantId,
            studentId,
            StudentActivityType.MedicalOrSafetyAlert,
            "آلرژی شدید به گلوتن",
            "نیاز به مراقبت در زمان تغذیه دارد",
            metadataJson: "{\"severity\": \"high\"}");

        Assert.True(success.IsSuccess);
        Assert.Equal(studentId, success.Value.StudentPersonId);
        Assert.Equal(StudentActivityType.MedicalOrSafetyAlert, success.Value.ActivityType);
        Assert.Equal("آلرژی شدید به گلوتن", success.Value.Title);
        Assert.Equal("نیاز به مراقبت در زمان تغذیه دارد", success.Value.Description);
        Assert.Equal("{\"severity\": \"high\"}", success.Value.MetadataJson);
    }

    [Fact]
    public void StudentDuplicateDetectionEngine_ShouldIdentifyExactNationalCodeAndFuzzyNames()
    {
        var student1Id = Guid.NewGuid();
        var phone1 = PhoneNumber.Create("09121112233").Value;

        // Existing students
        var student1 = Person.Create(
            _tenantId,
            "سارا",
            "رضایی",
            PersonType.Student,
            phone1,
            nationalCode: "0012345678").Value;

        var student2 = Person.Create(
            _tenantId,
            "محمد",
            "احمدی",
            PersonType.Student,
            PhoneNumber.Create("09355556677").Value,
            nationalCode: "0088888888").Value;

        var existingList = new List<Person> { student1, student2 };

        // 1. Exact National Code match
        var req1 = new DuplicateCheckRequest(
            FirstName: "سارا",
            LastName: "رضایی",
            NationalCode: "0012345678");

        var result1 = StudentDuplicateDetectionEngine.Evaluate(req1, existingList);
        Assert.True(result1.HasPotentialDuplicate);
        Assert.Equal(DuplicateRiskLevel.ExactMatch, result1.HighestRiskLevel);
        Assert.Contains(result1.Candidates, c => c.MatchReason == "تطابق دقیق کدملی" && c.ConfidenceScore == 100);

        // 2. Exact Mobile match
        var req2 = new DuplicateCheckRequest(
            FirstName: "فاطمه",
            LastName: "کمالی",
            MobilePhone: "09121112233");

        var result2 = StudentDuplicateDetectionEngine.Evaluate(req2, existingList);
        Assert.True(result2.HasPotentialDuplicate);
        Assert.Equal(DuplicateRiskLevel.High, result2.HighestRiskLevel);
        Assert.Contains(result2.Candidates, c => c.MatchReason == "تطابق دقیق شماره همراه");

        // 3. Normalized Name match (with Persian ye/kaf variations)
        var req3 = new DuplicateCheckRequest(
            FirstName: "محمد",
            LastName: "احمدي"); // Arabic Yeh

        var result3 = StudentDuplicateDetectionEngine.Evaluate(req3, existingList);
        Assert.True(result3.HasPotentialDuplicate);
        Assert.Equal(DuplicateRiskLevel.Medium, result3.HighestRiskLevel);
        Assert.Contains(result3.Candidates, c => c.MatchReason == "تطابق کامل نام و نام خانوادگی");

        // 4. Excluded person should not trigger match
        var req4 = new DuplicateCheckRequest(
            FirstName: "سارا",
            LastName: "رضایی",
            NationalCode: "0012345678",
            ExcludePersonId: student1.Id);

        var result4 = StudentDuplicateDetectionEngine.Evaluate(req4, existingList);
        Assert.False(result4.HasPotentialDuplicate);
        Assert.Empty(result4.Candidates);
    }

    [Fact]
    public void CustomFields_ShouldSupportCreationValidationAndValues()
    {
        // Fail empty key
        var failKey = CustomFieldDefinition.Create(
            _tenantId,
            "Student",
            "",
            "نام مدرسه قبلی");
        Assert.True(failKey.IsFailure);

        // Success Definition
        var def = CustomFieldDefinition.Create(
            _tenantId,
            "Student",
            "previous_school",
            "نام مدرسه قبلی",
            labelEn: "Previous School",
            dataType: CustomFieldDataType.Text,
            isRequired: false);

        Assert.True(def.IsSuccess);
        Assert.Equal("Student", def.Value.EntityType);
        Assert.Equal("previous_school", def.Value.FieldKey);
        Assert.Equal("نام مدرسه قبلی", def.Value.LabelFa);

        // Update Definition
        var update = def.Value.Update(
            "مدرسه یا مهدکودک قبلی",
            labelEn: "Previous School / Kindergarten",
            isRequired: true,
            optionsJson: null,
            defaultValue: "نامشخص",
            displayOrder: 2,
            isActive: true);

        Assert.True(update.IsSuccess);
        Assert.Equal("مدرسه یا مهدکودک قبلی", def.Value.LabelFa);
        Assert.True(def.Value.IsRequired);
        Assert.Equal("نامشخص", def.Value.DefaultValue);

        // Custom Value
        var studentPersonId = Guid.NewGuid();
        var val = CustomFieldValue.Create(_tenantId, def.Value.Id, studentPersonId, "دبستان حکمت");
        Assert.True(val.IsSuccess);
        Assert.Equal("دبستان حکمت", val.Value.ValueText);

        val.Value.SetValue("دبستان دانشمند");
        Assert.Equal("دبستان دانشمند", val.Value.ValueText);
    }
}
