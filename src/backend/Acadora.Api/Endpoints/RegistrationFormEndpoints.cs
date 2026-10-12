using System.Text.Json;
using Acadora.Api.Authorization;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

public static class RegistrationFormEndpoints
{
    private record BaselineRegistrationField(
        string FieldKey,
        string SectionKey,
        string LabelFa,
        CustomFieldDataType DataType,
        bool IsStandard,
        bool DefaultEnabled,
        bool DefaultRequired,
        int DefaultSortOrder,
        string? OptionsJson,
        string? PlaceholderFa
    );

    private static readonly List<BaselineRegistrationField> BaselineFields = new()
    {
        // ── 1. اطلاعات هنرجو (Student Basic) ───────────────────────────────────
        new("student.first_name", "student_basic", "نام هنرجو", CustomFieldDataType.Text, true, true, true, 1, null, "مثال: آوا"),
        new("student.last_name", "student_basic", "نام خانوادگی هنرجو", CustomFieldDataType.Text, true, true, true, 2, null, "مثال: کاظمی"),
        new("student.national_id", "student_basic", "کد ملی هنرجو (۱۰ رقم)", CustomFieldDataType.Text, true, true, false, 3, null, "۰۰۱۲۳۴۵۶۷۸"),
        new("student.birth_date", "student_basic", "تاریخ تولد هنرجو", CustomFieldDataType.Date, true, true, false, 4, null, "انتخاب از تقویم شمسی"),
        new("student.mobile", "student_basic", "شماره همراه هنرجو", CustomFieldDataType.Text, true, true, false, 5, null, "۰۹۱۲۳۴۵۶۷۸۹"),
        new("student.gender", "student_basic", "جنسیت هنرجو", CustomFieldDataType.Select, true, true, false, 6, "[\"دختر\",\"پسر\"]", null),
        new("student.address", "student_basic", "نشانی منزل", CustomFieldDataType.Text, true, true, false, 7, null, "خیابان، کوچه، پلاک"),
        new("student.emergency_phone", "student_basic", "تلفن تماس اضطراری", CustomFieldDataType.Text, true, true, false, 8, null, "۰۹۱۲۰۰۰۰۰۰۰"),

        // ── 2. اطلاعات اولیا و سرپرست (Guardian Info) ──────────────────────────
        new("guardian.full_name", "guardian_info", "نام و نام خانوادگی سرپرست/ولی", CustomFieldDataType.Text, true, true, true, 10, null, "مثال: علیرضا کاظمی"),
        new("guardian.mobile", "guardian_info", "شماره همراه سرپرست (جهت دریافت پیامک)", CustomFieldDataType.Text, true, true, true, 11, null, "۰۹۱۲۱۱۱۲۲۳۳"),
        new("guardian.national_id", "guardian_info", "کد ملی سرپرست/ولی", CustomFieldDataType.Text, true, true, false, 12, null, "کد ۱۰ رقمی"),
        new("guardian.relationship", "guardian_info", "نسبت با هنرجو", CustomFieldDataType.Select, true, true, false, 13, "[\"مادر\",\"پدر\",\"قیم قانونی\",\"سایر\"]", null),

        // ── 3. سوابق آموزشی و مدرسه (Educational) ──────────────────────────────
        new("educational.school_name", "educational", "نام مدرسه / مقطع تحصیلی", CustomFieldDataType.Text, true, true, false, 20, null, "مثال: دبستان رشد - پایه چهارم"),
        new("educational.prior_experience", "educational", "سابقه آموزش قبلی", CustomFieldDataType.Text, true, true, false, 21, null, "مثال: ۲ سال نقاشی آبرنگ"),

        // ── 4. تجهیزات و ابزار کار (Equipment) ──────────────────────────────────
        new("equipment.model", "equipment", "مدل ساز / دوربین / قلم نوری شخصی", CustomFieldDataType.Text, true, true, false, 30, null, "مثال: تبلت Wacom / دوربین Nikon"),
        new("equipment.needs_rental", "equipment", "نیاز به امانت/اجاره تجهیزات آموزشگاه", CustomFieldDataType.Boolean, true, true, false, 31, null, null),

        // ── 5. پزشکی و سلامت (Medical) ─────────────────────────────────────────
        new("medical.allergies", "medical", "اطلاعات پزشکی، سلامت و حساسیت‌ها", CustomFieldDataType.Text, true, true, false, 40, null, "در صورت حساسیت به رنگ، ابزار یا موارد دیگر قید فرمایید"),
        new("medical.special_needs", "medical", "شرایط ویژه نیازمند مراقبت", CustomFieldDataType.Text, true, true, false, 41, null, null),

        // ── 6. فیلدهای اختصاصی آموزشگاه (Custom) ───────────────────────────────
        new("custom.referral_source", "custom", "نحوه آشنایی با آموزشگاه", CustomFieldDataType.Select, true, true, false, 50, "[\"اینستاگرام\",\"معرفی دوستان و آشنایان\",\"سایت آموزشگاه\",\"مراجعه حضوری\",\"تبلیغات محیطی\"]", null),
        new("custom.notes", "custom", "یادداشت و توضیحات ثبت‌نام", CustomFieldDataType.TextArea, true, true, false, 51, null, "توضیحات مربوط به ثبت‌نام هنرجو..."),
    };

