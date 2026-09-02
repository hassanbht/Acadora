using Acadora.SharedKernel.IranLocale;

namespace Acadora.Modules.Core.Domain;

public sealed record FaqAnswer(string Question, string Answer, double Score);

/// <summary>
/// پایگاه دانش ثابت پرسش‌های متداول عملیاتی آموزشگاه (FAQ-lite). این یک محتوای مرجع واقعی و ایستا
/// است، نه داده کسب‌وکار شبیه‌سازی‌شده؛ بنابراین در کد hardcode بودن آن قابل قبول است.
/// تطبیق با هم‌پوشانی کلیدواژه پس از نرمال‌سازی متن فارسی (PersianTextNormalizer موجود) انجام می‌شود؛
/// این یک مدل NLP/LLM نیست.
/// </summary>
public static class AcademyFaqKnowledgeBase
{
    private static readonly IReadOnlyList<(string Question, string Answer)> Entries = new (string, string)[]
    {
        ("چطور دانش‌آموز جدید ثبت کنم",
         "از مسیر ثبت‌نام هنرجو (POST /api/v1/academic/enrollments/wizard یا بخش «هنرجویان» در پنل) اطلاعات فردی، دوره و شهریه را وارد کنید."),

        ("نحوه محاسبه حقوق مدرس چگونه است",
         "حقوق مدرسان بر اساس مدل پرداخت تعریف‌شده (بر جلسه یا درصدی) توسط TeacherPayrollCalculator محاسبه و در بخش «فیش حقوقی مدرسان» (Teacher Payslips) ثبت می‌شود."),

        ("چطور تخفیف اعمال کنم روی شهریه",
         "هنگام ثبت‌نام یا صدور فاکتور، فیلد تخفیف (Discount) را در فرم ثبت‌نام یا فاکتور وارد کنید؛ سقف تخفیف بر اساس تنظیمات دوره (AllowDiscount) کنترل می‌شود."),

        ("چطور غیبت هنرجو را ثبت کنم حضور و غیاب",
         "در صفحه جلسه کلاس (Attendance)، وضعیت هر هنرجو را به‌صورت حاضر/غایب/تاخیر ثبت کنید؛ سیستم ریسک ریزش را بر اساس همین داده محاسبه می‌کند."),

        ("چطور پیشنهاد تمدید دوره بدهم",
         "از مسیر GET /api/v1/academic/renewals/recommendations/{enrollmentId} پیشنهادهای تمدید رتبه‌بندی‌شده برای هر ثبت‌نام را دریافت کنید و سپس با POST /api/v1/academic/renewals/offers پیشنهاد نهایی را ثبت کنید."),

        ("چطور تداخل زمانی کلاس را بررسی کنم برنامه‌ریزی",
         "برای یافتن اسلات زمانی آزاد و بدون تداخل، از POST /api/v1/academic/scheduling/suggest-slots استفاده کنید که بر اساس برنامه واقعی استاد و اتاق پیشنهاد می‌دهد."),

        ("چطور سرنخ جدید ثبت کنم لید مشتری بالقوه",
         "سرنخ جدید را از بخش CRM (POST /api/v1/crm/leads) ثبت کنید؛ اولویت پیگیری هر سرنخ با GET /api/v1/crm/leads/{id}/score قابل مشاهده است."),

        ("گزارش مالی و شاخص‌های کلیدی عملکرد کجاست کی‌پی‌آی",
         "گزارش شاخص‌های کلیدی از GET /api/v1/analytics/kpis و خلاصه مدیریتی روزانه از GET /api/v1/analytics/manager-digest در دسترس است.")
    };

    public static IReadOnlyList<FaqAnswer> Search(string? query, double minScore = 0.15, int maxResults = 3)
    {
        var queryTokens = TokenizeAndNormalize(query);
        if (queryTokens.Count == 0)
            return Array.Empty<FaqAnswer>();

        var scored = Entries
            .Select(entry =>
            {
                var entryTokens = TokenizeAndNormalize(entry.Question + " " + entry.Answer);
                var overlap = queryTokens.Intersect(entryTokens).Count();
                var score = overlap / (double)queryTokens.Count;
                return new FaqAnswer(entry.Question, entry.Answer, Math.Round(score, 2));
            })
            .Where(r => r.Score >= minScore)
            .OrderByDescending(r => r.Score)
            .Take(maxResults)
            .ToList();

        return scored;
    }

    private static HashSet<string> TokenizeAndNormalize(string? text)
    {
        var normalized = PersianTextNormalizer.Normalize(text);
        if (string.IsNullOrEmpty(normalized))
            return new HashSet<string>();

        return normalized
            .Split(' ', StringSplitOptions.RemoveEmptyEntries)
            .Select(w => PersianTextNormalizer.NormalizeForSearch(w))
            .Where(w => w.Length > 1 && !StopWords.Contains(w))
            .ToHashSet();
    }

    // حروف اضافه/ربط پرتکرار فارسی که در تطبیق کلیدواژه نادیده گرفته می‌شوند تا تشابه کاذب ایجاد نکنند
    private static readonly HashSet<string> StopWords = new()
    {
        "است", "را", "به", "از", "با", "در", "و", "یا", "که", "این", "آن", "برای", "هر", "چند", "چگونه"
    };
}
