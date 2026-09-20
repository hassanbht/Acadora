using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum LeadSource
{
    Instagram = 1,
    Website = 2,
    Referral = 3,
    WalkIn = 4,
    Phone = 5,
    Advertisement = 6,
    Other = 7
}

public enum LeadPipelineStage
{
    New = 1,
    Contacted = 2,
    Interested = 3,
    Consultation = 4,
    PlacementScheduled = 5,
    OfferMade = 6,
    Converted = 7,
    Lost = 8
}

public enum LeadLostReason
{
    Price = 1,
    Schedule = 2,
    NoCapacity = 3,
    Competitor = 4,
    NoResponse = 5,
    Other = 6
}

public enum LeadActivityType
{
    PhoneCall = 1,
    Message = 2,
    InPersonMeeting = 3,
    Note = 4,
    PlacementBooking = 5
}

public sealed class Lead : AggregateRoot<Guid>
{
    public string FullName { get; private set; } = string.Empty;
    public PhoneNumber Mobile { get; private set; } = null!;
    public string? Email { get; private set; }
    public LeadSource Source { get; private set; } = LeadSource.Instagram;
    public LeadPipelineStage Stage { get; private set; } = LeadPipelineStage.New;
    public LeadLostReason? LostReason { get; private set; }
    public string? LostNotes { get; private set; }
    public Guid? InterestedCourseId { get; private set; }
    public Guid? InterestedBranchId { get; private set; }
    public Guid? AssignedStaffPersonId { get; private set; }
    public Guid? ConvertedStudentPersonId { get; private set; }
    public DateTime? ConvertedAtUtc { get; private set; }
    public DateTime? NextFollowUpAtUtc { get; private set; }

    private readonly List<LeadActivity> _activities = new();
    public IReadOnlyCollection<LeadActivity> Activities => _activities.OrderByDescending(a => a.ActivityDateUtc).ToList().AsReadOnly();

    private Lead() { }

    public static Result<Lead> Create(
        Guid tenantId,
        string fullName,
        PhoneNumber mobile,
        LeadSource source = LeadSource.Instagram,
        Guid? interestedCourseId = null,
        Guid? interestedBranchId = null,
        Guid? assignedStaffPersonId = null,
        string? email = null)
    {
        if (string.IsNullOrWhiteSpace(fullName))
            return Error.Validation("lead.fullname_empty", "نام و نام خانوادگی متقاضی الزامی است");

        return new Lead
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            FullName = fullName.Trim(),
            Mobile = mobile,
            Email = email?.Trim().ToLowerInvariant(),
            Source = source,
            Stage = LeadPipelineStage.New,
            InterestedCourseId = interestedCourseId,
            InterestedBranchId = interestedBranchId,
            AssignedStaffPersonId = assignedStaffPersonId,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateStage(LeadPipelineStage newStage, LeadLostReason? lostReason = null, string? lostNotes = null)
    {
        Stage = newStage;
        if (newStage == LeadPipelineStage.Lost)
        {
            LostReason = lostReason ?? LeadLostReason.Other;
            LostNotes = lostNotes?.Trim();
        }
        else
        {
            LostReason = null;
            LostNotes = null;
        }
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void UpdateDetails(
        string fullName,
        PhoneNumber mobile,
        LeadSource source,
        Guid? interestedCourseId = null,
        Guid? interestedBranchId = null,
        Guid? assignedStaffPersonId = null,
        string? email = null)
    {
        if (!string.IsNullOrWhiteSpace(fullName))
            FullName = fullName.Trim();
        Mobile = mobile;
        Source = source;
        if (interestedCourseId.HasValue)
            InterestedCourseId = interestedCourseId;
        if (interestedBranchId.HasValue)
            InterestedBranchId = interestedBranchId;
        if (assignedStaffPersonId.HasValue)
            AssignedStaffPersonId = assignedStaffPersonId;
        if (email != null)
            Email = email.Trim().ToLowerInvariant();
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void AssignStaff(Guid staffPersonId)
    {
        AssignedStaffPersonId = staffPersonId;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void AddActivity(LeadActivityType type, string notes, Guid performedByStaffPersonId, DateTime? nextFollowUpAtUtc = null)
    {
        var activity = new LeadActivity(TenantId, Id, type, notes, performedByStaffPersonId, nextFollowUpAtUtc);
        _activities.Add(activity);
        if (nextFollowUpAtUtc.HasValue)
        {
            NextFollowUpAtUtc = nextFollowUpAtUtc.Value;
        }
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public Result MarkConverted(Guid studentPersonId)
    {
        if (Stage == LeadPipelineStage.Converted)
            return Error.Conflict("lead.already_converted", "این سرنخ قبلاً به هنرجو تبدیل شده است");

        Stage = LeadPipelineStage.Converted;
        ConvertedStudentPersonId = studentPersonId;
        ConvertedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed class LeadActivity : Entity<Guid>
{
    public Guid LeadId { get; private set; }
    public LeadActivityType ActivityType { get; private set; }
    public string Notes { get; private set; } = string.Empty;
    public Guid PerformedByStaffPersonId { get; private set; }
    public DateTime? NextFollowUpAtUtc { get; private set; }
    public DateTime ActivityDateUtc { get; private set; }

    internal LeadActivity() { }

    public LeadActivity(
        Guid tenantId,
        Guid leadId,
        LeadActivityType type,
        string notes,
        Guid performedByStaffPersonId,
        DateTime? nextFollowUpAtUtc = null)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        LeadId = leadId;
        ActivityType = type;
        Notes = notes?.Trim() ?? string.Empty;
        PerformedByStaffPersonId = performedByStaffPersonId;
        NextFollowUpAtUtc = nextFollowUpAtUtc;
        ActivityDateUtc = DateTime.UtcNow;
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed record LeadConversionResult(Person Person, StudentProfile StudentProfile);

public sealed class LeadService
{
    public Result<LeadConversionResult> ConvertLeadToStudent(
        Lead lead,
        string nationalId,
        DateTime? birthDateUtc = null,
        string? emergencyContactName = null,
        PhoneNumber? emergencyContactPhone = null)
    {
        if (lead.Stage == LeadPipelineStage.Converted)
            return Error.Conflict("lead.already_converted", "این سرنخ قبلاً تبدیل شده است");

        var parts = lead.FullName.Trim().Split(' ', 2, StringSplitOptions.RemoveEmptyEntries);
        var firstName = parts.Length > 0 ? parts[0] : "نام";
        var lastName = parts.Length > 1 ? parts[1] : "خانوادگی";

        var person = Person.Create(
            lead.TenantId,
            firstName,
            lastName,
            PersonType.Student,
            lead.Mobile,
            nationalCode: nationalId,
            birthDateUtc: birthDateUtc,
            email: lead.Email).Value;

        EmergencyContactInfo? emergencyInfo = !string.IsNullOrWhiteSpace(emergencyContactName)
            ? new EmergencyContactInfo(emergencyContactName, "Guardian", emergencyContactPhone?.Value ?? lead.Mobile.Value)
            : null;

        var studentProfile = StudentProfile.Create(
            lead.TenantId,
            person.Id,
            initialStatus: StudentStatus.Registered,
            emergencyContact: emergencyInfo).Value;

        lead.MarkConverted(studentProfile.Id);

        return new LeadConversionResult(person, studentProfile);
    }
}
