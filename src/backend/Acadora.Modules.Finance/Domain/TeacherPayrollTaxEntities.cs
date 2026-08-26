using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed class TeacherMonthlyPayslip : AggregateRoot<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public int Year { get; private set; }
    public int Month { get; private set; }
    public int TotalFinalizedSessions { get; private set; }
    public Money GrossPayable { get; private set; } = Money.Zero;
    public Money TaxDeduction10Percent { get; private set; } = Money.Zero;
    public Money InsuranceDeduction { get; private set; } = Money.Zero;
    public Money NetPayableAmount { get; private set; } = Money.Zero;

    private TeacherMonthlyPayslip() { }

    public static TeacherMonthlyPayslip Create(
        Guid tenantId,
        Guid teacherPersonId,
        int year,
        int month,
        int totalFinalizedSessions,
        Money grossPayable,
        Money taxDeduction,
        Money insuranceDeduction,
        Money netPayableAmount)
    {
        return new TeacherMonthlyPayslip
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            Year = year,
            Month = month,
            TotalFinalizedSessions = totalFinalizedSessions,
            GrossPayable = grossPayable,
            TaxDeduction10Percent = taxDeduction,
            InsuranceDeduction = insuranceDeduction,
            NetPayableAmount = netPayableAmount,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class TeacherPayrollTaxCalculator
{
    public TeacherMonthlyPayslip CalculateMonthlyPayslip(
        Guid tenantId,
        Guid teacherPersonId,
        int year,
        int month,
        int totalFinalizedSessions,
        Money grossPayable,
        Money? insuranceDeduction = null)
    {
        var ins = insuranceDeduction ?? Money.Zero;

        // 10% Withholding tax (ماده ۸۶ قانون مالیات‌های مستقیم)
        var taxRials = (long)Math.Round(grossPayable.Rials * 0.10, 0);
        var taxAmount = Money.FromRials(taxRials);

        var netRials = grossPayable.Rials - taxAmount.Rials - ins.Rials;
        var netAmount = Money.FromRials(Math.Max(netRials, 0));

        return TeacherMonthlyPayslip.Create(
            tenantId,
            teacherPersonId,
            year,
            month,
            totalFinalizedSessions,
            grossPayable,
            taxAmount,
            ins,
            netAmount);
    }
}
