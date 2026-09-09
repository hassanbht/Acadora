using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AccessEventType
{
    CheckIn = 1,
    CheckOut = 2
}

public enum AccessMethod
{
    DynamicQR = 1,
    NfcCard = 2,
    ReceptionistManual = 3
}

public sealed class KioskDevice : AggregateRoot<Guid>
{
    public string DeviceIdentifier { get; private set; } = string.Empty;
    public string DeviceName { get; private set; } = string.Empty;
    public Guid BranchId { get; private set; }
    public string DeviceFingerprint { get; private set; } = string.Empty;
    public bool IsTrusted { get; private set; } = true;
    public DateTime RegisteredAtUtc { get; private set; }

    private KioskDevice() { }

    public static KioskDevice Create(
        Guid tenantId,
        string deviceIdentifier,
        string deviceName,
        Guid branchId,
        string deviceFingerprint,
        bool isTrusted = true)
    {
        return new KioskDevice
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            DeviceIdentifier = deviceIdentifier.Trim(),
            DeviceName = deviceName.Trim(),
            BranchId = branchId,
            DeviceFingerprint = deviceFingerprint.Trim(),
            IsTrusted = isTrusted,
            RegisteredAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void SetTrusted(bool trusted)
    {
        IsTrusted = trusted;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class StudentAccessEvent : AggregateRoot<Guid>
{
    public Guid StudentId { get; private set; }
    public Guid? KioskDeviceId { get; private set; }
    public Guid BranchId { get; private set; }
    public AccessEventType EventType { get; private set; }
    public AccessMethod Method { get; private set; }
    public string? AuthorizedPickupPersonName { get; private set; }
    public DateTime TimestampUtc { get; private set; }

    private StudentAccessEvent() { }

    public static StudentAccessEvent Create(
        Guid tenantId,
        Guid studentId,
        Guid branchId,
        AccessEventType eventType,
        AccessMethod method,
        Guid? kioskDeviceId = null,
        string? authorizedPickupPersonName = null)
    {
        return new StudentAccessEvent
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentId = studentId,
            BranchId = branchId,
            EventType = eventType,
            Method = method,
            KioskDeviceId = kioskDeviceId,
            AuthorizedPickupPersonName = authorizedPickupPersonName?.Trim(),
            TimestampUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class UserAccessEvent : AggregateRoot<Guid>
{
    public Guid UserId { get; private set; }
    public Guid? BranchId { get; private set; }
    public Guid? KioskDeviceId { get; private set; }
    public AccessEventType EventType { get; private set; }
    public AccessMethod Method { get; private set; }
    public DateTime TimestampUtc { get; private set; }

    private UserAccessEvent() { }

    public static UserAccessEvent Create(
        Guid tenantId,
        Guid userId,
        AccessEventType eventType,
        AccessMethod method,
        Guid? branchId = null,
        Guid? kioskDeviceId = null)
    {
        return new UserAccessEvent
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            UserId = userId,
            BranchId = branchId,
            KioskDeviceId = kioskDeviceId,
            EventType = eventType,
            Method = method,
            TimestampUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class StaffTimeLog : AggregateRoot<Guid>
{
    public Guid StaffPersonId { get; private set; }
    public DateOnly WorkDate { get; private set; }
    public DateTime ClockInUtc { get; private set; }
    public DateTime? ClockOutUtc { get; private set; }
    public int TotalDurationMinutes { get; private set; }
    public int DelayMinutes { get; private set; }
    public int OvertimeMinutes { get; private set; }

    private StaffTimeLog() { }

    public static StaffTimeLog Create(
        Guid tenantId,
        Guid staffPersonId,
        DateOnly workDate,
        DateTime clockInUtc,
        DateTime? clockOutUtc = null,
        int totalDurationMinutes = 0,
        int delayMinutes = 0,
        int overtimeMinutes = 0)
    {
        return new StaffTimeLog
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StaffPersonId = staffPersonId,
            WorkDate = workDate,
            ClockInUtc = clockInUtc,
            ClockOutUtc = clockOutUtc,
            TotalDurationMinutes = totalDurationMinutes,
            DelayMinutes = delayMinutes,
            OvertimeMinutes = overtimeMinutes,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void RecordClockOut(DateTime clockOutUtc, int totalMinutes, int overtimeMinutes)
    {
        ClockOutUtc = clockOutUtc;
        TotalDurationMinutes = totalMinutes;
        OvertimeMinutes = overtimeMinutes;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
