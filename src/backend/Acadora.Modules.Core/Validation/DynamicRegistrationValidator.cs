using System.Text.Json;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record RegistrationSubmissionDto(
    Guid? StudentPersonId,
    Guid? BranchId,
    Guid? CourseId,
    Guid? ClassGroupId,
    Dictionary<string, JsonElement> FieldValues,
    long TotalAmountRials,
    long DiscountAmountRials,
    string? SignatureHash,
    string? Notes);

public sealed class DynamicRegistrationValidator
{
    public Result ValidateSubmission(
        RegistrationSubmissionDto submission,
        IEnumerable<RegistrationFieldDefinition> activeFieldDefinitions)
    {
        var errors = new List<Error>();

        foreach (var def in activeFieldDefinitions.Where(f => f.IsEnabled))
        {
            var hasKey = submission.FieldValues.TryGetValue(def.FieldKey, out var element);

            // 1. Check Required Invariant
            if (def.IsRequired)
            {
                if (!hasKey || element.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
                {
                    errors.Add(Error.Validation(
                        $"registration.field_required.{def.FieldKey}",
                        $"فیلد '{def.LabelFa}' الزامی است و باید تکمیل شود."));
                    continue;
                }

                if (element.ValueKind == JsonValueKind.String && string.IsNullOrWhiteSpace(element.GetString()))
                {
                    errors.Add(Error.Validation(
                        $"registration.field_empty.{def.FieldKey}",
                        $"فیلد '{def.LabelFa}' نمی‌تواند خالی باشد."));
                    continue;
                }
            }

            if (!hasKey || element.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
                continue;

            // 2. Type-specific validation
            switch (def.FieldType)
            {
                case RegistrationFieldType.Number:
                    if (element.ValueKind != JsonValueKind.Number &&
                        (element.ValueKind != JsonValueKind.String || !double.TryParse(element.GetString(), out _)))
                    {
                        errors.Add(Error.Validation(
                            $"registration.invalid_number.{def.FieldKey}",
                            $"مقدار وارد شده برای '{def.LabelFa}' باید یک عدد معتبر باشد."));
                    }
                    break;

                case RegistrationFieldType.Checkbox:
                    if (element.ValueKind != JsonValueKind.True && element.ValueKind != JsonValueKind.False)
                    {
                        errors.Add(Error.Validation(
                            $"registration.invalid_boolean.{def.FieldKey}",
                            $"مقدار وارد شده برای '{def.LabelFa}' باید وضعیت بله/خیر باشد."));
                    }
                    break;
            }
        }

        if (errors.Count > 0)
        {
            return Error.Validation("registration.validation_failed", string.Join(" | ", errors.Select(e => e.Message)));
        }

        return Result.Success();
    }
}
