using System.Text.Json;

namespace Acadora.Modules.Core.Domain;

public enum AttendanceChannelType
{
    TeacherApp = 1,   // ثبت از طریق اپلیکیشن استاد (آفلاین-فرست)
    Reception = 2,    // ثبت از طریق پنل منشی و پذیرش
    SelfCheckin = 3   // ثبت خودکار توسط هنرجو از طریق اپلیکیشن
}

public sealed class TenantSettings
{
    // General
    public string Currency { get; set; } = "IRR"; // IRR (ریال)
    public int WeekStartDay { get; set; } = 6;     // 6 = شنبه (Saturday in Persian Calendar)
    public string TimeZone { get; set; } = "Asia/Tehran";

    // Attendance & Grace Period
    public int AttendanceGraceMinutes { get; set; } = 15; // فرجه تأخیر مجاز به دقیقه

    // Configurable Attendance Channels (می‌توان هر کدام را فعال/غیرفعال یا چندگانه انتخاب کرد)
    public List<AttendanceChannelType> EnabledAttendanceChannels { get; set; } = new()
    {
        AttendanceChannelType.TeacherApp,
        AttendanceChannelType.Reception
    };

    public bool IsAttendanceChannelAllowed(AttendanceChannelType channel) =>
        EnabledAttendanceChannels.Contains(channel);

    // Makeups
    public int MaxMakeupsPerTerm { get; set; } = 2;       // حداکثر تعداد جلسات جبرانی در هر ترم
    public int MakeupTokenValidityDays { get; set; } = 45; // مدت اعتبار درخواست جلسه جبرانی به روز

    // Feature Flags
    public bool GalleryEnabled { get; set; } = true;
    public bool ChildPickupEnabled { get; set; } = true;
    public bool SmsEnabled { get; set; } = true;
    public bool PayPingEnabled { get; set; } = true;

    // SMS Notifications
    public bool NotifyParentsOnAbsence { get; set; } = true;
    public bool NotifyParentsOnLateCheckin { get; set; } = true;
    public bool NotifyParentsOnChildPickup { get; set; } = true;
    public bool NotifyParentsOnInvoiceIssued { get; set; } = true;

    public string Serialize() => JsonSerializer.Serialize(this);

    public static TenantSettings Deserialize(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
            return new TenantSettings();

        try
        {
            return JsonSerializer.Deserialize<TenantSettings>(json) ?? new TenantSettings();
        }
        catch
        {
            return new TenantSettings();
        }
    }
}
