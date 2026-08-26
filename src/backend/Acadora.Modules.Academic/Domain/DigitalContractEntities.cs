using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed class DigitalEnrollmentContract : AggregateRoot<Guid>
{
    public Guid StudentId { get; private set; }
    public Guid CourseId { get; private set; }
    public string ContractTrackingCode { get; private set; } = string.Empty;
    public string TermsAndConditionsText { get; private set; } = string.Empty;
    public string? ParentSignatureBase64 { get; private set; }
    public string? ParentNationalCode { get; private set; }
    public bool IsSigned { get; private set; } = false;
    public DateTime? SignedAtUtc { get; private set; }

    private DigitalEnrollmentContract() { }

    public static DigitalEnrollmentContract Create(
        Guid tenantId,
        Guid studentId,
        Guid courseId,
        string termsAndConditionsText,
        string? trackingCode = null)
    {
        var code = string.IsNullOrWhiteSpace(trackingCode)
            ? $"CTR-1405-{Guid.NewGuid().ToString("N")[..6].ToUpperInvariant()}"
            : trackingCode.Trim();

        return new DigitalEnrollmentContract
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentId = studentId,
            CourseId = courseId,
            ContractTrackingCode = code,
            TermsAndConditionsText = termsAndConditionsText.Trim(),
            IsSigned = false,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result SignContract(string parentSignatureBase64, string parentNationalCode)
    {
        if (string.IsNullOrWhiteSpace(parentSignatureBase64))
        {
            return Error.Validation("contract.signature_required", "امضای دیجیتال والد الزامی است");
        }

        if (string.IsNullOrWhiteSpace(parentNationalCode))
        {
            return Error.Validation("contract.national_code_required", "کد ملی والد امضاکننده الزامی است");
        }

        ParentSignatureBase64 = parentSignatureBase64.Trim();
        ParentNationalCode = parentNationalCode.Trim();
        IsSigned = true;
        SignedAtUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }
}
