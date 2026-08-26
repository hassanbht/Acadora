using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record PayrollSessionItemInput(
    Guid SessionId,
    Guid ClassGroupId,
    string CourseTitle,
    DateTime SessionDateUtc,
    int DurationMinutes,
    int PresentStudentCount,
    Money TuitionPerSession,
    bool IsFinalized,
    bool IsTeacherConfirmed);

public sealed class TeacherPayrollCalculator
{
    public Result<TeacherPayslip> CalculatePayslip(
        Guid tenantId,
        Guid payrollPeriodId,
        TeacherPayrollContract contract,
        IReadOnlyList<PayrollSessionItemInput> sessions)
    {
        if (!contract.IsActive)
            return Error.Validation("payroll.contract_inactive", "قرارداد حقوق استاد غیرفعال است");

        var confirmedSessions = sessions.Where(s => s.IsFinalized && s.IsTeacherConfirmed).ToList();
        var pendingUnconfirmedCount = sessions.Count(s => s.IsFinalized && !s.IsTeacherConfirmed);

        Money grossAmount = Money.Zero;
        int totalMinutes = 0;

        if (contract.PayrollModel == TeacherPayrollModel.FixedMonthly)
        {
            grossAmount = contract.BaseSalary;
        }

        var payslip = TeacherPayslip.Create(
            tenantId,
            contract.TeacherPersonId,
            payrollPeriodId,
            contract.Id,
            contract.PayrollModel,
            grossAmount,
            confirmedSessions.Count,
            0,
            pendingUnconfirmedCount);

        foreach (var session in confirmedSessions)
        {
            totalMinutes += session.DurationMinutes;
            Money lineCalculated = Money.Zero;
            string description = string.Empty;

            switch (contract.PayrollModel)
            {
                case TeacherPayrollModel.FixedMonthly:
                    lineCalculated = Money.Zero;
                    description = $"جلسه ثبت شده در قالب حقوق ثابت (مدت: {session.DurationMinutes} دقیقه)";
                    break;

                case TeacherPayrollModel.PerSession:
                    lineCalculated = contract.PerSessionRate;
                    grossAmount += lineCalculated;
                    description = $"حق‌التدریس جلسه‌ای ({contract.PerSessionRate.ToTomans():N0} تومان)";
                    break;

                case TeacherPayrollModel.PerHour:
                    var hours = (decimal)session.DurationMinutes / 60m;
                    var hourlyRials = (long)Math.Round(contract.PerHourRate.Rials * hours);
                    lineCalculated = Money.FromRials(hourlyRials);
                    grossAmount += lineCalculated;
                    description = $"حق‌التدریس ساعتی ({session.DurationMinutes} دقیقه با نرخ ساعتی {contract.PerHourRate.ToTomans():N0} تومان)";
                    break;

                case TeacherPayrollModel.PerStudentPerSession:
                    var perStudentRials = contract.PerStudentRate.Rials * session.PresentStudentCount;
                    lineCalculated = Money.FromRials(perStudentRials);
                    grossAmount += lineCalculated;
                    description = $"حق‌التدریس سرانه ({session.PresentStudentCount} هنرجوی حاضر با نرخ {contract.PerStudentRate.ToTomans():N0} تومان)";
                    break;

                case TeacherPayrollModel.PercentageOfRevenue:
                    var totalSessionRevenueRials = session.TuitionPerSession.Rials * session.PresentStudentCount;
                    var teacherShareRials = (long)Math.Round(totalSessionRevenueRials * (contract.RevenueSharePercentage / 100m));
                    lineCalculated = Money.FromRials(teacherShareRials);
                    grossAmount += lineCalculated;
                    description = $"سهم {contract.RevenueSharePercentage}٪ از شهریه جلسه ({session.PresentStudentCount} هنرجو × {session.TuitionPerSession.ToTomans():N0} تومان)";
                    break;

                case TeacherPayrollModel.Hybrid:
                    var hybridSessionRials = contract.PerSessionRate.Rials > 0
                        ? contract.PerSessionRate.Rials
                        : (long)Math.Round((session.TuitionPerSession.Rials * session.PresentStudentCount) * (contract.RevenueSharePercentage / 100m));
                    lineCalculated = Money.FromRials(hybridSessionRials);
                    grossAmount += lineCalculated;
                    description = $"بخش متغیر حقوق ترکیبی ({lineCalculated.ToTomans():N0} تومان)";
                    break;
            }

            var lineItem = new TeacherPayslipLineItem(
                tenantId,
                payslip.Id,
                session.SessionId,
                session.ClassGroupId,
                session.CourseTitle,
                session.SessionDateUtc,
                session.PresentStudentCount,
                session.DurationMinutes,
                contract.PayrollModel == TeacherPayrollModel.PerHour ? contract.PerHourRate : contract.PerSessionRate,
                lineCalculated,
                description);

            payslip.AddLineItem(lineItem);
        }

        // Recreate or update payslip gross with total minutes
        var finalPayslip = TeacherPayslip.Create(
            tenantId,
            contract.TeacherPersonId,
            payrollPeriodId,
            contract.Id,
            contract.PayrollModel,
            grossAmount,
            confirmedSessions.Count,
            totalMinutes,
            pendingUnconfirmedCount);

        foreach (var item in payslip.LineItems)
        {
            finalPayslip.AddLineItem(item);
        }

        return finalPayslip;
    }
}
