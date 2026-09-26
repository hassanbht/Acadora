using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

/// <summary>Phase 4: lifecycle of a registration contract (legacy rows keep <see cref="None"/> and use IsSigned).</summary>
public enum ContractStatus
{
    None = 0,
    PendingSignature = 1,
    Signed = 2,
    Declined = 3,
    Cancelled = 4
}

public sealed class DigitalEnrollmentContract : AggregateRoot<Guid>
{
    public Guid StudentId { get; private set; }
    public Guid CourseId { get; private set; }
    public string ContractTrackingCode { get; private set; } = string.Empty;
    public string TermsAndConditionsText { get; private set; } = string.Empty;
    
    // --- Section 1: Student Personal Info ---
    public string StudentFullName { get; private set; } = string.Empty;
    public string FatherName { get; private set; } = string.Empty;
    public string StudentNationalCode { get; private set; } = string.Empty;
    public string StudentBirthDateJalali { get; private set; } = string.Empty;

    // --- Section 2: Contact & Address ---
    public string HomeAddress { get; private set; } = string.Empty;
    public string LandlinePhone { get; private set; } = string.Empty;
    public string MobilePhone { get; private set; } = string.Empty;

    // --- Section 3 & 4: Referral & Motivation ---
    public string ReferralSources { get; private set; } = string.Empty;
    public string Motivation { get; private set; } = string.Empty;

    // --- Section 5 & 6: Health & Living Situation ---
    public string HealthAndAllergies { get; private set; } = string.Empty;
    public string LivingSituation { get; private set; } = string.Empty;
    public string LivingSituationDetails { get; private set; } = string.Empty;

    // --- Section 7, 8 & 9: Terms, Parental Consent & Conduct ---
    public bool RulesAccepted { get; private set; } = true;
    public bool ConductAccepted { get; private set; } = true;
    public string ParentName { get; private set; } = string.Empty;
    public string? ParentNationalCode { get; private set; }
    public string? ParentSignatureBase64 { get; private set; }
    public string? StudentSignatureBase64 { get; private set; }
    public string? StaffSignatureBase64 { get; private set; }

    // --- Section 10: Course & Class Schedule Info ---
    public string ClassName { get; private set; } = string.Empty;
    public string TeacherName { get; private set; } = string.Empty;
    public string ScheduleDays { get; private set; } = string.Empty;
    public string ScheduleHours { get; private set; } = string.Empty;

    // --- Section 11: Tuition & Financial Settlement ---
    public long TuitionFeeRials { get; private set; }
    public long DiscountRials { get; private set; }
    public long FinalPayableRials { get; private set; }
    public string PaymentMethod { get; private set; } = "pos"; // pos, cash, card_to_card, online
    public string PaymentRefNumber { get; private set; } = string.Empty;

    // --- Section 12: Final Signature, Status & Cryptographic Seal ---
    public string Sha256IntegrityHash { get; private set; } = string.Empty;
    public string FormAnswersJson { get; private set; } = "{}";
    public bool IsSigned { get; private set; } = false;
    public DateTime? SignedAtUtc { get; private set; }

    // --- Phase 4: registration contract (linked, versioned, guarded lifecycle) ---
    /// <summary>The registration this contract belongs to (unique when set). Legacy contracts have none.</summary>
    public Guid? RegistrationId { get; private set; }
    /// <summary>Template key/version used at generation time; the terms text above is a snapshot of that version.</summary>
    public string? TemplateKey { get; private set; }
    public int? TemplateVersion { get; private set; }
    public ContractStatus Status { get; private set; } = ContractStatus.None;
    public Guid? SignerPersonId { get; private set; }
    public Guid? SignedByUserId { get; private set; }
    public DateTime? DeclinedAtUtc { get; private set; }
    public string? StatusReason { get; private set; }

    private DigitalEnrollmentContract() { }

