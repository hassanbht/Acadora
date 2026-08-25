using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record AttendanceEvaluationResult(
    AttendanceStatus Status,
    int LateMinutes,
    string Description);

public sealed class AttendanceEngine
{
    public Result ValidateChannelAllowed(TenantSettings settings, AttendanceChannelType channel)
    {
        if (settings == null || !settings.IsAttendanceChannelAllowed(channel))
        {
            return Error.Forbidden(
                "attendance.channel_disabled",
                $"کانال ثبت حضور و غیاب '{channel}' بر اساس تنظیمات آموزشگاه فعال نمی‌باشد.");
        }

        return Result.Success();
    }

    public AttendanceEvaluationResult EvaluateAttendanceStatus(
        DateTime checkInUtc,
        DateTime scheduledStartUtc,
        int graceMinutes = 15)
    {
        var graceEndUtc = scheduledStartUtc.AddMinutes(graceMinutes > 0 ? graceMinutes : 0);

        if (checkInUtc <= graceEndUtc)
        {
            return new AttendanceEvaluationResult(
                AttendanceStatus.Present,
                LateMinutes: 0,
                Description: "ورود در بازه مجاز فرجه (حاضر)");
        }

        var delayMinutes = (int)Math.Ceiling((checkInUtc - scheduledStartUtc).TotalMinutes);
        return new AttendanceEvaluationResult(
            AttendanceStatus.Late,
            LateMinutes: delayMinutes,
            Description: $"حاضر با تأخیر ({delayMinutes} دقیقه)");
    }

    public Result ProcessFastBatchAttendance(
        ClassSession session,
        TenantSettings settings,
        AttendanceChannelType channel,
        IEnumerable<(Guid StudentId, AttendanceStatus Status, string? Notes)> items,
        Guid recordedByUserId,
        DateTime nowUtc)
    {
        // 1. Channel Validation
        var channelCheck = ValidateChannelAllowed(settings, channel);
        if (channelCheck.IsFailure)
            return channelCheck.Error;

        // 2. Fast Processing loop (< 20 seconds for full class)
        foreach (var item in items)
        {
            var lateMinutes = 0;
            if (item.Status == AttendanceStatus.Late)
            {
                var eval = EvaluateAttendanceStatus(nowUtc, session.ScheduledStartUtc, settings.AttendanceGraceMinutes);
                lateMinutes = eval.LateMinutes;
            }

            var markResult = session.MarkAttendance(
                item.StudentId,
                item.Status,
                channel: channel,
                checkInAtUtc: nowUtc,
                lateMinutes: lateMinutes,
                notes: item.Notes,
                recordedByUserId: recordedByUserId);

            if (markResult.IsFailure)
                return markResult.Error;
        }

        return Result.Success();
    }
}
