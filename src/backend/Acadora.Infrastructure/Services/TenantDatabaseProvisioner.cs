using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Infrastructure.Services;

public sealed class ProvisioningResult
{
    public Guid TenantId { get; set; }
    public string TenantName { get; set; } = string.Empty;
    public Guid CentralBranchId { get; set; }
    public Guid OwnerPersonId { get; set; }
    public Guid OwnerUserId { get; set; }
    public int SeededRolesCount { get; set; }
    public bool IsSuccess { get; set; }
    public string? Message { get; set; }
}

public sealed class TenantDatabaseProvisioner
{
    private readonly AppDbContext _db;
    private readonly IClock _clock;
    private readonly IPasswordHasher _hasher;

    public TenantDatabaseProvisioner(AppDbContext db, IClock clock, IPasswordHasher hasher)
    {
        _db = db;
        _clock = clock;
        _hasher = hasher;
    }

    public async Task<ProvisioningResult> ProvisionTenantAsync(
        string tenantName,
        string slug,
        string ownerFullName,
        string ownerMobile,
        string ownerEmail,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(tenantName))
            throw new ArgumentException("نام موسسه یا آموزشگاه الزامی است", nameof(tenantName));

        var existingTenant = await _db.Tenants
            .FirstOrDefaultAsync(t => t.Slug == slug.Trim().ToLowerInvariant(), cancellationToken);

        if (existingTenant != null)
        {
            return new ProvisioningResult
            {
                TenantId = existingTenant.Id,
                TenantName = existingTenant.Name,
                IsSuccess = false,
                Message = "آموزشگاه با این شناسه یکتا قبلاً ثبت شده است"
            };
        }

        // 1. Create Tenant
        var tenantResult = Tenant.Create(
            tenantName.Trim(),
            slug.Trim().ToLowerInvariant(),
            displayName: tenantName.Trim(),
            contactPhone: ownerMobile,
            contactEmail: ownerEmail);

        if (tenantResult.IsFailure)
            throw new InvalidOperationException(tenantResult.Error.Message);

        var tenant = tenantResult.Value;
        _db.Tenants.Add(tenant);

        // 2. Create Central Branch
        var centralBranchResult = Branch.Create(
            tenant.Id,
            name: "شعبه مرکزی",
            code: "BR-01",
            address: "خیابان ولیعصر، بالاتر از میدان ونک، پلاک ۱",
            phone: "02188889999");

        if (centralBranchResult.IsFailure)
            throw new InvalidOperationException(centralBranchResult.Error.Message);

        var centralBranch = centralBranchResult.Value;
        _db.Branches.Add(centralBranch);

        // 3. Create Standard Rooms in Central Branch
        var room1 = Room.Create(tenant.Id, centralBranch.Id, "کارگاه هنر و خلاقیت شماره ۱", "RM-01", 15, RoomType.ArtStudio).Value;
        var room2 = Room.Create(tenant.Id, centralBranch.Id, "آزمایشگاه کامپیوتر و انیمیشن", "RM-02", 20, RoomType.ComputerLab).Value;
        _db.Rooms.AddRange(room1, room2);

        // 4. Create Owner Person
        var ownerPhoneResult = PhoneNumber.Create(ownerMobile);
        if (ownerPhoneResult.IsFailure)
            throw new InvalidOperationException(ownerPhoneResult.Error.Message);

        var ownerPersonResult = Person.Create(
            tenant.Id,
            firstName: ownerFullName.Split(' ').FirstOrDefault() ?? "مدیر",
            lastName: ownerFullName.Split(' ').Skip(1).FirstOrDefault() ?? "آموزشگاه",
            type: PersonType.Staff,
            mobilePhone: ownerPhoneResult.Value,
            email: ownerEmail);

        if (ownerPersonResult.IsFailure)
            throw new InvalidOperationException(ownerPersonResult.Error.Message);

        var ownerPerson = ownerPersonResult.Value;
        _db.Persons.Add(ownerPerson);

        // 5. Create Standard Roles & Permissions
        var roles = AppRole.CreateDefaultSystemRoles(tenant.Id);
        _db.Roles.AddRange(roles);

        // 6. Create the owner's login account — OTP login (POST /auth/verify-otp) resolves purely
        // by mobile phone + an existing AppUser row, so without this the owner could never log in.
        var ownerRole = roles.First(r => r.Name == "AcademyOwner");
        var temporaryPassword = Convert.ToHexString(Guid.NewGuid().ToByteArray());
        var ownerUserResult = AppUser.Create(
            tenant.Id,
            ownerPerson.Id,
            username: ownerPhoneResult.Value.Value,
            passwordHash: _hasher.HashPassword(temporaryPassword),
            email: ownerEmail,
            roleIds: [ownerRole.Id],
            assignedBranchIds: [centralBranch.Id]);

        if (ownerUserResult.IsFailure)
            throw new InvalidOperationException(ownerUserResult.Error.Message);

        var ownerUser = ownerUserResult.Value;
        _db.Users.Add(ownerUser);

        await _db.SaveChangesAsync(cancellationToken);

        return new ProvisioningResult
        {
            TenantId = tenant.Id,
            TenantName = tenant.Name,
            CentralBranchId = centralBranch.Id,
            OwnerPersonId = ownerPerson.Id,
            OwnerUserId = ownerUser.Id,
            SeededRolesCount = roles.Count,
            IsSuccess = true,
            Message = "تننت و شعبه مرکزی با موفقیت راه‌اندازی و مقداردهی اولیه شدند"
        };
    }
}
