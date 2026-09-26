using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum StudentStatus
{
    Lead = 1,
    Registered = 2,
    Active = 3,
    Completed = 4,
    Inactive = 5,
    Archived = 6
}

public enum MediaConsentScope
{
    None = 0,             // پیش‌فرض امن: بدون رضایت انتشار
    InternalOnly = 1,     // فقط استفاده در تابلوی اعلانات داخلی آموزشگاه
    SocialMedia = 2,      // انتشار در اینستاگرام و کانال‌های اطلاع‌رسانی
    FullMarketing = 3     // استفاده در پوسترها، تبلیغات عمومی و وبسایت
}

public sealed record MedicalInfo(
    string? Allergies = null,
    string? SpecialNeeds = null,
    string? BloodType = null,
    string? DoctorContact = null);

public sealed record EmergencyContactInfo(
    string Name,
    string Relationship,
    string Phone);

public sealed class StudentProfile : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public StudentStatus Status { get; private set; } = StudentStatus.Lead;
    public MediaConsentScope MediaConsent { get; private set; } = MediaConsentScope.None;
    public string? SchoolName { get; private set; }
    public string? GradeLevel { get; private set; }
    public string? Allergies { get; private set; }
    public string? SpecialNeeds { get; private set; }
    public string? EmergencyContactName { get; private set; }
    public string? EmergencyContactPhone { get; private set; }
    public string? EmergencyContactRelationship { get; private set; }
    public string? InternalNotes { get; private set; }
    /// <summary>
    /// Phase 2 (P3): explicit branch attribution for a student who has no enrollment yet ("unassigned intake").
    /// Set only by authorized staff through the audited assign-branch workflow; branch-scoped staff see a student
    /// when they have an enrollment in one of the staff's branches OR this home branch is one of them.
    /// </summary>
    public Guid? HomeBranchId { get; private set; }

    private StudentProfile() { }

    public Result AssignHomeBranch(Guid branchId)
    {
        if (branchId == Guid.Empty)
            return Error.Validation("student.branch_required", "شعبه الزامی است");
        HomeBranchId = branchId;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public static Result<StudentProfile> Create(
        Guid tenantId,
        Guid personId,
        StudentStatus initialStatus = StudentStatus.Lead,
        MediaConsentScope mediaConsent = MediaConsentScope.None,
        string? schoolName = null,
        string? gradeLevel = null,
        MedicalInfo? medicalInfo = null,
        EmergencyContactInfo? emergencyContact = null,
        string? internalNotes = null)
    {
        if (personId == Guid.Empty)
            return Error.Validation("student.person_id_empty", "شناسه شخص الزامی است");

        var profile = new StudentProfile
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            Status = initialStatus,
            MediaConsent = mediaConsent,
            SchoolName = schoolName?.Trim(),
            GradeLevel = gradeLevel?.Trim(),
            Allergies = medicalInfo?.Allergies?.Trim(),
            SpecialNeeds = medicalInfo?.SpecialNeeds?.Trim(),
            EmergencyContactName = emergencyContact?.Name?.Trim(),
            EmergencyContactPhone = emergencyContact?.Phone?.Trim(),
            EmergencyContactRelationship = emergencyContact?.Relationship?.Trim(),
            InternalNotes = internalNotes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };

        return profile;
    }

    public Result TransitionStatus(StudentStatus targetStatus, string? reason = null)
    {
        if (Status == targetStatus)
            return Result.Success();

        // Validate allowed state transitions
        var isValid = (Status, targetStatus) switch
        {
            (StudentStatus.Lead, StudentStatus.Registered) => true,
            (StudentStatus.Lead, StudentStatus.Inactive) => true,
            (StudentStatus.Registered, StudentStatus.Active) => true,
            (StudentStatus.Registered, StudentStatus.Inactive) => true,
            (StudentStatus.Active, StudentStatus.Completed) => true,
            (StudentStatus.Active, StudentStatus.Inactive) => true,
            (StudentStatus.Completed, StudentStatus.Active) => true, // Renewal
            (StudentStatus.Completed, StudentStatus.Inactive) => true,
            (StudentStatus.Inactive, StudentStatus.Active) => true,  // Reactivation
            (StudentStatus.Inactive, StudentStatus.Archived) => true,
            (StudentStatus.Archived, StudentStatus.Active) => true,  // Un-archive
            _ => false
        };

        if (!isValid)
        {
            return Error.Conflict(
                "student.invalid_status_transition",
                $"امکان انتقال وضعیت از {Status} به {targetStatus} وجود ندارد.");
        }

        Status = targetStatus;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result UpdateMediaConsent(MediaConsentScope consentScope)
    {
        MediaConsent = consentScope;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result UpdateMedicalAndEmergency(
        MedicalInfo? medicalInfo,
        EmergencyContactInfo? emergencyContact,
        string? schoolName,
        string? gradeLevel,
        string? notes)
    {
        Allergies = medicalInfo?.Allergies?.Trim();
        SpecialNeeds = medicalInfo?.SpecialNeeds?.Trim();
        EmergencyContactName = emergencyContact?.Name?.Trim();
        EmergencyContactPhone = emergencyContact?.Phone?.Trim();
        EmergencyContactRelationship = emergencyContact?.Relationship?.Trim();
        SchoolName = schoolName?.Trim();
        GradeLevel = gradeLevel?.Trim();
        InternalNotes = notes?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
