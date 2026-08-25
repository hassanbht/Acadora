using System.Text.Json;

namespace Acadora.Modules.Core.Domain;

public sealed class TenantSettings
{
    public string Currency { get; set; } = "IRR";
    public string WeekStartDay { get; set; } = "Saturday";
    public int AttendanceGraceMinutes { get; set; } = 15;
    public int MaxAbsencesForMakeUp { get; set; } = 2;
    public bool GalleryEnabled { get; set; } = false;
    public bool ChildPickupEnabled { get; set; } = false;
    public bool KioskEnabled { get; set; } = false;
    public bool SmsNotificationsEnabled { get; set; } = true;
    public bool PayPingEnabled { get; set; } = true;
    public string PrimaryColorHex { get; set; } = "#0D9488";

    public string Serialize() => JsonSerializer.Serialize(this);

    public static TenantSettings Deserialize(string? json)
    {
        if (string.IsNullOrWhiteSpace(json) || json == "{}")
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