    /// <summary>
    /// Phase 4: generates the contract of a registration from the active template version. Terms, template version
    /// and the commercial snapshot (class, teacher, final amount) are copied, so a later template change never
    /// rewrites this contract.
    /// </summary>
    public static Result<DigitalEnrollmentContract> CreateForRegistration(
        Guid tenantId, Guid registrationId, Guid studentId, Guid courseId, string registrationNumber,
        string templateKey, int templateVersion, string termsText,
        string studentFullName, string? studentNationalCode, string className, string? teacherName,
        long tuitionFeeRials, long discountRials, long finalPayableRials, DateTime utcNow)
    {
        if (registrationId == Guid.Empty)
            return Error.Validation("contract.registration_required", "ثبت‌نام الزامی است");
        if (string.IsNullOrWhiteSpace(termsText))
            return Error.Validation("contract.terms_empty", "متن قرارداد خالی است");
        var contract = new DigitalEnrollmentContract
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentId = studentId,
            CourseId = courseId,
            RegistrationId = registrationId,
            ContractTrackingCode = $"CTR-{registrationNumber}".Length <= 64 ? $"CTR-{registrationNumber}" : $"CTR-{Guid.NewGuid():N}"[..20],
            TemplateKey = templateKey,
            TemplateVersion = templateVersion,
            TermsAndConditionsText = termsText.Trim(),
            StudentFullName = studentFullName.Trim(),
            StudentNationalCode = studentNationalCode?.Trim() ?? string.Empty,
            ClassName = className.Trim(),
            TeacherName = teacherName?.Trim() ?? string.Empty,
            TuitionFeeRials = tuitionFeeRials,
            DiscountRials = discountRials,
            FinalPayableRials = finalPayableRials,
            PaymentMethod = "registration",
            RulesAccepted = false,
            ConductAccepted = false,
            IsSigned = false,
            Status = ContractStatus.PendingSignature,
            CreatedAtUtc = utcNow
        };
        contract.Sha256IntegrityHash = contract.ComputeSeal();
        return contract;
    }

    /// <summary>Phase 4: one signature, only while PendingSignature — a signed contract is immutable.</summary>
    public Result SignRegistrationContract(string signatureBase64, Guid signerPersonId, Guid signedByUserId, DateTime utcNow)
    {
        if (Status != ContractStatus.PendingSignature)
            return Error.Conflict("contract.not_signable", "این قرارداد در وضعیت قابل امضا نیست");
        if (string.IsNullOrWhiteSpace(signatureBase64) || signatureBase64.Length < 16)
            return Error.Validation("contract.signature_required", "امضای دیجیتال الزامی است");
        if (signatureBase64.Length > 400_000)
            return Error.Validation("contract.signature_too_large", "حجم تصویر امضا بیش از حد مجاز است");
        ParentSignatureBase64 = signatureBase64.Trim();
        SignerPersonId = signerPersonId;
        SignedByUserId = signedByUserId;
        RulesAccepted = true;
        ConductAccepted = true;
        IsSigned = true;
        SignedAtUtc = utcNow;
        Status = ContractStatus.Signed;
        UpdatedAtUtc = utcNow;
        Sha256IntegrityHash = ComputeSeal();
        return Result.Success();
    }

    public Result DeclineRegistrationContract(string? reason, Guid signerPersonId, DateTime utcNow)
    {
        if (Status != ContractStatus.PendingSignature)
            return Error.Conflict("contract.not_signable", "این قرارداد در وضعیت قابل رد نیست");
        SignerPersonId = signerPersonId;
        Status = ContractStatus.Declined;
        DeclinedAtUtc = utcNow;
        StatusReason = string.IsNullOrWhiteSpace(reason) ? "declined" : reason.Trim();
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }

    /// <summary>The registration was cancelled/rejected before signature; a signed contract stays as a historical fact.</summary>
    public Result CancelRegistrationContract(string reason, DateTime utcNow)
    {
        if (Status is not (ContractStatus.PendingSignature or ContractStatus.Declined))
            return Error.Conflict("contract.not_cancellable", "این قرارداد قابل لغو نیست");
        Status = ContractStatus.Cancelled;
        StatusReason = reason;
        UpdatedAtUtc = utcNow;
        return Result.Success();
    }

    private string ComputeSeal()
    {
        var raw = $"{ContractTrackingCode}|{RegistrationId}|{TemplateKey}|{TemplateVersion}|{TermsAndConditionsText}|{StudentFullName}|{ClassName}|{FinalPayableRials}|{ParentSignatureBase64}|{SignerPersonId}|{SignedAtUtc:O}";
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(raw))).ToLowerInvariant();
    }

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

    public static DigitalEnrollmentContract CreateComprehensiveRegistration(
        Guid tenantId,
        Guid studentId,
        Guid courseId,
        string studentFullName,
        string fatherName,
        string studentNationalCode,
        string studentBirthDateJalali,
        string homeAddress,
        string landlinePhone,
        string mobilePhone,
        string referralSources,
        string motivation,
        string healthAndAllergies,
        string livingSituation,
        string livingSituationDetails,
        string className,
        string teacherName,
        string scheduleDays,
        string scheduleHours,
        long tuitionFeeRials,
        long discountRials,
        long finalPayableRials,
        string paymentMethod,
        string paymentRefNumber,
        string parentName,
        string parentNationalCode,
        string? parentSignatureBase64,
        string? studentSignatureBase64,
        string? staffSignatureBase64,
        bool rulesAccepted = true,
        bool conductAccepted = true,
        string? customTerms = null,
        string? formAnswersJson = null)
    {
        var trackingCode = $"REG-1405-{Guid.NewGuid().ToString("N")[..6].ToUpperInvariant()}";
        var terms = !string.IsNullOrWhiteSpace(customTerms)
            ? customTerms.Trim()
            : "اینجانب ولی قانونی هنرجو، ضمن مطالعه و تایید کلیه تعهدات و مقررات آموزشی، انضباطی و مالی آموزشگاه هنرهای تجسمی سیب سال ۱۴۰۵، رضایت خود را مبنی بر ثبت‌نام و حضور فرزندم در کلاس اعلام می‌دارم.";

        var contract = new DigitalEnrollmentContract
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentId = studentId,
            CourseId = courseId,
            ContractTrackingCode = trackingCode,
            TermsAndConditionsText = terms,
            StudentFullName = studentFullName.Trim(),
            FatherName = fatherName.Trim(),
            StudentNationalCode = studentNationalCode.Trim(),
            StudentBirthDateJalali = studentBirthDateJalali.Trim(),
            HomeAddress = homeAddress.Trim(),
            LandlinePhone = landlinePhone.Trim(),
            MobilePhone = mobilePhone.Trim(),
            ReferralSources = referralSources.Trim(),
            Motivation = motivation.Trim(),
            HealthAndAllergies = healthAndAllergies.Trim(),
            LivingSituation = livingSituation.Trim(),
            LivingSituationDetails = livingSituationDetails.Trim(),
            ClassName = className.Trim(),
            TeacherName = teacherName.Trim(),
            ScheduleDays = scheduleDays.Trim(),
            ScheduleHours = scheduleHours.Trim(),
            TuitionFeeRials = tuitionFeeRials,
            DiscountRials = discountRials,
            FinalPayableRials = finalPayableRials,
            PaymentMethod = paymentMethod.Trim(),
            PaymentRefNumber = paymentRefNumber.Trim(),
            ParentName = parentName.Trim(),
            ParentNationalCode = parentNationalCode.Trim(),
            ParentSignatureBase64 = parentSignatureBase64?.Trim(),
            StudentSignatureBase64 = studentSignatureBase64?.Trim(),
            StaffSignatureBase64 = staffSignatureBase64?.Trim(),
            RulesAccepted = rulesAccepted,
            ConductAccepted = conductAccepted,
            FormAnswersJson = formAnswersJson ?? "{}",
            IsSigned = !string.IsNullOrWhiteSpace(parentSignatureBase64),
            SignedAtUtc = !string.IsNullOrWhiteSpace(parentSignatureBase64) ? DateTime.UtcNow : null,
            CreatedAtUtc = DateTime.UtcNow
        };

        // Compute immutable SHA-256 seal for document integrity
        var rawData = $"{trackingCode}:{studentFullName}:{studentNationalCode}:{className}:{finalPayableRials}:{parentSignatureBase64}";
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(rawData));
        contract.Sha256IntegrityHash = Convert.ToHexString(hashBytes).ToLowerInvariant();

        return contract;
    }

    public Result SignContract(string parentSignatureBase64, string parentNationalCode)
    {
        // Phase 4: registration contracts are signed only through SignRegistrationContract; a signed contract is immutable.
        if (Status != ContractStatus.None || IsSigned)
            return Error.Conflict("contract.not_signable", "این قرارداد قبلاً امضا شده یا از مسیر ثبت‌نام قابل امضاست");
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

        var rawData = $"{ContractTrackingCode}:{StudentFullName}:{StudentNationalCode}:{ClassName}:{FinalPayableRials}:{ParentSignatureBase64}";
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(rawData));
        Sha256IntegrityHash = Convert.ToHexString(hashBytes).ToLowerInvariant();

        return Result.Success();
    }
}

