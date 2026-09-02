using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

/// <summary>
/// Represents an educational department (e.g., Design, Photography, Calligraphy, Children, Digital Arts, Konkur).
/// Defined in Module 03 of Data & Form Specification.
/// </summary>
public sealed class Department : AggregateRoot<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string? Code { get; private set; }
    public string? Description { get; private set; }
    public Guid? ManagerPersonId { get; private set; }
    public bool IsActive { get; private set; } = true;

    private Department() { }

    public static Result<Department> Create(
        Guid tenantId,
        string name,
        string? code = null,
        string? description = null,
        Guid? managerPersonId = null,
        bool isActive = true)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("department.name_empty", "نام دپارتمان الزامی است");

        if (name.Trim().Length < 2 || name.Trim().Length > 150)
            return Error.Validation("department.name_invalid_length", "نام دپارتمان باید بین ۲ تا ۱۵۰ کاراکتر باشد");

        return new Department
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Name = name.Trim(),
            Code = string.IsNullOrWhiteSpace(code) ? null : code.Trim().ToUpperInvariant(),
            Description = string.IsNullOrWhiteSpace(description) ? null : description.Trim(),
            ManagerPersonId = managerPersonId == Guid.Empty ? null : managerPersonId,
            IsActive = isActive,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string name,
        string? code = null,
        string? description = null,
        Guid? managerPersonId = null,
        bool? isActive = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("department.name_empty", "نام دپارتمان الزامی است");

        if (name.Trim().Length < 2 || name.Trim().Length > 150)
            return Error.Validation("department.name_invalid_length", "نام دپارتمان باید بین ۲ تا ۱۵۰ کاراکتر باشد");

        Name = name.Trim();
        Code = string.IsNullOrWhiteSpace(code) ? null : code.Trim().ToUpperInvariant();
        Description = string.IsNullOrWhiteSpace(description) ? null : description.Trim();
        ManagerPersonId = managerPersonId == Guid.Empty ? null : managerPersonId;
        if (isActive.HasValue)
        {
            IsActive = isActive.Value;
        }
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
