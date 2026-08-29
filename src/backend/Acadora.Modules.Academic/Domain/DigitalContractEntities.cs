using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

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

