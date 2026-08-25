using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase2PeopleTests
{
    [Fact]
    public void StudentProfile_StateTransitions_ValidatesLifecycleMachine()
    {
        var tenantId = Guid.NewGuid();
        var personId = Guid.NewGuid();

        var studentResult = StudentProfile.Create(tenantId, personId, StudentStatus.Lead);
        Assert.True(studentResult.IsSuccess);
        var student = studentResult.Value;

        Assert.Equal(StudentStatus.Lead, student.Status);
        Assert.Equal(MediaConsentScope.None, student.MediaConsent);

        // 1. Lead -> Registered (Valid)
        var toRegistered = student.TransitionStatus(StudentStatus.Registered);
        Assert.True(toRegistered.IsSuccess);
        Assert.Equal(StudentStatus.Registered, student.Status);

        // 2. Registered -> Active (Valid)
        var toActive = student.TransitionStatus(StudentStatus.Active);
        Assert.True(toActive.IsSuccess);
        Assert.Equal(StudentStatus.Active, student.Status);

        // 3. Active -> Completed (Valid)
        var toCompleted = student.TransitionStatus(StudentStatus.Completed);
        Assert.True(toCompleted.IsSuccess);
        Assert.Equal(StudentStatus.Completed, student.Status);

        // 4. Completed -> Active (Renewal, Valid)
        var renewal = student.TransitionStatus(StudentStatus.Active, "تمدید ترم جدید");
        Assert.True(renewal.IsSuccess);
        Assert.Equal(StudentStatus.Active, student.Status);

        // 5. Active -> Inactive -> Archived (Valid)
        student.TransitionStatus(StudentStatus.Inactive);
        var toArchived = student.TransitionStatus(StudentStatus.Archived);
        Assert.True(toArchived.IsSuccess);
        Assert.Equal(StudentStatus.Archived, student.Status);

        // 6. Invalid transition: Archived -> Lead (Must Fail)
        var invalidTransition = student.TransitionStatus(StudentStatus.Lead);
        Assert.True(invalidTransition.IsFailure);
        Assert.Equal("student.invalid_status_transition", invalidTransition.Error.Code);
    }

    [Fact]
    public void StudentProfile_MediaConsent_AndMedicalEmergency_UpdatesCorrectly()
    {
        var tenantId = Guid.NewGuid();
        var personId = Guid.NewGuid();

        var student = StudentProfile.Create(
            tenantId,
            personId,
            initialStatus: StudentStatus.Registered,
            mediaConsent: MediaConsentScope.None
        ).Value;

        Assert.Equal(MediaConsentScope.None, student.MediaConsent);

        // Update Media Consent
        student.UpdateMediaConsent(MediaConsentScope.SocialMedia);
        Assert.Equal(MediaConsentScope.SocialMedia, student.MediaConsent);

        // Update Medical and Emergency
        var med = new MedicalInfo("حساسیت به رنگ روغنی و بادام زمینی", "نیاز به عینک نزدیک‌بین");
        var emg = new EmergencyContactInfo("مریم حسینی", "مادر", "09121112233");

        student.UpdateMedicalAndEmergency(med, emg, "دبستان اندیشه", "پایه چهارم", "هنرجوی بسیار مستعد در طراحی");

        Assert.Equal("حساسیت به رنگ روغنی و بادام زمینی", student.Allergies);
        Assert.Equal("مریم حسینی", student.EmergencyContactName);
        Assert.Equal("پایه چهارم", student.GradeLevel);
    }

    [Fact]
    public void TeacherProfile_PaymentModels_AndContract_EnforcesInvariants()
    {
        var tenantId = Guid.NewGuid();
        var personId = Guid.NewGuid();
        var branch1 = Guid.NewGuid();
        var branch2 = Guid.NewGuid();

        // 1. Hybrid Contract
        var contract = new TeacherContractInfo
        {
            ContractNumber = "T-1405-01",
            PaymentModel = TeacherPaymentModel.Hybrid,
            BaseSalary = Money.FromTomans(10_000_000), // 10M Toman
            PerSessionRate = Money.FromTomans(200_000), // 200k Toman per session
            RevenueSharePercentage = 0.25m, // 25% revenue share
            StartDateUtc = new DateTime(2026, 4, 1, 0, 0, 0, DateTimeKind.Utc),
            EndDateUtc = new DateTime(2027, 3, 29, 0, 0, 0, DateTimeKind.Utc)
        };

        var teacherResult = TeacherProfile.Create(
            tenantId,
            personId,
            contract,
            bio: "مدرس ارشد انیمیشن و نقاشی دیجیتال",
            skills: ["طراحی کاراکتر", "رنگ‌شناسی", "مایا"],
            assignedBranches: [branch1, branch2]);

        Assert.True(teacherResult.IsSuccess);
        var teacher = teacherResult.Value;

        Assert.Equal(TeacherPaymentModel.Hybrid, teacher.PaymentModel);
        Assert.Equal(100_000_000, teacher.BaseSalary.Rials);
        Assert.Equal(2_000_000, teacher.PerSessionRate.Rials);
        Assert.Equal(0.25m, teacher.RevenueSharePercentage);
        Assert.Equal(3, teacher.Skills.Count);
        Assert.Equal(2, teacher.AssignedBranchIds.Count);

        // Invalid percentage (e.g. 150% = 1.5m -> Must Fail)
        var invalidContract = new TeacherContractInfo { RevenueSharePercentage = 1.5m };
        var updateInvalid = teacher.UpdateContract(invalidContract);
        Assert.True(updateInvalid.IsFailure);
        Assert.Equal("teacher.invalid_percentage", updateInvalid.Error.Code);
    }

    [Fact]
    public void StaffProfile_CreatesWithBranchesAndStatus()
    {
        var tenantId = Guid.NewGuid();
        var personId = Guid.NewGuid();
        var branchId = Guid.NewGuid();

        var staffResult = StaffProfile.Create(
            tenantId,
            personId,
            StaffRoleType.Receptionist,
            jobTitle: "مسئول پذیرش و ثبت‌نام شیفت عصر",
            assignedBranchIds: [branchId]);

        Assert.True(staffResult.IsSuccess);
        var staff = staffResult.Value;

        Assert.Equal(StaffRoleType.Receptionist, staff.RoleType);
        Assert.True(staff.IsActive);
        Assert.Single(staff.AssignedBranchIds);

        staff.SetStatus(false);
        Assert.False(staff.IsActive);
    }

    [Fact]
    public void ChildPickup_AuthorizationAndLog_ValidatesSafetyAndDates()
    {
        var tenantId = Guid.NewGuid();
        var studentId = Guid.NewGuid();
        var staffUserId = Guid.NewGuid();

        var validFrom = new DateTime(2026, 8, 1, 0, 0, 0, DateTimeKind.Utc);
        var validUntil = new DateTime(2026, 8, 31, 0, 0, 0, DateTimeKind.Utc);

        var authResult = PickupAuthorization.Create(
            tenantId,
            studentId,
            authorizedPersonName: "سعید احمدی",
            relationship: "دایی",
            phone: PhoneNumber.Create("09124445566").Value,
            nationalCode: "0012345678",
            validFromUtc: validFrom,
            validUntilUtc: validUntil,
            notes: "فقط در روزهای زوج مجاز است"
        );

        Assert.True(authResult.IsSuccess);
        var auth = authResult.Value;

        // Validity check within date range
        var today = new DateTime(2026, 8, 25, 16, 0, 0, DateTimeKind.Utc);
        Assert.True(auth.IsValidForPickup(today));

        // Validity check outside date range (e.g. in September)
        var futureDate = new DateTime(2026, 9, 10, 16, 0, 0, DateTimeKind.Utc);
        Assert.False(auth.IsValidForPickup(futureDate));

        // Validity check after deactivation
        auth.SetStatus(false);
        Assert.False(auth.IsValidForPickup(today));

        // Record Child Pickup Log
        var logResult = ChildPickupLog.Create(
            tenantId,
            studentId,
            pickedUpByName: "سعید احمدی (دایی)",
            verifiedByStaffUserId: staffUserId,
            pickupAuthorizationId: auth.Id,
            pickedUpAtUtc: today,
            notes: "تطابق با کارت ملی انجام شد"
        );

        Assert.True(logResult.IsSuccess);
        var log = logResult.Value;
        Assert.Equal(studentId, log.StudentPersonId);
        Assert.Equal(staffUserId, log.VerifiedByStaffUserId);
        Assert.Equal("سعید احمدی (دایی)", log.PickedUpByPersonName);
    }

    [Fact]
    public void GuardianStudentLink_SupportsManyToOneAndPermissions()
    {
        var tenantId = Guid.NewGuid();
        var guardianId = Guid.NewGuid();
        var child1 = Guid.NewGuid();
        var child2 = Guid.NewGuid();

        var link1 = GuardianStudentLink.Create(tenantId, guardianId, child1, "Father", isPrimary: true, canPickup: true, financialAccess: true);
        var link2 = GuardianStudentLink.Create(tenantId, guardianId, child2, "Father", isPrimary: true, canPickup: true, financialAccess: true);

        Assert.Equal(guardianId, link1.GuardianPersonId);
        Assert.Equal(guardianId, link2.GuardianPersonId);
        Assert.Equal(child1, link1.StudentPersonId);
        Assert.Equal(child2, link2.StudentPersonId);
        Assert.True(link1.CanPickup);
        Assert.True(link1.HasFinancialAccess);
    }
}
