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

    private Person() { }

    public static Result<Person> Create(
        Guid tenantId,
        string firstName,
        string lastName,
        PersonType type,
        PhoneNumber? mobilePhone = null,
        string? nationalCode = null,
        DateTime? birthDateUtc = null)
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
            CreatedAtUtc = DateTime.UtcNow
        };

        return person;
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

    private GuardianStudentLink() { }

    public static GuardianStudentLink Create(
        Guid tenantId,
        Guid guardianPersonId,
        Guid studentPersonId,
        string relationship = "Parent",
        bool isPrimary = true,
        bool canPickup = true,
        bool financialAccess = true)
    {
        return new GuardianStudentLink
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            GuardianPersonId = guardianPersonId,
            StudentPersonId = studentPersonId,
            Relationship = relationship,
            IsPrimaryContact = isPrimary,
            CanPickup = canPickup,
            HasFinancialAccess = financialAccess,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class AppUser : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public string Username { get; private set; } = string.Empty;
    public string PasswordHash { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;
    public DateTime? LastLoginAtUtc { get; private set; }

    private readonly List<string> _capabilities = new();
    public IReadOnlyCollection<string> Capabilities => _capabilities.AsReadOnly();

    private AppUser() { }

    public static Result<AppUser> Create(
        Guid tenantId,
        Guid personId,
        string username,
        string passwordHash,
        IEnumerable<string>? capabilities = null)
    {
        if (string.IsNullOrWhiteSpace(username))
            return Error.Validation("user.username_empty", "نام کاربری الزامی است");

        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            Username = username.Trim().ToLowerInvariant(),
            PasswordHash = passwordHash,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };

        if (capabilities != null)
        {
            user._capabilities.AddRange(capabilities);
        }

        return user;
    }

    public void AddCapability(string capability)
    {
        if (!_capabilities.Contains(capability))
            _capabilities.Add(capability);
    }
}