    private const string EntityTypeRegistrationForm = "RegistrationForm";

    public static void MapRegistrationFormEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/v1/registration-form").WithTags("Registration Form Settings").RequireAuthorization();

        // ── 1. دریافت لیست کامل فیلدهای فرم ثبت‌نام آموزشگاه جاری ─────────────────
        group.MapGet("/fields", async (AppDbContext db, ITenantContext tenant) =>
        {
            var savedDefs = await db.CustomFieldDefinitions
                .Where(d => d.EntityType == EntityTypeRegistrationForm && d.DeletedAtUtc == null)
                .ToListAsync();

            var overrides = savedDefs.ToDictionary(d => d.FieldKey.ToLowerInvariant(), d => d);

            var result = new List<object>();

            // اضافه کردن فیلدهای استاندارد سیستمی با تنظیمات اختصاصی تنانت
            foreach (var baseField in BaselineFields)
            {
                if (overrides.TryGetValue(baseField.FieldKey.ToLowerInvariant(), out var over))
                {
                    List<string>? options = null;
                    if (!string.IsNullOrWhiteSpace(over.OptionsJson))
                    {
                        try { options = JsonSerializer.Deserialize<List<string>>(over.OptionsJson); } catch { }
                    }
                    else if (!string.IsNullOrWhiteSpace(baseField.OptionsJson))
                    {
                        try { options = JsonSerializer.Deserialize<List<string>>(baseField.OptionsJson); } catch { }
                    }

                    result.Add(new
                    {
                        fieldId = baseField.FieldKey,
                        fieldKey = baseField.FieldKey,
                        sectionKey = !string.IsNullOrWhiteSpace(over.LabelEn) ? over.LabelEn : baseField.SectionKey,
                        label = over.LabelFa,
                        type = MapTypeToString(over.DataType),
                        isStandard = true,
                        isEnabled = over.IsActive,
                        isRequired = over.IsRequired,
                        options,
                        placeholder = over.DefaultValue ?? baseField.PlaceholderFa,
                        sortOrder = over.DisplayOrder != 0 ? over.DisplayOrder : baseField.DefaultSortOrder
                    });
                }
                else
                {
                    List<string>? options = null;
                    if (!string.IsNullOrWhiteSpace(baseField.OptionsJson))
                    {
                        try { options = JsonSerializer.Deserialize<List<string>>(baseField.OptionsJson); } catch { }
                    }

                    result.Add(new
                    {
                        fieldId = baseField.FieldKey,
                        fieldKey = baseField.FieldKey,
                        sectionKey = baseField.SectionKey,
                        label = baseField.LabelFa,
                        type = MapTypeToString(baseField.DataType),
                        isStandard = true,
                        isEnabled = baseField.DefaultEnabled,
                        isRequired = baseField.DefaultRequired,
                        options,
                        placeholder = baseField.PlaceholderFa,
                        sortOrder = baseField.DefaultSortOrder
                    });
                }
            }

            // اضافه کردن فیلدهای سفارشی تعریف‌شده توسط این آموزشگاه
            var baselineKeys = BaselineFields.Select(b => b.FieldKey.ToLowerInvariant()).ToHashSet();
            foreach (var custom in savedDefs.Where(d => !baselineKeys.Contains(d.FieldKey.ToLowerInvariant())).OrderBy(d => d.DisplayOrder))
            {
                List<string>? options = null;
                if (!string.IsNullOrWhiteSpace(custom.OptionsJson))
                {
                    try { options = JsonSerializer.Deserialize<List<string>>(custom.OptionsJson); } catch { }
                }

                result.Add(new
                {
                    fieldId = custom.FieldKey,
                    fieldKey = custom.FieldKey,
                    sectionKey = !string.IsNullOrWhiteSpace(custom.LabelEn) ? custom.LabelEn : "custom",
                    label = custom.LabelFa,
                    type = MapTypeToString(custom.DataType),
                    isStandard = false,
                    isEnabled = custom.IsActive,
                    isRequired = custom.IsRequired,
                    options,
                    placeholder = custom.DefaultValue,
                    sortOrder = custom.DisplayOrder
                });
            }

            return Results.Ok(result);
        });

