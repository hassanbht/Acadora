using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum RegistrationFieldType
{
    Text = 1,
    TextArea = 2,
    Number = 3,
    Select = 4,
    MultiSelect = 5,
    Checkbox = 6,
    JalaliDate = 7,
    File = 8,
    Signature = 9
}

public enum RegistrationApplicationStatus
{
    Draft = 1,
    PendingReview = 2,
    PlacementRequired = 3,
    Approved = 4,
    Rejected = 5,
    Cancelled = 6
}

public sealed class RegistrationFieldDefinition : AggregateRoot<Guid>
{
    public string FieldKey { get; private set; } = string.Empty;
    public string SectionKey { get; private set; } = "student_basic";
    public RegistrationFieldType FieldType { get; private set; } = RegistrationFieldType.Text;
    public string LabelFa { get; private set; } = string.Empty;
    public string? LabelEn { get; private set; }
    public string? PlaceholderFa { get; private set; }
    public bool IsStandard { get; private set; } = false;
    public bool IsEnabled { get; private set; } = true;
    public bool IsRequired { get; private set; } = false;
    public int SortOrder { get; private set; } = 0;
    public string OptionsJson { get; private set; } = "[]";
    public string ValidationRulesJson { get; private set; } = "{}";
    public string VisibilityConditionJson { get; private set; } = "{}";

    private RegistrationFieldDefinition() { }

    public static Result<RegistrationFieldDefinition> Create(
        Guid tenantId,
        string fieldKey,
        string sectionKey,
        RegistrationFieldType fieldType,
        string labelFa,
        string? labelEn = null,
        string? placeholderFa = null,
        bool isStandard = false,
        bool isEnabled = true,
        bool isRequired = false,
        int sortOrder = 0,
        string? optionsJson = null,
        string? validationRulesJson = null,
        string? visibilityConditionJson = null)
    {
        if (string.IsNullOrWhiteSpace(fieldKey))
            return Error.Validation("registration_field.key_empty", "کلید شناسه فیلد الزامی است");
        if (string.IsNullOrWhiteSpace(labelFa))
            return Error.Validation("registration_field.label_empty", "برچسب فارسی فیلد الزامی است");

        return new RegistrationFieldDefinition
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            FieldKey = fieldKey.Trim().ToLowerInvariant(),
            SectionKey = string.IsNullOrWhiteSpace(sectionKey) ? "student_basic" : sectionKey.Trim().ToLowerInvariant(),
            FieldType = fieldType,
            LabelFa = labelFa.Trim(),
            LabelEn = labelEn?.Trim(),
            PlaceholderFa = placeholderFa?.Trim(),
            IsStandard = isStandard,
            IsEnabled = isEnabled,
            IsRequired = isRequired,
            SortOrder = sortOrder,
            OptionsJson = optionsJson ?? "[]",
            ValidationRulesJson = validationRulesJson ?? "{}",
            VisibilityConditionJson = visibilityConditionJson ?? "{}",
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateConfiguration(
        bool isEnabled,
        bool isRequired,
        int sortOrder,
        string? labelFa = null,
        string? placeholderFa = null,
        string? optionsJson = null,
        string? validationRulesJson = null)
    {
        IsEnabled = isEnabled;
        IsRequired = isRequired;
        SortOrder = sortOrder;
        if (!string.IsNullOrWhiteSpace(labelFa))
            LabelFa = labelFa.Trim();
        if (placeholderFa is not null)
            PlaceholderFa = placeholderFa.Trim();
        if (optionsJson is not null)
            OptionsJson = optionsJson;
        if (validationRulesJson is not null)
            ValidationRulesJson = validationRulesJson;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class RegistrationApplication : AggregateRoot<Guid>
{
    public string ApplicationNumber { get; private set; } = string.Empty;
    public Guid? StudentPersonId { get; private set; }
    public Guid? BranchId { get; private set; }
    public Guid? CourseId { get; private set; }
    public Guid? ClassGroupId { get; private set; }
    public RegistrationApplicationStatus Status { get; private set; } = RegistrationApplicationStatus.Draft;
    public string CustomValuesJson { get; private set; } = "{}";
    public Money TotalAmount { get; private set; } = Money.Zero;
    public Money DiscountAmount { get; private set; } = Money.Zero;
    public Money FinalAmount { get; private set; } = Money.Zero;
    public Guid? InvoiceId { get; private set; }
    public string? SignatureHash { get; private set; }
    public string? Notes { get; private set; }
    public DateTime? SubmittedAtUtc { get; private set; }
    public Guid? ReviewedBy { get; private set; }
    public DateTime? ReviewedAtUtc { get; private set; }

    private RegistrationApplication() { }

    public static Result<RegistrationApplication> Create(
        Guid tenantId,
        string applicationNumber,
        Guid? studentPersonId,
        Guid? branchId,
        Guid? courseId,
        Guid? classGroupId,
        string customValuesJson,
        Money totalAmount,
        Money discountAmount,
        string? signatureHash = null,
        string? notes = null)
    {
        if (string.IsNullOrWhiteSpace(applicationNumber))
            return Error.Validation("registration_app.number_empty", "شماره درخواست الزامی است");

        var final = totalAmount - discountAmount;
        if (final.Rials < 0) final = Money.Zero;

        return new RegistrationApplication
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ApplicationNumber = applicationNumber.Trim(),
            StudentPersonId = studentPersonId,
            BranchId = branchId,
            CourseId = courseId,
            ClassGroupId = classGroupId,
            Status = RegistrationApplicationStatus.PendingReview,
            CustomValuesJson = customValuesJson ?? "{}",
            TotalAmount = totalAmount,
            DiscountAmount = discountAmount,
            FinalAmount = final,
            SignatureHash = signatureHash,
            Notes = notes,
            SubmittedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void Approve(Guid reviewerId, Guid? invoiceId = null)
    {
        Status = RegistrationApplicationStatus.Approved;
        ReviewedBy = reviewerId;
        ReviewedAtUtc = DateTime.UtcNow;
        InvoiceId = invoiceId;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Reject(Guid reviewerId, string reason)
    {
        Status = RegistrationApplicationStatus.Rejected;
        ReviewedBy = reviewerId;
        ReviewedAtUtc = DateTime.UtcNow;
        Notes = string.IsNullOrWhiteSpace(Notes) ? reason : $"{Notes} | دلیل رد: {reason}";
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
