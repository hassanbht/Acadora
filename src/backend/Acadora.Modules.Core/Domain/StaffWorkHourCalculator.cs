namespace Acadora.Modules.Core.Domain;

public sealed record StaffWorkSummary(
    int TotalMinutes,
    int DelayMinutes,
    int OvertimeMinutes,
    double TotalHours);

public sealed class StaffWorkHourCalculator
{
    public StaffWorkSummary CalculateWorkShift(
        DateTime clockInUtc,
        DateTime clockOutUtc,
        TimeSpan shiftStartLocal,
        TimeSpan shiftEndLocal,
        int gracePeriodMinutes = 15)
    {
        if (clockOutUtc <= clockInUtc)
        {
            return new StaffWorkSummary(0, 0, 0, 0);
        }

        var totalMinutes = (int)(clockOutUtc - clockInUtc).TotalMinutes;
        var totalHours = Math.Round(totalMinutes / 60.0, 2);

        // Convert UTC to Iran Local Time (UTC+3:30)
        var clockInLocal = clockInUtc.AddHours(3.5).TimeOfDay;
        var clockOutLocal = clockOutUtc.AddHours(3.5).TimeOfDay;

        // Calculate Delay (if clocked in after shift start + grace)
        var delayMinutes = 0;
        var allowedStart = shiftStartLocal.Add(TimeSpan.FromMinutes(gracePeriodMinutes));
        if (clockInLocal > allowedStart)
        {
            delayMinutes = (int)(clockInLocal - shiftStartLocal).TotalMinutes;
        }

        // Calculate Overtime (if clocked out after shift end)
        var overtimeMinutes = 0;
        if (clockOutLocal > shiftEndLocal)
        {
            overtimeMinutes = (int)(clockOutLocal - shiftEndLocal).TotalMinutes;
        }

        return new StaffWorkSummary(totalMinutes, delayMinutes, overtimeMinutes, totalHours);
    }
}
