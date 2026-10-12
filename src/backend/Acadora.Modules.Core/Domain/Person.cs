using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum PersonType
{
    Student = 1,
    Guardian = 2,
    Teacher = 3,
    Staff = 4
}

public sealed class Person : AggregateRoot<Guid>
{
    public string FirstName { get; private set; } = string.Empty;
    public string LastName { get; private set; } = string.Empty;
    public string FullName => $"{FirstName} {LastName}".Trim();
    public string? NationalCode { get; private set; }
    public PhoneNumber? MobilePhone { get; private set; }
    public string? Email { get; private set; }
    public DateTime? BirthDateUtc { get; private set; }
    public PersonType Type { get; private set; }
    public string? PhotoUrl { get; private set; }
    public string? Address { get; private set; }
    public string? EmergencyContact { get; private set; }
    public string? Notes { get; private set; }

    private Person() { }

    public static Result<Person> Create(
        Guid tenantId,
        string firstName,
        string lastName,
        PersonType type,
        PhoneNumber? mobilePhone = null,
        string? nationalCode = null,
        DateTime? birthDateUtc = null,
        string? email = null,
        string? address = null,
        string? emergencyContact = null,
        string? photoUrl = null)
    {
        if (string.IsNullOrWhiteSpace(firstName))
            return Error.Validation("person.firstname_empty", "نام الزامی است");
        if (string.IsNullOrWhiteSpace(lastName))
            return Error.Validation("person.lastname_empty", "نام خانوادگی الزامی است");

        var person = new Person
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            FirstName = firstName.Trim(),
            LastName = lastName.Trim(),
            Type = type,
            MobilePhone = mobilePhone,
            NationalCode = nationalCode?.Trim(),
            BirthDateUtc = birthDateUtc,
            Email = email?.Trim().ToLowerInvariant(),
            Address = address?.Trim(),
            EmergencyContact = emergencyContact?.Trim(),
            PhotoUrl = photoUrl?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };

        return person;
    }

    public Result Update(
        string firstName,
        string lastName,
        PhoneNumber? mobilePhone,
        string? nationalCode,
        DateTime? birthDateUtc,
        string? email,
        string? address,
        string? emergencyContact,
        string? photoUrl,
        DateTime? utcNow = null)
    {
        if (string.IsNullOrWhiteSpace(firstName))
            return Error.Validation("person.firstname_empty", "نام الزامی است");
        if (string.IsNullOrWhiteSpace(lastName))
            return Error.Validation("person.lastname_empty", "نام خانوادگی الزامی است");

        FirstName = firstName.Trim();
        LastName = lastName.Trim();
        MobilePhone = mobilePhone;
        NationalCode = string.IsNullOrWhiteSpace(nationalCode) ? null : nationalCode.Trim();
        BirthDateUtc = birthDateUtc;
        Email = string.IsNullOrWhiteSpace(email) ? null : email.Trim().ToLowerInvariant();
        Address = string.IsNullOrWhiteSpace(address) ? null : address.Trim();
        EmergencyContact = string.IsNullOrWhiteSpace(emergencyContact) ? null : emergencyContact.Trim();
        PhotoUrl = string.IsNullOrWhiteSpace(photoUrl) ? null : photoUrl.Trim();
        // Phase 7 (person directory): callers pass IClock time; the fallback keeps legacy callers compiling.
        UpdatedAtUtc = utcNow ?? DateTime.UtcNow;

        return Result.Success();
    }
}

public sealed class GuardianStudentLink : Entity<Guid>
{
    public Guid GuardianPersonId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public string Relationship { get; private set; } = "Parent";
    public bool IsPrimaryContact { get; private set; } = true;
    public bool CanPickup { get; private set; } = true;
    public bool HasFinancialAccess { get; private set; } = true;
    public bool HasEducationalAccess { get; private set; } = true;
    public bool IsEmergencyContact { get; private set; } = true;
    public bool CanConsentMedia { get; private set; } = true;
    public int PriorityOrder { get; private set; } = 1;
    public string? Notes { get; private set; }

