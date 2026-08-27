using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

/// <summary>
/// ثبت سند اصلاحیه حضور و غیاب پس از Finalize شدن جلسه (P1-024).
/// بر اساس قوانین شکست‌ناپذیر #۴ و #۵، رکوردهای قبلی Update فیزیکی نمی‌شوند
/// بلکه اصلاحیه به صورت Append-Only ثبت و رویداد معکوس‌سازی مالی در لجر درج می‌گردد.
/// </summary>
public sealed class AttendanceCorrection : AggregateRoot<Guid>
{
    public Guid AttendanceRecordId { get; private set; }
    public Guid ClassSessionId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public AttendanceStatus OldStatus { get; private set; }
    public AttendanceStatus NewStatus { get; private set; }
    public string Reason { get; private set; } = string.Empty;
    public Guid CorrectedByUserId { get; private set; }
    public DateTime CorrectedAtUtc { get; private set; }
    public bool FinancialReversalApplied { get; private set; }

    private AttendanceCorrection() { }

    public static Result<AttendanceCorrection> Create(
        Guid tenantId,
        Guid attendanceRecordId,
        Guid classSessionId,
        Guid studentPersonId,
        AttendanceStatus oldStatus,
        AttendanceStatus newStatus,
        string reason,
        Guid correctedByUserId,
        bool isSessionFinalized,
        IClock clock)
    {
        if (!isSessionFinalized)
            return Error.Validation("attendance.session_not_finalized", "برای جلسه نهایی‌نشده از مسیر عادی ثبت حضور استفاده کنید.");

        if (oldStatus == newStatus)
            return Error.Validation("attendance.correction_same_status", "وضعیت جدید با وضعیت فعلی یکسان است");

        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("attendance.correction_reason_required", "ثبت دلیل برای اصلاح حضور و غیاب الزامی است");

        bool wasAttended = oldStatus is AttendanceStatus.Present or AttendanceStatus.Late or AttendanceStatus.MakeupScheduled;
        bool isNowAttended = newStatus is AttendanceStatus.Present or AttendanceStatus.Late or AttendanceStatus.MakeupScheduled;
        bool requiresReversal = (wasAttended && !isNowAttended) || (!wasAttended && isNowAttended);

        var correction = new AttendanceCorrection
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            AttendanceRecordId = attendanceRecordId,
            ClassSessionId = classSessionId,
            StudentPersonId = studentPersonId,
            OldStatus = oldStatus,
            NewStatus = newStatus,
            Reason = reason.Trim(),
            CorrectedByUserId = correctedByUserId,
            CorrectedAtUtc = clock.UtcNow,
            CreatedAtUtc = clock.UtcNow,
            FinancialReversalApplied = requiresReversal
        };

        return correction;
    }
}
