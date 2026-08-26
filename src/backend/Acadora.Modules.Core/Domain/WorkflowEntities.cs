using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum WorkflowInstanceStatus
{
    Draft = 1,
    InProgress = 2,
    Approved = 3,
    Rejected = 4,
    Escalated = 5
}

public sealed class WorkflowStep : Entity<Guid>
{
    public Guid WorkflowDefinitionId { get; private set; }
    public int StepOrder { get; private set; }
    public string StepKey { get; private set; } = string.Empty;
    public string Title { get; private set; } = string.Empty;
    public string RoleRequired { get; private set; } = string.Empty;
    public int SlaHours { get; private set; } = 24;
    public List<string> AllowedActions { get; private set; } = new();

    internal WorkflowStep() { }

    public WorkflowStep(
        Guid tenantId,
        Guid workflowDefinitionId,
        int stepOrder,
        string stepKey,
        string title,
        string roleRequired,
        int slaHours,
        List<string>? allowedActions = null)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        WorkflowDefinitionId = workflowDefinitionId;
        StepOrder = stepOrder;
        StepKey = stepKey.Trim();
        Title = title.Trim();
        RoleRequired = roleRequired.Trim();
        SlaHours = slaHours > 0 ? slaHours : 24;
        AllowedActions = allowedActions ?? new List<string> { "Approve", "Reject" };
        CreatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class WorkflowDefinition : AggregateRoot<Guid>
{
    public string Key { get; private set; } = string.Empty;
    public string Title { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;

    private readonly List<WorkflowStep> _steps = new();
    public IReadOnlyCollection<WorkflowStep> Steps => _steps.OrderBy(s => s.StepOrder).ToList().AsReadOnly();

    private WorkflowDefinition() { }

    public static Result<WorkflowDefinition> Create(Guid tenantId, string key, string title)
    {
        if (string.IsNullOrWhiteSpace(key))
            return Error.Validation("workflow.key_empty", "شناسه گردش کار الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("workflow.title_empty", "عنوان گردش کار الزامی است");

        return new WorkflowDefinition
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Key = key.Trim().ToLowerInvariant(),
            Title = title.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void AddStep(WorkflowStep step)
    {
        _steps.Add(step);
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class WorkflowInstance : AggregateRoot<Guid>
{
    public string WorkflowKey { get; private set; } = string.Empty;
    public Guid ReferenceId { get; private set; } // FormSubmissionId or other entity
    public string ReferenceType { get; private set; } = "FormSubmission";
    public int CurrentStepOrder { get; private set; } = 1;
    public string CurrentRoleRequired { get; private set; } = string.Empty;
    public WorkflowInstanceStatus Status { get; private set; } = WorkflowInstanceStatus.InProgress;
    public DateTime DueDateUtc { get; private set; }

    private readonly List<WorkflowActivityLog> _logs = new();
    public IReadOnlyCollection<WorkflowActivityLog> Logs => _logs.AsReadOnly();

    private WorkflowInstance() { }

    public static WorkflowInstance Start(
        Guid tenantId,
        string workflowKey,
        Guid referenceId,
        string initialRoleRequired,
        int slaHours = 24,
        string referenceType = "FormSubmission")
    {
        return new WorkflowInstance
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            WorkflowKey = workflowKey.Trim(),
            ReferenceId = referenceId,
            ReferenceType = referenceType,
            CurrentStepOrder = 1,
            CurrentRoleRequired = initialRoleRequired,
            Status = WorkflowInstanceStatus.InProgress,
            DueDateUtc = DateTime.UtcNow.AddHours(slaHours),
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result Transition(
        string actionTaken,
        Guid actorPersonId,
        string? nextRoleRequired,
        bool isFinalStep,
        string? decisionNotes = null,
        int nextSlaHours = 24)
    {
        if (Status != WorkflowInstanceStatus.InProgress)
            return Error.Conflict("workflow.not_in_progress", "این گردش کار در وضعیت جاری قرار ندارد");

        var log = new WorkflowActivityLog(
            TenantId,
            Id,
            CurrentStepOrder,
            CurrentRoleRequired,
            actionTaken,
            actorPersonId,
            decisionNotes);
        _logs.Add(log);

        if (actionTaken.Equals("Reject", StringComparison.OrdinalIgnoreCase))
        {
            Status = WorkflowInstanceStatus.Rejected;
        }
        else if (isFinalStep)
        {
            Status = WorkflowInstanceStatus.Approved;
        }
        else
        {
            CurrentStepOrder++;
            CurrentRoleRequired = nextRoleRequired ?? CurrentRoleRequired;
            DueDateUtc = DateTime.UtcNow.AddHours(nextSlaHours);
        }

        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }
}

public sealed class WorkflowActivityLog : Entity<Guid>
{
    public Guid WorkflowInstanceId { get; private set; }
    public int StepOrder { get; private set; }
    public string RoleAtStep { get; private set; } = string.Empty;
    public string ActionTaken { get; private set; } = string.Empty;
    public Guid ActorPersonId { get; private set; }
    public string? DecisionNotes { get; private set; }
    public DateTime LoggedAtUtc { get; private set; }

    internal WorkflowActivityLog() { }

    internal WorkflowActivityLog(
        Guid tenantId,
        Guid instanceId,
        int stepOrder,
        string roleAtStep,
        string actionTaken,
        Guid actorPersonId,
        string? decisionNotes)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        WorkflowInstanceId = instanceId;
        StepOrder = stepOrder;
        RoleAtStep = roleAtStep;
        ActionTaken = actionTaken;
        ActorPersonId = actorPersonId;
        DecisionNotes = decisionNotes?.Trim();
        LoggedAtUtc = DateTime.UtcNow;
        CreatedAtUtc = DateTime.UtcNow;
    }
}
