using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum TeacherStatus
{
    Active = 1,
    Inactive = 2,
    OnLeave = 3
}

public enum TeacherPaymentModel
{
    FixedMonthly = 1,
    PerSession = 2,
    PercentageOfRevenue = 3,
    Hybrid = 4
}

public sealed class TeacherContractInfo
{
    public string? ContractNumber { get; set; }
    public DateTime? StartDateUtc { get; set; }
    public DateTime? EndDateUtc { get; set; }
    public TeacherPaymentModel PaymentModel { get; set; } = TeacherPaymentModel.PerSession;
    public Money BaseSalary { get; set; } = Money.Zero;
    public Money PerSessionRate { get; set; } = Money.Zero;
    public decimal RevenueSharePercentage { get; set; } = 0.0m;
}

public sealed class TeacherProfile : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public TeacherStatus Status { get; private set; } = TeacherStatus.Active;
    public string? Bio { get; private set; }
    public TeacherPaymentModel PaymentModel { get; private set; } = TeacherPaymentModel.PerSession;
    public Money BaseSalary { get; private set; } = Money.Zero;
    public Money PerSessionRate { get; private set; } = Money.Zero;
    public decimal RevenueSharePercentage { get; private set; } = 0.0m;
    public string? ContractNumber { get; private set; }
    public DateTime? ContractStartUtc { get; private set; }
    public DateTime? ContractEndUtc { get; private set; }

    private readonly List<string> _skills = new();
    public IReadOnlyCollection<string> Skills => _skills.AsReadOnly();

    private readonly List<Guid> _assignedBranchIds = new();
    public IReadOnlyCollection<Guid> AssignedBranchIds => _assignedBranchIds.AsReadOnly();

    private TeacherProfile() { }

    public static Result<TeacherProfile> Create(
        Guid tenantId,
        Guid personId,
        TeacherContractInfo? contractInfo = null,
        string? bio = null,
        IEnumerable<string>? skills = null,
        IEnumerable<Guid>? assignedBranches = null)
    {
        if (personId == Guid.Empty)
            return Error.Validation("teacher.person_id_empty", "شناسه شخص الزامی است");

        var contract = contractInfo ?? new TeacherContractInfo();

        if (contract.RevenueSharePercentage is < 0 or > 1)
            return Error.Validation("teacher.invalid_percentage", "درصد سهم از درآمد باید بین ۰ تا ۱۰۰ درصد باشد");

        var profile = new TeacherProfile
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            Status = TeacherStatus.Active,
            Bio = bio?.Trim(),
            PaymentModel = contract.PaymentModel,
            BaseSalary = contract.BaseSalary,
            PerSessionRate = contract.PerSessionRate,
            RevenueSharePercentage = contract.RevenueSharePercentage,
            ContractNumber = contract.ContractNumber?.Trim(),
            ContractStartUtc = contract.StartDateUtc,
            ContractEndUtc = contract.EndDateUtc,
            CreatedAtUtc = DateTime.UtcNow
        };

        if (skills != null)
        {
            profile._skills.AddRange(skills.Select(s => s.Trim()).Where(s => !string.IsNullOrEmpty(s)));
        }

        if (assignedBranches != null)
        {
            profile._assignedBranchIds.AddRange(assignedBranches.Distinct());
        }

        return profile;
    }

    public Result UpdateContract(TeacherContractInfo contract)
    {
        if (contract == null)
            return Error.Validation("teacher.contract_null", "اطلاعات قرارداد الزامی است");

        if (contract.RevenueSharePercentage is < 0 or > 1)
            return Error.Validation("teacher.invalid_percentage", "درصد سهم از درآمد باید بین ۰ تا ۱۰۰ درصد باشد");

        PaymentModel = contract.PaymentModel;
        BaseSalary = contract.BaseSalary;
        PerSessionRate = contract.PerSessionRate;
        RevenueSharePercentage = contract.RevenueSharePercentage;
        ContractNumber = contract.ContractNumber?.Trim();
        ContractStartUtc = contract.StartDateUtc;
        ContractEndUtc = contract.EndDateUtc;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(TeacherStatus status)
    {
        Status = status;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetSkills(IEnumerable<string> skills)
    {
        _skills.Clear();
        _skills.AddRange(skills.Select(s => s.Trim()).Where(s => !string.IsNullOrEmpty(s)));
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetAssignedBranches(IEnumerable<Guid> branchIds)
    {
        _assignedBranchIds.Clear();
        _assignedBranchIds.AddRange(branchIds.Distinct());
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public enum StaffRoleType
{
    Receptionist = 1,
    Accountant = 2,
    Manager = 3,
    EducationalConsultant = 4,
    Support = 5
}

public sealed class StaffProfile : AggregateRoot<Guid>
{
    public Guid PersonId { get; private set; }
    public StaffRoleType RoleType { get; private set; } = StaffRoleType.Receptionist;
    public string? JobTitle { get; private set; }
    public bool IsActive { get; private set; } = true;

    private readonly List<Guid> _assignedBranchIds = new();
    public IReadOnlyCollection<Guid> AssignedBranchIds => _assignedBranchIds.AsReadOnly();

    private StaffProfile() { }

    public static Result<StaffProfile> Create(
        Guid tenantId,
        Guid personId,
        StaffRoleType roleType,
        string? jobTitle = null,
        IEnumerable<Guid>? assignedBranchIds = null)
    {
        if (personId == Guid.Empty)
            return Error.Validation("staff.person_id_empty", "شناسه شخص الزامی است");

        var profile = new StaffProfile
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            PersonId = personId,
            RoleType = roleType,
            JobTitle = jobTitle?.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };

        if (assignedBranchIds != null)
        {
            profile._assignedBranchIds.AddRange(assignedBranchIds.Distinct());
        }

        return profile;
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void SetAssignedBranches(IEnumerable<Guid> branchIds)
    {
        _assignedBranchIds.Clear();
        _assignedBranchIds.AddRange(branchIds.Distinct());
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
