using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record TeacherSessionPayoutItem(
    Guid SessionId,
    int SessionNumber,
    DateTime SessionDateUtc,
    bool IsFinalized,
    bool IsTeacherConfirmed,
    Money SessionRate,
    int AttendedStudentsCount);

public sealed record TeacherPayrollCalculationResult(
    Guid TeacherPersonId,
    int TotalFinalizedSessions,
    int PayableConfirmedSessionsCount,
    int SuspendedUnconfirmedSessionsCount,
    Money BaseSalary,
    Money SessionsEarnings,
    Money BonusAmount,
    Money Deductions,
    Money TaxDeduction,
    Money NetPayableAmount,
    List<TeacherSessionPayoutItem> SessionBreakdown);

public sealed class TeacherPayrollAuditEngine
{
    public TeacherPayrollCalculationResult CalculatePayroll(
        Guid teacherPersonId,
        Money baseSalary,
        Money perSessionRate,
        List<TeacherSessionPayoutItem> sessions,
        Money? bonus = null,
        Money? customDeductions = null,
        decimal taxPercentage = 0.10m)
    {
        var confirmedSessions = sessions.Where(s => s.IsFinalized && s.IsTeacherConfirmed).ToList();
        var suspendedSessions = sessions.Where(s => s.IsFinalized && !s.IsTeacherConfirmed).ToList();

        long sessionsEarningsRials = confirmedSessions.Count * perSessionRate.Rials;
        long baseSalaryRials = baseSalary.Rials;
        long bonusRials = bonus?.Rials ?? 0;
        long deductionsRials = customDeductions?.Rials ?? 0;

        long grossSalaryRials = baseSalaryRials + sessionsEarningsRials + bonusRials;
        long taxableAmount = Math.Max(0, grossSalaryRials - 100000000); // 10,000,000 Tomans tax-free ceiling
        long taxRials = (long)Math.Round(taxableAmount * taxPercentage);

        long netPayableRials = Math.Max(0, grossSalaryRials - deductionsRials - taxRials);

        return new TeacherPayrollCalculationResult(
            TeacherPersonId: teacherPersonId,
            TotalFinalizedSessions: sessions.Count(s => s.IsFinalized),
            PayableConfirmedSessionsCount: confirmedSessions.Count,
            SuspendedUnconfirmedSessionsCount: suspendedSessions.Count,
            BaseSalary: baseSalary,
            SessionsEarnings: Money.FromRials(sessionsEarningsRials),
            BonusAmount: Money.FromRials(bonusRials),
            Deductions: Money.FromRials(deductionsRials),
            TaxDeduction: Money.FromRials(taxRials),
            NetPayableAmount: Money.FromRials(netPayableRials),
            SessionBreakdown: sessions
        );
    }
}