        // ── 2. ذخیره و به‌روزرسانی وضعیت فیلد (فعال/پنهان، اجباری/اختیاری) ────────
        group.MapPut("/fields/{fieldKey}", async (string fieldKey, UpdateRegistrationFieldRequest request, AppDbContext db, ITenantContext tenant) =>
        {
            var key = fieldKey.Trim().ToLowerInvariant();

            var def = await db.CustomFieldDefinitions
                .FirstOrDefaultAsync(d => d.EntityType == EntityTypeRegistrationForm && d.FieldKey == key && d.DeletedAtUtc == null);

            var baseField = BaselineFields.FirstOrDefault(b => b.FieldKey.Equals(key, StringComparison.OrdinalIgnoreCase));

            if (def == null)
            {
                // ایجاد رکورد override جدید برای این تنانت
                var labelFa = !string.IsNullOrWhiteSpace(request.Label) ? request.Label.Trim() : (baseField?.LabelFa ?? key);
                var sectionKey = baseField?.SectionKey ?? "custom";
                var dataType = baseField?.DataType ?? CustomFieldDataType.Text;
                var sortOrder = request.SortOrder ?? (baseField?.DefaultSortOrder ?? 0);
                var placeholder = request.Placeholder ?? baseField?.PlaceholderFa;
                var optionsJson = baseField?.OptionsJson;

                var newDef = CustomFieldDefinition.Create(
                    tenant.TenantId,
                    EntityTypeRegistrationForm,
                    key,
                    labelFa,
                    sectionKey,
                    dataType,
                    request.IsRequired,
                    optionsJson,
                    placeholder,
                    sortOrder,
                    request.IsEnabled);

                if (newDef.IsFailure)
                    return Results.BadRequest(new { error = newDef.Error });

                db.CustomFieldDefinitions.Add(newDef.Value);
                def = newDef.Value;
            }
            else
            {
                var labelFa = !string.IsNullOrWhiteSpace(request.Label) ? request.Label.Trim() : def.LabelFa;
                var placeholder = request.Placeholder ?? def.DefaultValue;
                var sortOrder = request.SortOrder ?? def.DisplayOrder;

                var updateRes = def.Update(
                    labelFa,
                    def.LabelEn,
                    request.IsRequired,
                    def.OptionsJson,
                    placeholder,
                    sortOrder,
                    request.IsEnabled);

                if (updateRes.IsFailure)
                    return Results.BadRequest(new { error = updateRes.Error });
            }

            await db.SaveChangesAsync();

            return Results.Ok(new
            {
                fieldId = def.FieldKey,
                fieldKey = def.FieldKey,
                label = def.LabelFa,
                isEnabled = def.IsActive,
                isRequired = def.IsRequired,
                message = "تنظیمات فیلد فرم ثبت‌نام با موفقیت ذخیره شد"
            });
        }).RequireCapability(AppPermissions.StudentsUpdate);

