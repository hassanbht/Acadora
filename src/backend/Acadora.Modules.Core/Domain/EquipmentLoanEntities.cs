using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum AssetLoanStatus
{
    Active = 1,     // در دست امانت‌گیرنده
    Returned = 2,   // استرداد شده
    Overdue = 3,    // دارای دیرکرد
    Damaged = 4,    // آسیب‌دیده
    Lost = 5        // مفقود شده
}

public sealed class EquipmentAsset : AggregateRoot<Guid>
{
    public string AssetCode { get; private set; } = string.Empty;
    public string Name { get; private set; } = string.Empty;
    public string Category { get; private set; } = string.Empty; // e.g. "DrawingTablet", "GraphicPen", "MusicalInstrument", "Laptop"
    public string? SerialNumber { get; private set; }
    public bool IsAvailable { get; private set; } = true;
    public Money DailyOverdueFine { get; private set; } = Money.Zero;

    private EquipmentAsset() { }

    public static EquipmentAsset Create(
        Guid tenantId,
        string assetCode,
        string name,
        string category,
        Money dailyOverdueFine,
        string? serialNumber = null)
    {
        return new EquipmentAsset
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            AssetCode = assetCode.Trim().ToUpperInvariant(),
            Name = name.Trim(),
            Category = category.Trim(),
            DailyOverdueFine = dailyOverdueFine,
            SerialNumber = serialNumber?.Trim(),
            IsAvailable = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void MarkBorrowed()
    {
        IsAvailable = false;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public void MarkReturned()
    {
        IsAvailable = true;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed class EquipmentLoanRecord : AggregateRoot<Guid>
{
    public Guid AssetId { get; private set; }
    public Guid BorrowerPersonId { get; private set; }
    public DateOnly BorrowedDate { get; private set; }
    public DateOnly DueDate { get; private set; }
    public DateOnly? ReturnedDate { get; private set; }
    public Money DepositAmount { get; private set; } = Money.Zero;
    public Money OverdueFinePaid { get; private set; } = Money.Zero;
    public AssetLoanStatus Status { get; private set; } = AssetLoanStatus.Active;

    private EquipmentLoanRecord() { }

    public static Result<EquipmentLoanRecord> Create(
        Guid tenantId,
        Guid assetId,
        Guid borrowerPersonId,
        DateOnly borrowedDate,
        DateOnly dueDate,
        Money depositAmount)
    {
        if (dueDate < borrowedDate)
        {
            return Error.Validation("loan.invalid_due_date", "تاریخ بازگشت نمی‌تواند قبل از تاریخ امانت باشد");
        }

        return new EquipmentLoanRecord
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            AssetId = assetId,
            BorrowerPersonId = borrowerPersonId,
            BorrowedDate = borrowedDate,
            DueDate = dueDate,
            DepositAmount = depositAmount,
            Status = AssetLoanStatus.Active,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public Result<Money> CompleteReturn(DateOnly returnDate, Money dailyFine)
    {
        ReturnedDate = returnDate;
        Status = AssetLoanStatus.Returned;
        UpdatedAtUtc = DateTime.UtcNow;

        if (returnDate > DueDate)
        {
            var overdueDays = returnDate.DayNumber - DueDate.DayNumber;
            var totalFineRials = overdueDays * dailyFine.Rials;
            OverdueFinePaid = Money.FromRials(totalFineRials);
        }
        else
        {
            OverdueFinePaid = Money.Zero;
        }

        return Result<Money>.Success(OverdueFinePaid);
    }
}
