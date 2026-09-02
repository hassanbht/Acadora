using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record TeacherPayoutCalculationResult(
    TeacherPayslip Payslip,
    IReadOnlyList<TeacherPayslipLineItem> LineItems,
    int TotalSessionsCount,
    int ConfirmedSessionsCount,
    int UnconfirmedSessionsCount,
    Money GrossAmount);

public sealed class TeacherPayoutCalculator
{
    // Rule 12 (AGENTS.md & GEMINI.md):
    // Teacher payroll is gated by teacher_session_confirmation.
    // PayoutCalculator must skip any session that has no confirmation row.
    public Result<TeacherPayoutCalculationResult> Calculate(
        TeacherPayrollContract contract,
        TeacherPayrollPeriod period,
        IEnumerable<DomainSessionInfo> sessions,
        ISet<Guid> confirmedSessionIds)
    {
        if (!contract.IsActive)
            return Error.Conflict("payroll.contract_inactive", "قرارداد مالی مدرس غیرفعال است");

        var sessionList = sessions.ToList();
        var totalSessions = sessionList.Count;
        var confirmedSessions = sessionList.Where(s => confirmedSessionIds.Contains(s.SessionId)).ToList();
        var unconfirmedCount = totalSessions - confirmedSessions.Count;

        var lineItems = new List<TeacherPayslipLineItem>();
        Money grossTotal = Money.Zero;
        int totalMinutes = 0;

        if (contract.PayrollModel == TeacherPayrollModel.FixedMonthly)
        {
            grossTotal = contract.BaseSalary;
            foreach (var s in confirmedSessions)
            {
                totalMinutes += s.DurationMinutes;
                lineItems.Add(new TeacherPayslipLineItem(
                    contract.TenantId,
                    Guid.Empty,
                    s.SessionId,
                    s.ClassGroupId,
                    s.CourseTitle,
                    s.SessionDateUtc,
                    s.PresentStudentCount,
                    s.DurationMinutes,
                    Money.Zero,
                    Money.Zero,
                    $"جلسه تایید شده (حقوق ثابت ماهانه)"));
            }
        }
        else
        {
            foreach (var s in confirmedSessions)
            {
                totalMinutes += s.DurationMinutes;
                Money sessionAmount;
                Money rateUsed;
                string desc;

                switch (contract.PayrollModel)
                {
                    case TeacherPayrollModel.PerSession:
                        rateUsed = contract.PerSessionRate;
                        sessionAmount = contract.PerSessionRate;
                        desc = $"حق‌التدریس جلسه تایید شده ({s.DurationMinutes} دقیقه)";
                        break;

                    case TeacherPayrollModel.PerHour:
                        rateUsed = contract.PerHourRate;
                        var hours = (decimal)s.DurationMinutes / 60m;
                        var amountRials = (long)Math.Round(contract.PerHourRate.Rials * hours, MidpointRounding.AwayFromZero);
                        sessionAmount = Money.FromRials(amountRials);
                        desc = $"حق‌التدریس ساعتی ({hours:F1} ساعت در نرخ {contract.PerHourRate.ToTomans():N0} تومان)";
                        break;

                    case TeacherPayrollModel.PerStudentPerSession:
                        rateUsed = contract.PerStudentRate;
                        var studentAmountRials = contract.PerStudentRate.Rials * s.PresentStudentCount;
                        sessionAmount = Money.FromRials(studentAmountRials);
                        desc = $"حق‌التدریس نفر-جلسه ({s.PresentStudentCount} هنرجوی حاضر)";
                        break;

                    case TeacherPayrollModel.PercentageOfRevenue:
                        rateUsed = Money.FromRials((long)(s.EstimatedSessionTuition.Rials * (contract.RevenueSharePercentage / 100m)));
                        sessionAmount = rateUsed;
                        desc = $"سهم از درآمد ({contract.RevenueSharePercentage}% از شهریه مصوب جلسه)";
                        break;

                    case TeacherPayrollModel.Hybrid:
                        rateUsed = contract.PerSessionRate;
                        var hybridRials = contract.PerSessionRate.Rials + (contract.PerStudentRate.Rials * s.PresentStudentCount);
                        sessionAmount = Money.FromRials(hybridRials);
                        desc = $"ترکیبی (پایه جلسه + {s.PresentStudentCount} هنرجو)";
                        break;

                    default:
                        sessionAmount = Money.Zero;
                        rateUsed = Money.Zero;
                        desc = "مدل محاسبه تعریف نشده";
                        break;
                }

                grossTotal += sessionAmount;
                lineItems.Add(new TeacherPayslipLineItem(
                    contract.TenantId,
                    Guid.Empty,
                    s.SessionId,
                    s.ClassGroupId,
                    s.CourseTitle,
                    s.SessionDateUtc,
                    s.PresentStudentCount,
                    s.DurationMinutes,
                    rateUsed,
                    sessionAmount,
                    desc));
            }
        }

        var payslip = TeacherPayslip.Create(
            contract.TenantId,
            contract.TeacherPersonId,
            period.Id,
            contract.Id,
            contract.PayrollModel,
            grossTotal,
            confirmedSessions.Count,
            totalMinutes,
            unconfirmedCount);

        foreach (var item in lineItems)
        {
            payslip.AddLineItem(item);
        }

        return new TeacherPayoutCalculationResult(
            payslip,
            lineItems,
            totalSessions,
            confirmedSessions.Count,
            unconfirmedCount,
            grossTotal);
    }
}

public sealed record DomainSessionInfo(
    Guid SessionId,
    Guid ClassGroupId,
    string CourseTitle,
    DateTime SessionDateUtc,
    int DurationMinutes,
    int PresentStudentCount,
    Money EstimatedSessionTuition);
