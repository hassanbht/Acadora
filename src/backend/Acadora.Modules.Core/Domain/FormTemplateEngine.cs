using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed record FormTemplateSchema(
    string TemplateKey,
    string TitleFa,
    int Version,
    List<FormFieldDefinition> Fields);

public sealed record FormSubmissionPayload(
    Guid TemplateId,
    Guid SubmitterPersonId,
    Dictionary<string, object> FieldValues,
    string? SignatureBase64 = null);

public sealed record FormValidationResult(
    bool IsValid,
    List<string> Errors,
    string? DocumentHash = null);

public sealed class FormTemplateEngine
{
    public FormValidationResult ValidateAndHashSubmission(
        FormTemplateSchema schema,
        FormSubmissionPayload submission)
    {
        var errors = new List<string>();

        foreach (var field in schema.Fields)
        {
            if (submission.FieldValues.TryGetValue(field.Key, out var value))
            {
                var strVal = value?.ToString();
                if (field.IsRequired && string.IsNullOrWhiteSpace(strVal))
                {
                    errors.Add($"فیلد ضروری '{field.LabelFa}' مقداردهی نشده است.");
                }

                if (field.FieldType == FormFieldType.Number && !string.IsNullOrWhiteSpace(strVal))
                {
                    if (!decimal.TryParse(strVal, out _))
                    {
                        errors.Add($"مقدار فیلد '{field.LabelFa}' باید یک عدد معتبر باشد.");
                    }
                }
            }
            else if (field.FieldType == FormFieldType.Signature)
            {
                if (field.IsRequired && string.IsNullOrWhiteSpace(submission.SignatureBase64))
                {
                    errors.Add($"فیلد ضروری '{field.LabelFa}' مقداردهی نشده است.");
                }
            }
            else if (field.IsRequired)
            {
                errors.Add($"فیلد ضروری '{field.LabelFa}' در فرم ارسالی یافت نشد.");
            }
        }

        if (schema.Fields.Any(f => f.FieldType == FormFieldType.Signature) && string.IsNullOrWhiteSpace(submission.SignatureBase64))
        {
            errors.Add("امضای دیجیتال برای این فرم الزامی است.");
        }

        if (errors.Any())
        {
            return new FormValidationResult(false, errors);
        }

        // Calculate cryptographic SHA-256 hash of submission for audit
        var serialized = JsonSerializer.Serialize(submission.FieldValues) + (submission.SignatureBase64 ?? "");
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(serialized));
        var docHash = Convert.ToHexString(hashBytes).ToLowerInvariant();

        return new FormValidationResult(true, errors, docHash);
    }

    public static List<FormTemplateSchema> GetPredefinedAcademyTemplates()
    {
        return new List<FormTemplateSchema>
        {
            new("CONSENT_MEDIA_PUBLISH", "رضایت‌نامه انتشار آثار و تصاویر در رسانه‌های آموزشگاه", 1, new List<FormFieldDefinition>
            {
                new() { Key = "StudentName", LabelFa = "نام و نام خانوادگی هنرجو", FieldType = FormFieldType.Text, IsRequired = true },
                new() { Key = "ParentName", LabelFa = "نام ولی / سرپرست قانونی", FieldType = FormFieldType.Text, IsRequired = true },
                new() { Key = "Scope", LabelFa = "سطح دسترسی انتشار", FieldType = FormFieldType.Select, IsRequired = true, Options = new List<string> { "AcademyOnly", "SocialMedia", "FullPublic" } },
                new() { Key = "ParentSignature", LabelFa = "امضای دیجیتال سرپرست", FieldType = FormFieldType.Signature, IsRequired = true }
            }),
            new("WORKSHOP_REGISTRATION", "فرم ثبت‌نام کارگاه تخصصی و رویدادهای هنری", 1, new List<FormFieldDefinition>
            {
                new() { Key = "WorkshopTitle", LabelFa = "عنوان کارگاه یا ورکشاپ", FieldType = FormFieldType.Text, IsRequired = true },
                new() { Key = "ParticipantMobile", LabelFa = "شماره همراه شرکت‌کننده", FieldType = FormFieldType.PhoneNumber, IsRequired = true },
                new() { Key = "ExperienceLevel", LabelFa = "سطح سابقه هنری", FieldType = FormFieldType.Select, IsRequired = true, Options = new List<string> { "Beginner", "Intermediate", "Advanced" } },
                new() { Key = "Signature", LabelFa = "تعهدنامه و امضا", FieldType = FormFieldType.Signature, IsRequired = true }
            }),
            new("HEALTH_ALLERGY_DECLARATION", "فرم اظهارنامه سلامت و حساسیت‌های دارویی/غذایی", 1, new List<FormFieldDefinition>
            {
                new() { Key = "Allergies", LabelFa = "شرح حساسیت‌های شناخته‌شده", FieldType = FormFieldType.Text, IsRequired = false },
                new() { Key = "EmergencyPhone", LabelFa = "شماره تماس اضطراری", FieldType = FormFieldType.PhoneNumber, IsRequired = true },
                new() { Key = "DoctorContact", LabelFa = "مشخصات پزشک معالج", FieldType = FormFieldType.Text, IsRequired = false }
            })
        };
    }
}
