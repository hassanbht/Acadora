using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class FormValidationEngine
{
    public Result ValidateSubmission(FormTemplate template, IReadOnlyDictionary<string, string> answers)
    {
        foreach (var field in template.Fields)
        {
            // Check conditional visibility (ShowIf)
            if (!string.IsNullOrWhiteSpace(field.ShowIfCondition))
            {
                var isVisible = EvaluateShowIf(field.ShowIfCondition, answers);
                if (!isVisible)
                    continue; // Skip validation if field is hidden
            }

            answers.TryGetValue(field.Key, out var val);
            var value = val?.Trim();

            if (field.IsRequired && string.IsNullOrWhiteSpace(value))
            {
                return Error.Validation($"form.field_required.{field.Key}", $"تکمیل فیلد '{field.LabelFa}' الزامی است");
            }

            if (!string.IsNullOrWhiteSpace(value))
            {
                if (field.MinLength.HasValue && value.Length < field.MinLength.Value)
                    return Error.Validation($"form.min_length.{field.Key}", $"حداقل طول مجاز برای '{field.LabelFa}' {field.MinLength.Value} کاراکتر است");

                if (field.MaxLength.HasValue && value.Length > field.MaxLength.Value)
                    return Error.Validation($"form.max_length.{field.Key}", $"حداکثر طول مجاز برای '{field.LabelFa}' {field.MaxLength.Value} کاراکتر است");

                if (field.FieldType == FormFieldType.Number)
                {
                    if (!double.TryParse(value, out var num))
                        return Error.Validation($"form.invalid_number.{field.Key}", $"مقدار وارد شده برای '{field.LabelFa}' باید عدد باشد");

                    if (field.MinValue.HasValue && num < field.MinValue.Value)
                        return Error.Validation($"form.min_value.{field.Key}", $"حداقل مقدار مجاز برای '{field.LabelFa}' {field.MinValue.Value} است");

                    if (field.MaxValue.HasValue && num > field.MaxValue.Value)
                        return Error.Validation($"form.max_value.{field.Key}", $"حداکثر مقدار مجاز برای '{field.LabelFa}' {field.MaxValue.Value} است");
                }

                if (field.FieldType == FormFieldType.PhoneNumber)
                {
                    var phoneResult = PhoneNumber.Create(value);
                    if (phoneResult.IsFailure)
                        return Error.Validation($"form.invalid_phone.{field.Key}", $"شماره موبایل وارد شده برای '{field.LabelFa}' معتبر نیست");
                }

                if (field.FieldType == FormFieldType.NationalId)
                {
                    if (value.Length != 10 || !value.All(char.IsDigit))
                        return Error.Validation($"form.invalid_national_id.{field.Key}", $"کد ملی وارد شده برای '{field.LabelFa}' باید ۱۰ رقم باشد");
                }

                if (!string.IsNullOrWhiteSpace(field.RegexPattern))
                {
                    if (!Regex.IsMatch(value, field.RegexPattern))
                        return Error.Validation($"form.pattern_mismatch.{field.Key}", $"فرمت فیلد '{field.LabelFa}' نامعتبر است");
                }
            }
        }

        return Result.Success();
    }

    public static bool EvaluateShowIf(string condition, IReadOnlyDictionary<string, string> answers)
    {
        // Simple condition evaluator: e.g. "reason == 'other'"
        var match = Regex.Match(condition, @"(\w+)\s*==\s*['""]([^'""]+)['""]");
        if (match.Success)
        {
            var key = match.Groups[1].Value;
            var expectedValue = match.Groups[2].Value;

            if (answers.TryGetValue(key, out var actualValue))
            {
                return string.Equals(actualValue, expectedValue, StringComparison.OrdinalIgnoreCase);
            }
            return false;
        }

        return true;
    }

    public static string CalculateDocumentHash(string templateKey, int version, IReadOnlyDictionary<string, string> answers)
    {
        var sortedAnswers = answers.OrderBy(k => k.Key).Select(k => $"{k.Key}:{k.Value}");
        var canonicalString = $"{templateKey}:v{version}|" + string.Join(";", sortedAnswers);

        using var sha256 = SHA256.Create();
        var bytes = sha256.ComputeHash(Encoding.UTF8.GetBytes(canonicalString));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }
}
