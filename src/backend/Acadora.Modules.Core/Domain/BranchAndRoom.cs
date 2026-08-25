using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class Branch : AggregateRoot<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public string? Address { get; private set; }
    public string? Phone { get; private set; }
    public string? Email { get; private set; }
    public Guid? ManagerPersonId { get; private set; }
    public bool IsActive { get; private set; } = true;

    private readonly List<Room> _rooms = new();
    public IReadOnlyCollection<Room> Rooms => _rooms.AsReadOnly();

    internal Branch() { }

    public Branch(
        Guid tenantId,
        string name,
        string code,
        string? address = null,
        string? phone = null,
        string? email = null,
        Guid? managerPersonId = null)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        Name = name.Trim();
        Code = code.Trim().ToUpperInvariant();
        Address = address?.Trim();
        Phone = phone?.Trim();
        Email = email?.Trim().ToLowerInvariant();
        ManagerPersonId = managerPersonId;
        IsActive = true;
        CreatedAtUtc = DateTime.UtcNow;
    }

    public static Result<Branch> Create(
        Guid tenantId,
        string name,
        string code,
        string? address = null,
        string? phone = null,
        string? email = null,
        Guid? managerPersonId = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("branch.name_empty", "نام شعبه الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("branch.code_empty", "کد شعبه الزامی است");

        return new Branch(tenantId, name, code, address, phone, email, managerPersonId);
    }

    public Result Update(
        string name,
        string code,
        string? address,
        string? phone,
        string? email,
        Guid? managerPersonId)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("branch.name_empty", "نام شعبه الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("branch.code_empty", "کد شعبه الزامی است");

        Name = name.Trim();
        Code = code.Trim().ToUpperInvariant();
        Address = address?.Trim();
        Phone = phone?.Trim();
        Email = email?.Trim().ToLowerInvariant();
        ManagerPersonId = managerPersonId;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public Result<Room> AddRoom(string name, string code, int capacity, RoomType roomType = RoomType.Standard)
    {
        var roomResult = Room.Create(TenantId, Id, name, code, capacity, roomType);
        if (roomResult.IsFailure)
            return roomResult.Error;

        _rooms.Add(roomResult.Value);
        return roomResult.Value;
    }
}

public enum RoomType
{
    Standard = 1,
    ComputerLab = 2,
    ArtStudio = 3,
    MusicRoom = 4,
    Workshop = 5
}

public sealed class Room : Entity<Guid>
{
    public Guid BranchId { get; private set; }
    public string Name { get; private set; } = string.Empty;
    public string Code { get; private set; } = string.Empty;
    public int Capacity { get; private set; }
    public RoomType Type { get; private set; } = RoomType.Standard;
    public bool IsActive { get; private set; } = true;

    internal Room() { }

    internal Room(Guid tenantId, Guid branchId, string name, string code, int capacity, RoomType type)
    {
        Id = Guid.NewGuid();
        TenantId = tenantId;
        BranchId = branchId;
        Name = name.Trim();
        Code = code.Trim().ToUpperInvariant();
        Capacity = capacity;
        Type = type;
        IsActive = true;
        CreatedAtUtc = DateTime.UtcNow;
    }

    public static Result<Room> Create(
        Guid tenantId,
        Guid branchId,
        string name,
        string code,
        int capacity,
        RoomType type = RoomType.Standard)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("room.name_empty", "نام اتاق الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("room.code_empty", "کد اتاق الزامی است");
        if (capacity <= 0)
            return Error.Validation("room.invalid_capacity", "ظرفیت اتاق باید بزرگتر از صفر باشد");

        return new Room(tenantId, branchId, name, code, capacity, type);
    }

    public Result Update(string name, string code, int capacity, RoomType type)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("room.name_empty", "نام اتاق الزامی است");
        if (string.IsNullOrWhiteSpace(code))
            return Error.Validation("room.code_empty", "کد اتاق الزامی است");
        if (capacity <= 0)
            return Error.Validation("room.invalid_capacity", "ظرفیت اتاق باید بزرگتر از صفر باشد");

        Name = name.Trim();
        Code = code.Trim().ToUpperInvariant();
        Capacity = capacity;
        Type = type;
        UpdatedAtUtc = DateTime.UtcNow;

        return Result.Success();
    }

    public void SetStatus(bool isActive)
    {
        IsActive = isActive;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}