    private GuardianStudentLink() { }

    public static GuardianStudentLink Create(
        Guid tenantId,
        Guid guardianPersonId,
        Guid studentPersonId,
        string relationship = "Parent",
        bool isPrimary = true,
        bool canPickup = true,
        bool financialAccess = true,
        bool educationalAccess = true,
        bool isEmergencyContact = true,
        bool canConsentMedia = true,
        int priorityOrder = 1,
        string? notes = null)
    {
        return new GuardianStudentLink
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            GuardianPersonId = guardianPersonId,
            StudentPersonId = studentPersonId,
            Relationship = relationship.Trim(),
            IsPrimaryContact = isPrimary,
            CanPickup = canPickup,
            HasFinancialAccess = financialAccess,
            HasEducationalAccess = educationalAccess,
            IsEmergencyContact = isEmergencyContact,
            CanConsentMedia = canConsentMedia,
            PriorityOrder = priorityOrder <= 0 ? 1 : priorityOrder,
            Notes = notes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdatePermissions(
        string relationship,
        bool isPrimaryContact,
        bool canPickup,
        bool hasFinancialAccess,
        bool hasEducationalAccess,
        bool isEmergencyContact,
        bool canConsentMedia,
        int priorityOrder = 1,
        string? notes = null)
    {
        Relationship = relationship.Trim();
        IsPrimaryContact = isPrimaryContact;
        CanPickup = canPickup;
        HasFinancialAccess = hasFinancialAccess;
        HasEducationalAccess = hasEducationalAccess;
        IsEmergencyContact = isEmergencyContact;
        CanConsentMedia = canConsentMedia;
        PriorityOrder = priorityOrder <= 0 ? 1 : priorityOrder;
        Notes = notes?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class AppUser : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public string Username { get; private set; } = string.Empty;
    public string? Email { get; private set; }
    public string PasswordHash { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;
    public DateTime? LastLoginAtUtc { get; private set; }

    private readonly List<Guid> _roleIds = new();
    public IReadOnlyCollection<Guid> RoleIds => _roleIds.AsReadOnly();

    private readonly List<Guid> _assignedBranchIds = new();
    public IReadOnlyCollection<Guid> AssignedBranchIds => _assignedBranchIds.AsReadOnly();

    private AppUser() { }

    public static Result<AppUser> Create(
        Guid tenantId,
        Guid personId,
        string username,
        string passwordHash,
        string? email = null,
        IEnumerable<Guid>? roleIds = null,
        IEnumerable<Guid>? assignedBranchIds = null)
    {
        if (string.IsNullOrWhiteSpace(username))
            return Error.Validation("user.username_empty", "نام کاربری الزامی است");
        if (string.IsNullOrWhiteSpace(passwordHash))
            return Error.Validation("user.password_empty", "رمز عبور الزامی است");

        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            Username = username.Trim().ToLowerInvariant(),
            Email = email?.Trim().ToLowerInvariant(),
            PasswordHash = passwordHash,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };

        if (roleIds != null)
        {
            user._roleIds.AddRange(roleIds);
        }

        if (assignedBranchIds != null)
        {
            user._assignedBranchIds.AddRange(assignedBranchIds);
        }

        return user;
    }

    public void SetPassword(string newPasswordHash)
    {
        PasswordHash = newPasswordHash;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void AssignRoles(IEnumerable<Guid> roleIds)
    {
        _roleIds.Clear();
        _roleIds.AddRange(roleIds.Distinct());
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void AssignBranches(IEnumerable<Guid> branchIds)
    {
        _assignedBranchIds.Clear();
        _assignedBranchIds.AddRange(branchIds.Distinct());
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void RecordLogin(DateTime utcNow)
    {
        LastLoginAtUtc = utcNow;
    }
}
