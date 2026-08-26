using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum FormFieldType
{
    Text = 1,
    TextArea = 2,
    Number = 3,
    JalaliDate = 4,
    Select = 5,
    MultiSelect = 6,
    Checkbox = 7,
    FileAttachment = 8,
    Signature = 9,
    NationalId = 10,
    PhoneNumber = 11,
    Iban = 12,
    SectionHeader = 13
}

public enum FormSubmissionStatus
{
    Draft = 1,
    Submitted = 2,
    InReview = 3,
    Approved = 4,
    Rejected = 5
}

public sealed class FormFieldDefinition
{
    public string Key { get; set; } = string.Empty;
    public string LabelFa { get; set; } = string.Empty;
    public string LabelEn { get; set; } = string.Empty;
    public FormFieldType FieldType { get; set; } = FormFieldType.Text;
    public bool IsRequired { get; set; } = false;
    public int? MinLength { get; set; }
    public int? MaxLength { get; set; }
    public double? MinValue { get; set; }
    public double? MaxValue { get; set; }
    public string? RegexPattern { get; set; }
    public List<string> Options { get; set; } = new();
    public string? ShowIfCondition { get; set; } // Example: "reason == 'other'"
}

public sealed class FormTemplate : AggregateRoot<Guid>
{
    public string Key { get; private set; } = string.Empty;
    public int Version { get; private set; } = 1;
    public string TitleFa { get; private set; } = string.Empty;
    public string TitleEn { get; private set; } = string.Empty;
    public string? DescriptionFa { get; private set; }
    public string? DescriptionEn { get; private set; }
    public string? WorkflowKey { get; private set; }
    public bool IsActive { get; private set; } = true;
    public bool RequiresSignature { get; private set; } = false;

    private readonly List<FormFieldDefinition> _fields = new();
    public IReadOnlyCollection<FormFieldDefinition> Fields => _fields.AsReadOnly();

    private FormTemplate() { }

    public static Result<FormTemplate> Create(
        Guid tenantId,
        string key,
        string titleFa,
        string titleEn,
        string? descriptionFa = null,
        string? descriptionEn = null,
        string? workflowKey = null,
        bool requiresSignature = false)
    {
        if (string.IsNullOrWhiteSpace(key))
            return Error.Validation("form_template.key_empty", "کلید شناسه قالب فرم الزامی است");
        if (string.IsNullOrWhiteSpace(titleFa))
            return Error.Validation("form_template.title_empty", "عنوان فارسی فرم الزامی است");

        return new FormTemplate
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Key = key.Trim().ToLowerInvariant(),
            Version = 1,
            TitleFa = titleFa.Trim(),
            TitleEn = titleEn?.Trim() ?? string.Empty,
            DescriptionFa = descriptionFa?.Trim(),
            DescriptionEn = descriptionEn?.Trim(),
            WorkflowKey = workflowKey?.Trim(),
            RequiresSignature = requiresSignature,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void AddField(FormFieldDefinition field)
    {
        _fields.Add(field);
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public FormTemplate CreateNewVersion(string titleFa, string? descriptionFa)
    {
        var newVersion = new FormTemplate
        {
            Id = Guid.NewGuid(),
            TenantId = TenantId,
            Key = Key,
            Version = Version + 1,
            TitleFa = titleFa.Trim(),
            TitleEn = TitleEn,
            DescriptionFa = descriptionFa?.Trim() ?? DescriptionFa,
            DescriptionEn = DescriptionEn,
            WorkflowKey = WorkflowKey,
            RequiresSignature = RequiresSignature,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };

        foreach (var field in _fields)
        {
            newVersion.AddField(field);
        }

        return newVersion;
    }

    public void Deactivate()
    {
        IsActive = false;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class FormSubmission : AggregateRoot<Guid>
{
    public Guid FormTemplateId { get; private set; }
    public string TemplateKey { get; private set; } = string.Empty;
    public int TemplateVersion { get; private set; }
    public Guid SubmitterPersonId { get; private set; }
    public string AnswersJson { get; private set; } = "{}";
    public FormSubmissionStatus Status { get; private set; } = FormSubmissionStatus.Draft;
    public string? DocumentHash { get; private set; }
    public DateTime? SubmittedAtUtc { get; private set; }

    public DocumentSignature? Signature { get; private set; }

    private FormSubmission() { }

    public static Result<FormSubmission> Create(
        Guid tenantId,
        Guid formTemplateId,
        string templateKey,
        int templateVersion,
        Guid submitterPersonId,
        string answersJson)
    {
        return new FormSubmission
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            FormTemplateId = formTemplateId,
            TemplateKey = templateKey,
            TemplateVersion = templateVersion,
            SubmitterPersonId = submitterPersonId,
            AnswersJson = string.IsNullOrWhiteSpace(answersJson) ? "{}" : answersJson.Trim(),
            Status = FormSubmissionStatus.Draft,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Submit(string calculatedDocumentHash)
    {
        if (Status != FormSubmissionStatus.Draft)
            return Error.Conflict("submission.not_draft", "این فرم قبلاً ثبت و ارسال شده است");

        Status = FormSubmissionStatus.Submitted;
        DocumentHash = calculatedDocumentHash;
        SubmittedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result AttachSignature(DocumentSignature signature)
    {
        Signature = signature;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public void UpdateStatus(FormSubmissionStatus newStatus)
    {
        Status = newStatus;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class DocumentSignature : Entity<Guid>
{
    public Guid SubmissionId { get; private set; }
    public Guid SignerPersonId { get; private set; }
    public string SignatureImageBase64 { get; private set; } = string.Empty;
    public string DocumentHash { get; private set; } = string.Empty;
    public string? IpAddress { get; private set; }
    public string? UserAgent { get; private set; }
    public DateTime SignedAtUtc { get; private set; }

    internal DocumentSignature() { }

    public DocumentSignature(
        Guid tenantId,
        Guid submissionId,
        Guid signerPersonId,
        string signatureImageBase64,
        string documentHash,
        string? ipAddress = null,
        string? userAgent = null)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        SubmissionId = submissionId;
        SignerPersonId = signerPersonId;
        SignatureImageBase64 = signatureImageBase64;
        DocumentHash = documentHash;
        IpAddress = ipAddress;
        UserAgent = userAgent;
        SignedAtUtc = DateTime.UtcNow;
        CreatedAtUtc = DateTime.UtcNow;
    }
}