        // ── 3. افزودن فیلد سفارشی جدید به فرم ثبت‌نام آموزشگاه ───────────────────
        group.MapPost("/fields/custom", async (CreateCustomRegistrationFieldRequest request, AppDbContext db, ITenantContext tenant) =>
        {
            if (string.IsNullOrWhiteSpace(request.Label))
                return Results.BadRequest(new { error = "عنوان فیلد الزامی است" });

            var keySuffix = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds().ToString();
            var fieldKey = $"custom.field_{keySuffix}".ToLowerInvariant();

            var dataType = MapStringToType(request.Type);
            var sectionKey = !string.IsNullOrWhiteSpace(request.SectionKey) ? request.SectionKey.Trim().ToLowerInvariant() : "custom";
            var optionsJson = request.Options != null && request.Options.Count > 0 ? JsonSerializer.Serialize(request.Options) : null;

            var existingCount = await db.CustomFieldDefinitions.CountAsync(d => d.EntityType == EntityTypeRegistrationForm && d.DeletedAtUtc == null);

            var newDef = CustomFieldDefinition.Create(
                tenant.TenantId,
                EntityTypeRegistrationForm,
                fieldKey,
                request.Label.Trim(),
                sectionKey,
                dataType,
                request.IsRequired,
                optionsJson,
                request.Placeholder?.Trim(),
                BaselineFields.Count + existingCount + 1,
                true);

            if (newDef.IsFailure)
                return Results.BadRequest(new { error = newDef.Error });

            db.CustomFieldDefinitions.Add(newDef.Value);
            await db.SaveChangesAsync();

            return Results.Created($"/api/v1/registration-form/fields/{fieldKey}", new
            {
                fieldId = newDef.Value.FieldKey,
                fieldKey = newDef.Value.FieldKey,
                sectionKey = sectionKey,
                label = newDef.Value.LabelFa,
                type = MapTypeToString(newDef.Value.DataType),
                isStandard = false,
                isEnabled = newDef.Value.IsActive,
                isRequired = newDef.Value.IsRequired,
                options = request.Options,
                placeholder = newDef.Value.DefaultValue,
                sortOrder = newDef.Value.DisplayOrder,
                message = "فیلد سفارشی با موفقیت به فرم ثبت‌نام آموزشگاه اضافه شد"
            });
        }).RequireCapability(AppPermissions.StudentsUpdate);

        // ── 4. حذف فیلد سفارشی از فرم ثبت‌نام آموزشگاه ───────────────────────────
        group.MapDelete("/fields/custom/{fieldKey}", async (string fieldKey, AppDbContext db, ITenantContext tenant) =>
        {
            var key = fieldKey.Trim().ToLowerInvariant();

            var isBase = BaselineFields.Any(b => b.FieldKey.Equals(key, StringComparison.OrdinalIgnoreCase));
            if (isBase)
            {
                return Results.BadRequest(new
                {
                    error = "invalid_operation",
                    message = "فیلدهای استاندارد سیستمی قابل حذف نیستند؛ می‌توانید آن‌ها را در تنظیمات غیرفعال کنید"
                });
            }

            var def = await db.CustomFieldDefinitions
                .FirstOrDefaultAsync(d => d.EntityType == EntityTypeRegistrationForm && d.FieldKey == key && d.DeletedAtUtc == null);

            if (def == null)
                return Results.NotFound(new { error = "فیلد سفارشی مورد نظر یافت نشد" });

            def.SoftDelete(DateTime.UtcNow);
            await db.SaveChangesAsync();

            return Results.Ok(new { fieldKey = key, message = "فیلد سفارشی با موفقیت حذف شد" });
        }).RequireCapability(AppPermissions.StudentsUpdate);
    }

    private static string MapTypeToString(CustomFieldDataType type) => type switch
    {
        CustomFieldDataType.Number => "number",
        CustomFieldDataType.Boolean => "checkbox",
        CustomFieldDataType.Date => "jalaliDate",
        CustomFieldDataType.Select or CustomFieldDataType.MultiSelect => "dropdown",
        _ => "text"
    };

    private static CustomFieldDataType MapStringToType(string? type) => (type?.ToLowerInvariant()) switch
    {
        "number" => CustomFieldDataType.Number,
        "checkbox" => CustomFieldDataType.Boolean,
        "jalalidate" or "date" => CustomFieldDataType.Date,
        "dropdown" or "select" => CustomFieldDataType.Select,
        _ => CustomFieldDataType.Text
    };
}

public record UpdateRegistrationFieldRequest(
    bool IsEnabled,
    bool IsRequired,
    string? Label,
    string? Placeholder,
    int? SortOrder
);

public record CreateCustomRegistrationFieldRequest(
    string Label,
    string? Type,
    string? SectionKey,
    bool IsRequired,
    List<string>? Options,
    string? Placeholder
);
