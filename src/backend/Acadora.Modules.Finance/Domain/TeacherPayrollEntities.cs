using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public enum TeacherPayrollModel
{
    FixedMonthly = 1,
    PerSession = 2,
    PerHour = 3,
    PerStudentPerSession = 4,
    PercentageOfRevenue = 5,
    Hybrid = 6
}

public enum PayslipStatus
{
    Draft = 1,
    Approved = 2,
    Paid = 3,
    Cancelled = 4
}

public sealed class TeacherPayrollContract : AggregateRoot<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public TeacherPayrollModel PayrollModel { get; private set; }
    public Money BaseSalary { get; private set; } = Money.Zero;
    public Money PerSessionRate { get; private set; } = Money.Zero;
    public Money PerHourRate { get; private set; } = Money.Zero;
    public Money PerStudentRate { get; private set; } = Money.Zero;
    public decimal RevenueSharePercentage { get; private set; } = 0m;
    public string? Iban { get; private set; }
    public bool IsActive { get; private set; } = true;
    public DateTime EffectiveFromUtc { get; private set; }
    public DateTime? EffectiveUntilUtc { get; private set; }

    private TeacherPayrollContract() { }

    public static Result<TeacherPayrollContract> Create(
        Guid tenantId,
        Guid teacherPersonId,
        TeacherPayrollModel model,
        Money? baseSalary = null,
        Money? perSessionRate = null,
        Money? perHourRate = null,
        Money? perStudentRate = null,
        decimal revenueSharePercentage = 0m,
        string? iban = null,
        DateTime? effectiveFromUtc = null)
    {
        if (model == TeacherPayrollModel.PercentageOfRevenue && (revenueSharePercentage <= 0 || revenueSharePercentage > 100))
            return Error.Validation("payroll.invalid_percentage", "درصد سهم از درآمد باید بین ۱ تا ۱۰۰ درصد باشد");

        if (model == TeacherPayrollModel.PerSession && (perSessionRate == null || perSessionRate.Value.Rials <= 0))
            return Error.Validation("payroll.session_rate_required", "تعیین نرخ هر جلسه الزامی است");

        return new TeacherPayrollContract
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            PayrollModel = model,
            BaseSalary = baseSalary ?? Money.Zero,
            PerSessionRate = perSessionRate ?? Money.Zero,
            PerHourRate = perHourRate ?? Money.Zero,
            PerStudentRate = perStudentRate ?? Money.Zero,
            RevenueSharePercentage = revenueSharePercentage,
            Iban = iban?.Trim(),
            IsActive = true,
            EffectiveFromUtc = effectiveFromUtc ?? DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateContract(
        TeacherPayrollModel model,
        Money baseSalary,
        Money perSessionRate,
        Money perHourRate,
        Money perStudentRate,
        decimal revenueSharePercentage,
        string? iban)
    {
        PayrollModel = model;
        BaseSalary = baseSalary;
        PerSessionRate = perSessionRate;
        PerHourRate = perHourRate;
        PerStudentRate = perStudentRate;
        RevenueSharePercentage = revenueSharePercentage;
        Iban = iban?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void Deactivate()
    {
        IsActive = false;
        EffectiveUntilUtc = DateTime.UtcNow;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class TeacherPayrollPeriod : AggregateRoot<Guid>
{
    public int JalaliYear { get; private set; }
    public int JalaliMonth { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public DateTime PeriodStartDateUtc { get; private set; }
    public DateTime PeriodEndDateUtc { get; private set; }
    public bool IsClosed { get; private set; } = false;

    private TeacherPayrollPeriod() { }

    public static Result<TeacherPayrollPeriod> Create(
        Guid tenantId,
        int jalaliYear,
        int jalaliMonth,
        string title,
        DateTime startDateUtc,
        DateTime endDateUtc)
    {
        if (jalaliMonth is < 1 or > 12)
            return Error.Validation("payroll.invalid_month", "ماه جلالی باید بین ۱ تا ۱۲ باشد");
        if (endDateUtc <= startDateUtc)
            return Error.Validation("payroll.invalid_period_dates", "تاریخ پایان دوره باید بعد از تاریخ شروع باشد");

        return new TeacherPayrollPeriod
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            JalaliYear = jalaliYear,
            JalaliMonth = jalaliMonth,
            Title = string.IsNullOrWhiteSpace(title) ? $"دوره حقوق {jalaliYear}/{jalaliMonth:D2}" : title.Trim(),
            PeriodStartDateUtc = startDateUtc,
            PeriodEndDateUtc = endDateUtc,
            IsClosed = false,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void ClosePeriod()
    {
        IsClosed = true;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class TeacherPayslip : AggregateRoot<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public Guid PayrollPeriodId { get; private set; }
    public Guid ContractId { get; private set; }
    public TeacherPayrollModel PayrollModel { get; private set; }
    public int TotalSessionsCount { get; private set; }
    public int TotalMinutes { get; private set; }
    public int PendingUnconfirmedSessionsCount { get; private set; }
    public Money GrossAmount { get; private set; } = Money.Zero;
    public Money BonusAmount { get; private set; } = Money.Zero;
    public Money DeductionAmount { get; private set; } = Money.Zero;
    public Money TaxAmount { get; private set; } = Money.Zero;
    public Money InsuranceAmount { get; private set; } = Money.Zero;
    public Money NetAmount => (GrossAmount + BonusAmount) > (DeductionAmount + TaxAmount + InsuranceAmount)
        ? ((GrossAmount + BonusAmount) - (DeductionAmount + TaxAmount + InsuranceAmount))
        : Money.Zero;
    public PayslipStatus Status { get; private set; } = PayslipStatus.Draft;
    public Guid? ApprovedByStaffPersonId { get; private set; }
    public DateTime? ApprovedAtUtc { get; private set; }
    public DateTime? PaidAtUtc { get; private set; }

    private readonly List<TeacherPayslipLineItem> _lineItems = new();
    public IReadOnlyCollection<TeacherPayslipLineItem> LineItems => _lineItems.AsReadOnly();

    private TeacherPayslip() { }

    public static TeacherPayslip Create(
        Guid tenantId,
        Guid teacherPersonId,
        Guid payrollPeriodId,
        Guid contractId,
        TeacherPayrollModel model,
        Money grossAmount,
        int totalSessions,
        int totalMinutes,
        int pendingUnconfirmedSessions)
    {
        return new TeacherPayslip
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            PayrollPeriodId = payrollPeriodId,
            ContractId = contractId,
            PayrollModel = model,
            GrossAmount = grossAmount,
            TotalSessionsCount = totalSessions,
            TotalMinutes = totalMinutes,
            PendingUnconfirmedSessionsCount = pendingUnconfirmedSessions,
            Status = PayslipStatus.Draft,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void AddLineItem(TeacherPayslipLineItem item)
    {
        _lineItems.Add(item);
    }

    public void ApplyAdjustments(Money bonus, Money deduction, Money tax, Money insurance)
    {
        BonusAmount = bonus;
        DeductionAmount = deduction;
        TaxAmount = tax;
        InsuranceAmount = insurance;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public Result Approve(Guid staffPersonId, DateTime approvedAtUtc)
    {
        if (Status != PayslipStatus.Draft)
            return Error.Conflict("payslip.not_draft", "فقط فیش حقوقی در وضعیت پیش‌نویس قابل تأیید است");

        Status = PayslipStatus.Approved;
        ApprovedByStaffPersonId = staffPersonId;
        ApprovedAtUtc = approvedAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public Result MarkPaid(DateTime paidAtUtc)
    {
        if (Status != PayslipStatus.Approved)
            return Error.Conflict("payslip.not_approved", "فیش حقوقی ابتدا باید به تأیید مدیر برسد");

        Status = PayslipStatus.Paid;
        PaidAtUtc = paidAtUtc;
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed class TeacherPayslipLineItem : Entity<Guid>
{
    public Guid PayslipId { get; private set; }
    public Guid SessionId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public string CourseTitle { get; private set; } = string.Empty;
    public DateTime SessionDateUtc { get; private set; }
    public int StudentCount { get; private set; }
    public int Minutes { get; private set; }
    public Money Rate { get; private set; } = Money.Zero;
    public Money CalculatedAmount { get; private set; } = Money.Zero;
    public string Description { get; private set; } = string.Empty;

    internal TeacherPayslipLineItem() { }

    public TeacherPayslipLineItem(
        Guid tenantId,
        Guid payslipId,
        Guid sessionId,
        Guid classGroupId,
        string courseTitle,
        DateTime sessionDateUtc,
        int studentCount,
        int minutes,
        Money rate,
        Money calculatedAmount,
        string description)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        PayslipId = payslipId;
        SessionId = sessionId;
        ClassGroupId = classGroupId;
        CourseTitle = courseTitle;
        SessionDateUtc = sessionDateUtc;
        StudentCount = studentCount;
        Minutes = minutes;
        Rate = rate;
        CalculatedAmount = calculatedAmount;
        Description = description;
        CreatedAtUtc = DateTime.UtcNow;
    }
}
