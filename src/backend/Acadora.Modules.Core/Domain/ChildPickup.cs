using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class PickupAuthorization : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public string AuthorizedPersonName { get; private set; } = string.Empty;
    public string Relationship { get; private set; } = "Other";
    public PhoneNumber? PhoneNumber { get; private set; }
    public string? NationalCode { get; private set; }
    public string? PhotoUrl { get; private set; }
    public bool IsActive { get; private set; } = true;
    public DateTime? ValidFromUtc { get; private set; }
    public DateTime? ValidUntilUtc { get; private set; }
    public string? Notes { get; private set; }

    private PickupAuthorization() { }

    public static Result<PickupAuthorization> Create(
        Guid tenantId,
        Guid studentPersonId,
        string authorizedPersonName,
        string relationship,
        PhoneNumber? phone = null,
        string? nationalCode = null,
        string? photoUrl = null,
        DateTime? validFromUtc = null,
        DateTime? validUntilUtc = null,
        string? notes = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("pickup.student_id_empty", "شناسه هنرجو الزامی است");
        if (string.IsNullOrWhiteSpace(authorizedPersonName))
            return Error.Validation("pickup.person_name_empty", "نام فرد مجاز الزامی است");

        if (validFromUtc.HasValue && validUntilUtc.HasValue && validUntilUtc < validFromUtc)
            return Error.Validation("pickup.invalid_date_range", "تاریخ پایان اعتبار باید بعد از تاریخ شروع باشد");

        var auth = new PickupAuthorization
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            AuthorizedPersonName = authorizedPersonName.Trim(),
            Relationship = string.IsNullOrWhiteSpace(relationship) ? "Other" : relationship.Trim(),
            PhoneNumber = phone,
            NationalCode = nationalCode?.Trim(),
            PhotoUrl = photoUrl?.Trim(),
            IsActive = true,
            ValidFromUtc = validFromUtc,
            ValidUntilUtc = validUntilUtc,
            Notes = notes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };

        return auth;
    }

    public bool IsValidForPickup(DateTime atUtc)
    {
        if (!IsActive) return false;
        if (ValidFromUtc.HasValue && atUtc < ValidFromUtc.Value) return false;
        if (ValidUntilUtc.HasValue && atUtc > ValidUntilUtc.Value) return false;
        return true;
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class ChildPickupLog : Entity<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid? PickupAuthorizationId { get; private set; }
    public string PickedUpByPersonName { get; private set; } = string.Empty;
    public Guid VerifiedByStaffUserId { get; private set; }
    public DateTime PickedUpAtUtc { get; private set; }
    public string? Notes { get; private set; }

    internal ChildPickupLog() { }

    public static Result<ChildPickupLog> Create(
        Guid tenantId,
        Guid studentPersonId,
        string pickedUpByName,
        Guid verifiedByStaffUserId,
        Guid? pickupAuthorizationId = null,
        DateTime? pickedUpAtUtc = null,
        string? notes = null)
    {
        if (studentPersonId == Guid.Empty)
            return Error.Validation("pickup_log.student_id_empty", "شناسه هنرجو الزامی است");
        if (string.IsNullOrWhiteSpace(pickedUpByName))
            return Error.Validation("pickup_log.person_name_empty", "نام تحویل‌گیرنده الزامی است");

        return new ChildPickupLog
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            PickupAuthorizationId = pickupAuthorizationId,
            PickedUpByPersonName = pickedUpByName.Trim(),
            VerifiedByStaffUserId = verifiedByStaffUserId,
            PickedUpAtUtc = pickedUpAtUtc ?? DateTime.UtcNow,
            Notes = notes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
