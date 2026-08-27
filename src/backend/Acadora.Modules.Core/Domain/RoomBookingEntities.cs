using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum RoomBookingPurpose
{
    RegularClass = 1,
    Workshop = 2,
    PrivateSession = 3,
    TeacherRehearsal = 4,
    Exam = 5
}

public sealed class RoomBooking : AggregateRoot<Guid>
{
    public Guid RoomId { get; private set; }
    public Guid BranchId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public Guid ReservedByStaffId { get; private set; }
    public DateTime StartTimeUtc { get; private set; }
    public DateTime EndTimeUtc { get; private set; }
    public RoomBookingPurpose Purpose { get; private set; } = RoomBookingPurpose.RegularClass;
    public bool IsConfirmed { get; private set; } = true;
    public string? Notes { get; private set; }

    private RoomBooking() { }

    public static Result<RoomBooking> Book(
        Guid tenantId,
        Guid roomId,
        Guid branchId,
        string title,
        Guid reservedByStaffId,
        DateTime startTimeUtc,
        DateTime endTimeUtc,
        RoomBookingPurpose purpose = RoomBookingPurpose.RegularClass,
        string? notes = null)
    {
        if (tenantId == Guid.Empty)
            return Error.Validation("booking.tenant_empty", "شناسه آموزشگاه الزامی است");
        if (roomId == Guid.Empty)
            return Error.Validation("booking.room_empty", "شناسه اتاق الزامی است");
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("booking.title_empty", "عنوان رزرو الزامی است");
        if (endTimeUtc <= startTimeUtc)
            return Error.Validation("booking.invalid_time", "زمان پایان باید بعد از زمان شروع باشد");

        return new RoomBooking
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            RoomId = roomId,
            BranchId = branchId,
            Title = title.Trim(),
            ReservedByStaffId = reservedByStaffId,
            StartTimeUtc = startTimeUtc,
            EndTimeUtc = endTimeUtc,
            Purpose = purpose,
            IsConfirmed = true,
            Notes = notes?.Trim(),
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
