using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum CertificateStatus
{
    Valid = 1,
    Revoked = 2,
    Expired = 3
}

public sealed class Certificate : AggregateRoot<Guid>
{
    public string VerificationCode { get; private set; } = string.Empty;
    public Guid StudentPersonId { get; private set; }
    public string StudentFullName { get; private set; } = string.Empty;
    public Guid CourseId { get; private set; }
    public string CourseTitle { get; private set; } = string.Empty;
    public Guid? ClassGroupId { get; private set; }
    public Guid? TeacherPersonId { get; private set; }
    public string? TeacherFullName { get; private set; }
    public string FinalGrade { get; private set; } = string.Empty;
    public double? ScorePercent { get; private set; }
    public DateTime IssueDateUtc { get; private set; }
    public DateTime? ExpiryDateUtc { get; private set; }
    public CertificateStatus Status { get; private set; } = CertificateStatus.Valid;
    public string? RevocationReason { get; private set; }
    public DateTime? RevokedAtUtc { get; private set; }
    public string QrCodeData => $"https://acadora.ir/verify/{VerificationCode}";

    private Certificate() { }

    public static Result<Certificate> Issue(
        Guid tenantId,
        Guid studentPersonId,
        string studentFullName,
        Guid courseId,
        string courseTitle,
        string finalGrade,
        double? scorePercent = null,
        Guid? classGroupId = null,
        Guid? teacherPersonId = null,
        string? teacherFullName = null,
        DateTime? expiryDateUtc = null,
        string? customCode = null)
    {
        if (string.IsNullOrWhiteSpace(studentFullName))
            return Error.Validation("certificate.student_name_empty", "نام هنرجو الزامی است");
        if (string.IsNullOrWhiteSpace(courseTitle))
            return Error.Validation("certificate.course_title_empty", "عنوان دوره الزامی است");

        var code = string.IsNullOrWhiteSpace(customCode)
            ? $"CERT-{DateTime.UtcNow.Year}-{Guid.NewGuid():N}"[..18].ToUpperInvariant()
            : customCode.Trim().ToUpperInvariant();

        return new Certificate
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            VerificationCode = code,
            StudentPersonId = studentPersonId,
            StudentFullName = studentFullName.Trim(),
            CourseId = courseId,
            CourseTitle = courseTitle.Trim(),
            FinalGrade = finalGrade.Trim(),
            ScorePercent = scorePercent,
            ClassGroupId = classGroupId,
            TeacherPersonId = teacherPersonId,
            TeacherFullName = teacherFullName?.Trim(),
            IssueDateUtc = DateTime.UtcNow,
            ExpiryDateUtc = expiryDateUtc,
            Status = CertificateStatus.Valid,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Revoke(string reason, DateTime revokedAtUtc)
    {
        if (Status == CertificateStatus.Revoked)
            return Error.Conflict("certificate.already_revoked", "این گواهینامه قبلاً باطل شده است");
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("certificate.revocation_reason_empty", "دلیل ابطال گواهینامه الزامی است");

        Status = CertificateStatus.Revoked;
        RevocationReason = reason.Trim();
        RevokedAtUtc = revokedAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed record PublicCertificateVerificationDto(
    string VerificationCode,
    string StudentFullName,
    string CourseTitle,
    string? TeacherFullName,
    string FinalGrade,
    double? ScorePercent,
    DateTime IssueDateUtc,
    string Status,
    bool IsValid,
    string? RevocationReason = null);
