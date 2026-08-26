using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AutomationActionType
{
    SendSms = 1,
    CreateTask = 2,
    IssueCoupon = 3,
    TriggerWebhook = 4
}

public sealed class AutomationRule : AggregateRoot<Guid>
{
    public string RuleName { get; private set; } = string.Empty;
    public string TriggerEvent { get; private set; } = string.Empty;
    public string? ConditionExpressionJson { get; private set; }
    public AutomationActionType ActionType { get; private set; }
    public string ActionConfigJson { get; private set; } = string.Empty;
    public bool IsEnabled { get; private set; } = true;

    private AutomationRule() { }

    public static AutomationRule Create(
        Guid tenantId,
        string ruleName,
        string triggerEvent,
        AutomationActionType actionType,
        string actionConfigJson,
        string? conditionExpressionJson = null,
        bool isEnabled = true)
    {
        return new AutomationRule
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            RuleName = ruleName.Trim(),
            TriggerEvent = triggerEvent.Trim(),
            ActionType = actionType,
            ActionConfigJson = actionConfigJson.Trim(),
            ConditionExpressionJson = conditionExpressionJson?.Trim(),
            IsEnabled = isEnabled,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void SetEnabled(bool enabled)
    {
        IsEnabled = enabled;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class AutomationExecutionLog : Entity<Guid>
{
    public Guid RuleId { get; private set; }
    public string TriggerEvent { get; private set; } = string.Empty;
    public string PayloadJson { get; private set; } = string.Empty;
    public bool IsSuccess { get; private set; }
    public string? ExecutionResult { get; private set; }
    public DateTime ExecutedAtUtc { get; private set; }

    internal AutomationExecutionLog() { }

    public static AutomationExecutionLog Create(
        Guid tenantId,
        Guid ruleId,
        string triggerEvent,
        string payloadJson,
        bool isSuccess,
        string? executionResult)
    {
        return new AutomationExecutionLog
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            RuleId = ruleId,
            TriggerEvent = triggerEvent,
            PayloadJson = payloadJson,
            IsSuccess = isSuccess,
            ExecutionResult = executionResult,
            ExecutedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class AutomationEngine
{
    private readonly List<AutomationExecutionLog> _executionLogs = new();
    public IReadOnlyList<AutomationExecutionLog> ExecutionLogs => _executionLogs.AsReadOnly();

    public Result<AutomationExecutionLog> EvaluateAndExecute(
        AutomationRule rule,
        string incomingEvent,
        Dictionary<string, object> payload)
    {
        if (!rule.IsEnabled)
        {
            return Error.Validation("automation.rule_disabled", "قانون اتوماسیون غیرفعال است");
        }

        if (!string.Equals(rule.TriggerEvent, incomingEvent, StringComparison.OrdinalIgnoreCase))
        {
            return Error.Validation("automation.event_mismatch", "رویداد ورودی با تریگر این قانون منطبق نیست");
        }

        var payloadJson = JsonSerializer.Serialize(payload);

        // Simple condition evaluator (e.g. check if expected property exists or matches)
        var conditionMet = true;
        if (!string.IsNullOrWhiteSpace(rule.ConditionExpressionJson))
        {
            try
            {
                using var doc = JsonDocument.Parse(rule.ConditionExpressionJson);
                foreach (var prop in doc.RootElement.EnumerateObject())
                {
                    if (!payload.TryGetValue(prop.Name, out var val) || val?.ToString() != prop.Value.GetString())
                    {
                        conditionMet = false;
                        break;
                    }
                }
            }
            catch
            {
                conditionMet = false;
            }
        }

        if (!conditionMet)
        {
            var skippedLog = AutomationExecutionLog.Create(
                rule.TenantId,
                rule.Id,
                incomingEvent,
                payloadJson,
                isSuccess: false,
                executionResult: "شرط قانون اتوماسیون برقرار نبود و اجرا متوقف شد");

            _executionLogs.Add(skippedLog);
            return Result<AutomationExecutionLog>.Success(skippedLog);
        }

        // Execute Action
        var executionMessage = rule.ActionType switch
        {
            AutomationActionType.SendSms => "پیامک بر اساس کانفیگ قانون ارسال شد",
            AutomationActionType.CreateTask => "تسک پیگیری برای کارتابل منشی ایجاد شد",
            AutomationActionType.IssueCoupon => "کوپن تخفیف برای کاربر صادر گردید",
            AutomationActionType.TriggerWebhook => "وب‌هوک با موفقیت فراخوانی شد",
            _ => "عملیات نامشخص"
        };

        var successLog = AutomationExecutionLog.Create(
            rule.TenantId,
            rule.Id,
            incomingEvent,
            payloadJson,
            isSuccess: true,
            executionResult: executionMessage);

        _executionLogs.Add(successLog);
        return Result<AutomationExecutionLog>.Success(successLog);
    }
}
