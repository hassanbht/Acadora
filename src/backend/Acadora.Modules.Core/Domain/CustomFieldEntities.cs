using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum CustomFieldDataType
{
    Text = 1,
    TextArea = 2,
    Number = 3,
    Boolean = 4,
    Date = 5,
    Select = 6,
    MultiSelect = 7,
    File = 8
}

public sealed class CustomFieldDefinition : AggregateRoot<Guid>
{
    public string EntityType { get; private set; } = string.Empty; // "Student", "Guardian", "Course", "Enrollment", "Teacher"
    public string FieldKey { get; private set; } = string.Empty;
    public string LabelFa { get; private set; } = string.Empty;
    public string? LabelEn { get; private set; }
    public CustomFieldDataType DataType { get; private set; } = CustomFieldDataType.Text;
    public bool IsRequired { get; private set; } = false;
    public string? OptionsJson { get; private set; } // JSON array of string options for Select / MultiSelect
    public string? DefaultValue { get; private set; }
    public int DisplayOrder { get; private set; } = 0;
    public bool IsActive { get; private set; } = true;

    private CustomFieldDefinition() { }

    public static Result<CustomFieldDefinition> Create(
        Guid tenantId,
        string entityType,
        string fieldKey,
        string labelFa,
        string? labelEn = null,
        CustomFieldDataType dataType = CustomFieldDataType.Text,
        bool isRequired = false,
        string? optionsJson = null,
        string? defaultValue = null,
        int displayOrder = 0,
        bool isActive = true)
    {
        if (string.IsNullOrWhiteSpace(entityType))
            return Error.Validation("custom_field.entity_type_required", "نوع موجودیت فیلد سفارشی الزامی است");
        if (string.IsNullOrWhiteSpace(fieldKey))
            return Error.Validation("custom_field.key_required", "شناسه یکتای فیلد الزامی است");
        if (string.IsNullOrWhiteSpace(labelFa))
            return Error.Validation("custom_field.label_required", "عنوان فارسی فیلد سفارشی الزامی است");

        return new CustomFieldDefinition
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            EntityType = entityType.Trim(),
            FieldKey = fieldKey.Trim().ToLowerInvariant(),
            LabelFa = labelFa.Trim(),
            LabelEn = labelEn?.Trim(),
            DataType = dataType,
            IsRequired = isRequired,
            OptionsJson = string.IsNullOrWhiteSpace(optionsJson) ? null : optionsJson.Trim(),
            DefaultValue = defaultValue?.Trim(),
            DisplayOrder = displayOrder,
            IsActive = isActive,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Update(
        string labelFa,
        string? labelEn,
        bool isRequired,
        string? optionsJson,
        string? defaultValue,
        int displayOrder,
        bool isActive)
    {
        if (string.IsNullOrWhiteSpace(labelFa))
            return Error.Validation("custom_field.label_required", "عنوان فارسی فیلد سفارشی الزامی است");

        LabelFa = labelFa.Trim();
        LabelEn = labelEn?.Trim();
        IsRequired = isRequired;
        OptionsJson = string.IsNullOrWhiteSpace(optionsJson) ? null : optionsJson.Trim();
        DefaultValue = defaultValue?.Trim();
        DisplayOrder = displayOrder;
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}

public sealed class CustomFieldValue : Entity<Guid>
{
    public Guid DefinitionId { get; private set; }
    public Guid EntityId { get; private set; } // e.g. Student PersonId or CourseId
    public string ValueText { get; private set; } = string.Empty;

    private CustomFieldValue() { }

    public static Result<CustomFieldValue> Create(
        Guid tenantId,
        Guid definitionId,
        Guid entityId,
        string valueText)
    {
        if (definitionId == Guid.Empty)
            return Error.Validation("custom_value.definition_required", "شناسه تعریف فیلد الزامی است");
        if (entityId == Guid.Empty)
            return Error.Validation("custom_value.entity_required", "شناسه موجودیت الزامی است");

        return new CustomFieldValue
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            DefinitionId = definitionId,
            EntityId = entityId,
            ValueText = valueText?.Trim() ?? string.Empty,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void SetValue(string valueText)
    {
        ValueText = valueText?.Trim() ?? string.Empty;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
