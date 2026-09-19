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

    // Audience / Branding Title (هنرجو، دانش‌آموز، زبان‌آموز، کارآموز، و ...)
    public string AudienceTitle { get; set; } = "هنرجو";

    // Academy Bank Card and Payment Account Details
    public TenantBankCardConfig BankCard { get; set; } = new();

    // POS Terminals
    public List<TenantPosTerminalConfig> PosTerminals { get; set; } = new();

    // Cashier Settlements (ثبت و بستن صندوق روزانه شعب)
    public List<TenantCashierSettlementRecord> CashierSettlements { get; set; } = new();

    // SMS Notifications
    public bool NotifyParentsOnAbsence { get; set; } = true;
    public bool NotifyParentsOnLateCheckin { get; set; } = true;
    public bool NotifyParentsOnChildPickup { get; set; } = true;
    public bool NotifyParentsOnInvoiceIssued { get; set; } = true;

    // Online Classroom (Jitsi Meet) Config
    public TenantOnlineClassroomConfig OnlineClassroom { get; set; } = new();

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

public sealed class TenantBankCardConfig
{
    public string InstitutionTitle { get; set; } = "آموزشگاه هنرهای تجسمی سیب";
    public string BankName { get; set; } = "بانک ملت";
    public string CardNumber { get; set; } = "۶۳۹۶۰۷۱۲۳۳۴۳۰۰۰۸";
    public string AccountHolderName { get; set; } = "ژیلا محمدی";
    public string ShabaNumber { get; set; } = "IR880120000000019284729101";
    public string AccountNumber { get; set; } = "۱۹۲۸۴۷۲۹۱۰۱";
    public string AcademicYear { get; set; } = "سال تحصیلی ۱۴۰۴ - ۱۴۰۵";
    public string DepositNote { get; set; } = "لطفاً پس از واریز کارت به کارت یا ساتنا/پایا، شماره پیگیری یا عکس فیش را ثبت فرمایید.";
    public bool IsEnabled { get; set; } = true;
}

public sealed class TenantOnlineClassroomConfig
{
    public bool IsEnabled { get; set; } = true;
    public string ServerUrl { get; set; } = "https://meet.jit.si";
    public string? AppId { get; set; }
    public string? ApiKey { get; set; }
    public string? JwtSecret { get; set; }
    public bool RequireToken { get; set; } = false;
    public bool DefaultMuted { get; set; } = true;
    public bool DefaultVideoOff { get; set; } = false;
    public bool WhiteboardRecordingEnabled { get; set; } = true;
}



public sealed class TenantPosTerminalConfig
{
    public string Id { get; set; } = Guid.NewGuid().ToString();
    public string Title { get; set; } = string.Empty;
    public string BankName { get; set; } = string.Empty;
    public string MerchantId { get; set; } = string.Empty;
    public string TerminalId { get; set; } = string.Empty;
    public string BranchId { get; set; } = string.Empty;
    public string BranchName { get; set; } = string.Empty;
    public string AccountNumber { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;
}

public sealed class TenantCashierSettlementRecord
{
    public string Id { get; set; } = Guid.NewGuid().ToString();
    public string CashierName { get; set; } = string.Empty;
    public string BranchId { get; set; } = string.Empty;
    public string BranchName { get; set; } = string.Empty;
    public string JalaliDate { get; set; } = string.Empty;
    public long CashAmountRials { get; set; }
    public long PosAmountRials { get; set; }
    public long CardToCardAmountRials { get; set; }
    public long ExpectedTotalRials { get; set; }
    public long ActualSubmittedRials { get; set; }
    public long DiscrepancyRials { get; set; }
    public string Status { get; set; } = "pending"; // "pending", "approved", "discrepancy"
    public string? ManagerNote { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
}
