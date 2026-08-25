using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase0And1Tests
{
    [Fact]
    public void Tenant_CreateAndUpdate_EnforcesInvariantsAndSettings()
    {
        var settings = new TenantSettings
        {
            AttendanceGraceMinutes = 20,
            GalleryEnabled = true,
            ChildPickupEnabled = true
        };

        var tenantResult = Tenant.Create(
            name: "آموزشگاه هنر معاصر",
            slug: "contemporary-art",
            displayName: "موسسه هنرهای تجسمی معاصر",
            contactPhone: "02188990011",
            contactEmail: "info@art.ir",
            address: "خیابان کریمخان",
            initialSettings: settings
        );

        Assert.True(tenantResult.IsSuccess);
        var tenant = tenantResult.Value;

        Assert.Equal("contemporary-art", tenant.Slug);
        Assert.Equal(TenantStatus.Active, tenant.Status);
        Assert.True(tenant.IsActive());
        Assert.True(tenant.Settings.GalleryEnabled);
        Assert.Equal(20, tenant.Settings.AttendanceGraceMinutes);

        // Update profile
        var updateResult = tenant.UpdateProfile(
            name: "آموزشگاه هنر معاصر نوین",
            displayName: "موسسه هنرهای تجسمی نوین",
            contactPhone: "02188990022",
            contactEmail: "contact@art.ir",
            address: "خیابان نجات‌اللهی",
            logoUrl: "https://art.ir/logo.png"
        );

        Assert.True(updateResult.IsSuccess);
        Assert.Equal("آموزشگاه هنر معاصر نوین", tenant.Name);
        Assert.Equal("https://art.ir/logo.png", tenant.LogoUrl);

        // Suspend tenant
        tenant.SetStatus(TenantStatus.Suspended);
        Assert.Equal(TenantStatus.Suspended, tenant.Status);
        Assert.False(tenant.IsActive());
    }

    [Fact]
    public void Branch_And_Room_EnforcesCapacityAndStatus()
    {
        var tenantId = Guid.NewGuid();
        var branchResult = Branch.Create(tenantId, "شعبه شرق", "BR-EAST", "تهرانپارس", "02177889900");
        Assert.True(branchResult.IsSuccess);
        var branch = branchResult.Value;

        // Valid room creation
        var roomResult = branch.AddRoom("سایت کامپیوتر ۱", "R-101", 15, RoomType.ComputerLab);
        Assert.True(roomResult.IsSuccess);
        var room = roomResult.Value;
        Assert.Equal(15, room.Capacity);
        Assert.Equal(RoomType.ComputerLab, room.Type);
        Assert.True(room.IsActive);

        // Invalid room capacity (must be > 0)
        var invalidRoom = branch.AddRoom("اتاق نامعتبر", "R-000", 0, RoomType.Standard);
        Assert.True(invalidRoom.IsFailure);
        Assert.Equal("room.invalid_capacity", invalidRoom.Error.Code);

        // Deactivate room
        room.SetStatus(false);
        Assert.False(room.IsActive);
    }

    [Fact]
    public void AppRole_And_Permissions_CatalogAndSystemRoles()
    {
        var tenantId = Guid.NewGuid();
        var systemRoles = AppRole.CreateDefaultSystemRoles(tenantId);

        Assert.NotEmpty(systemRoles);
        Assert.Contains(systemRoles, r => r.Name == "AcademyOwner");
        Assert.Contains(systemRoles, r => r.Name == "Teacher");
        Assert.Contains(systemRoles, r => r.Name == "Receptionist");

        var owner = systemRoles.First(r => r.Name == "AcademyOwner");
        Assert.True(owner.IsSystemRole);
        Assert.Contains("*", owner.Permissions);

        // Custom Role
        var customRoleResult = AppRole.CreateCustom(tenantId, "LabSupervisor", "سرپرست کارگاه‌ها", "مسئول تجهیزات",
            [ AppPermissions.RoomsRead, AppPermissions.RoomsManage ]);

        Assert.True(customRoleResult.IsSuccess);
        var customRole = customRoleResult.Value;
        Assert.False(customRole.IsSystemRole);
        Assert.Equal(2, customRole.Permissions.Count);

        customRole.AddPermission(AppPermissions.ClassesRead);
        Assert.Equal(3, customRole.Permissions.Count);
        Assert.Contains(AppPermissions.ClassesRead, customRole.Permissions);

        customRole.RemovePermission(AppPermissions.RoomsManage);
        Assert.DoesNotContain(AppPermissions.RoomsManage, customRole.Permissions);
    }

    [Fact]
    public void PasswordHasher_HashesAndVerifiesCorrectly()
    {
        var hasher = new PasswordHasher();
        var password = "SecureAcademyPassword1405!";

        var hash1 = hasher.HashPassword(password);
        var hash2 = hasher.HashPassword(password);

        // Salt uniqueness
        Assert.NotEqual(hash1, hash2);

        // Verification
        Assert.True(hasher.VerifyPassword(password, hash1));
        Assert.True(hasher.VerifyPassword(password, hash2));
        Assert.False(hasher.VerifyPassword("WrongPassword", hash1));
        Assert.False(hasher.VerifyPassword("", hash1));
    }

    [Fact]
    public void TenantContext_EnforcesPermissionsAndBranchAccessScoping()
    {
        var branch1 = Guid.NewGuid();
        var branch2 = Guid.NewGuid();

        // 1. AcademyOwner -> Unrestricted
        var ownerContext = new TenantContext
        {
            TenantId = Guid.NewGuid(),
            UserId = Guid.NewGuid(),
            Username = "owner",
            Roles = new HashSet<string> { "AcademyOwner" }
        };

        Assert.True(ownerContext.HasPermission(AppPermissions.FinanceRefund));
        Assert.True(ownerContext.CanAccessBranch(branch1));
        Assert.True(ownerContext.CanAccessBranch(branch2));

        // 2. Branch Manager -> Restricted to Branch 1
        var branchManagerContext = new TenantContext
        {
            TenantId = Guid.NewGuid(),
            UserId = Guid.NewGuid(),
            Username = "manager_br1",
            Roles = new HashSet<string> { "BranchManager" },
            Permissions = new HashSet<string> { AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize },
            AllowedBranchIds = new HashSet<Guid> { branch1 }
        };

        Assert.True(branchManagerContext.HasPermission(AppPermissions.AttendanceMark));
        Assert.False(branchManagerContext.HasPermission(AppPermissions.FinanceRefund));
        Assert.True(branchManagerContext.CanAccessBranch(branch1));
        Assert.False(branchManagerContext.CanAccessBranch(branch2));
    }

    [Fact]
    public void AuditLogEntry_CreatesAuditRecordCorrectly()
    {
        var tenantId = Guid.NewGuid();
        var actorUserId = Guid.NewGuid();

        var auditLog = AuditLogEntry.Create(
            tenantId,
            actorUserId,
            "admin_user",
            "RoleAssigned",
            "AppUser",
            "User-12345",
            oldValuesJson: "{\"roles\":[\"Teacher\"]}",
            newValuesJson: "{\"roles\":[\"Teacher\",\"BranchManager\"]}",
            reason: "ارتقا به مدیر شعبه جدید",
            clientIp: "192.168.1.100"
        );

        Assert.Equal(tenantId, auditLog.TenantId);
        Assert.Equal("admin_user", auditLog.ActorUsername);
        Assert.Equal("RoleAssigned", auditLog.Action);
        Assert.Equal("AppUser", auditLog.EntityName);
        Assert.Equal("User-12345", auditLog.EntityId);
        Assert.Contains("BranchManager", auditLog.NewValuesJson);
    }
}
