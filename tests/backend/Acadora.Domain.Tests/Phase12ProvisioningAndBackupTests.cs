using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase12ProvisioningAndBackupTests
{
    private readonly AppDbContext _db;
    private readonly IClock _clock;

    private readonly TenantContext _tenantContext;

    public Phase12ProvisioningAndBackupTests()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;

        _tenantContext = new TenantContext { TenantId = Guid.Empty, IsSystemContext = true }; // Phase 1: provisioning must opt in to the filter bypass explicitly
        _clock = new FakeClock();
        _db = new AppDbContext(options, _tenantContext, _clock);
    }

    [Fact]
    public async Task TenantDatabaseProvisioner_ProvisionsTenant_WithCentralBranchRolesAndOwnerLogin()
    {
        var provisioner = new TenantDatabaseProvisioner(_db, _clock, new PasswordHasher());

        var result = await provisioner.ProvisionTenantAsync(
            tenantName: "آکادمی هنر و انیمیشن مهرگان",
            slug: "mehregan",
            ownerFullName: "سامان بهرامی",
            ownerMobile: "09123334455",
            ownerEmail: "info@mehregan.ir");

        Assert.True(result.IsSuccess);
        Assert.NotEqual(Guid.Empty, result.TenantId);
        Assert.Equal("آکادمی هنر و انیمیشن مهرگان", result.TenantName);
        Assert.Equal(8, result.SeededRolesCount);

        // Verify Database Persistence
        var tenant = await _db.Tenants.FirstOrDefaultAsync(t => t.Id == result.TenantId);
        Assert.NotNull(tenant);

        var branch = await _db.Branches.FirstOrDefaultAsync(b => b.TenantId == result.TenantId);
        Assert.NotNull(branch);
        Assert.Equal("شعبه مرکزی", branch.Name);

        var rooms = await _db.Rooms.Where(r => r.TenantId == result.TenantId).ToListAsync();
        Assert.Equal(2, rooms.Count);

        var roles = await _db.Roles.Where(r => r.TenantId == result.TenantId).ToListAsync();
        Assert.Equal(8, roles.Count);

        // Owner must be able to log in via OTP right after onboarding — verify-otp resolves by mobile phone
        // + an existing AppUser row, so provisioning without one would leave the owner permanently locked out.
        var ownerPerson = await _db.Persons.FirstOrDefaultAsync(p => p.Id == result.OwnerPersonId);
        Assert.NotNull(ownerPerson);
        Assert.Equal("09123334455", ownerPerson!.MobilePhone!.Value);

        var ownerUser = await _db.Users.FirstOrDefaultAsync(u => u.Id == result.OwnerUserId);
        Assert.NotNull(ownerUser);
        Assert.Equal(result.OwnerPersonId, ownerUser!.PersonId);
        var ownerRole = roles.First(r => r.Name == "AcademyOwner");
        Assert.Contains(ownerRole.Id, ownerUser.RoleIds);
        Assert.Contains(branch.Id, ownerUser.AssignedBranchIds);
    }

    [Fact]
    public async Task TenantBackupEngine_GeneratesSignedManifest_WithVerifiedSha256Checksum()
    {
        var tenantId = Guid.NewGuid();
        _tenantContext.TenantId = tenantId; // Set active tenant context
        var backupEngine = new TenantBackupEngine(_db);

        // Seed some sample data
        var person = Person.Create(tenantId, "آوا", "کاظمی", PersonType.Student, PhoneNumber.Create("09121112233").Value).Value;
        _db.Persons.Add(person);

        var student = StudentProfile.Create(tenantId, person.Id, StudentStatus.Active, MediaConsentScope.FullMarketing, "دبستان اندیشه", "پنجم").Value;
        _db.StudentProfiles.Add(student);
        await _db.SaveChangesAsync();

        var manifest = await backupEngine.CreateIsolatedBackupArchiveAsync(tenantId);

        Assert.NotNull(manifest);
        Assert.Equal(tenantId, manifest.TenantId);
        Assert.Equal(1, manifest.StudentsCount);
        Assert.False(string.IsNullOrWhiteSpace(manifest.Sha256Checksum));

        var isValid = TenantBackupEngine.VerifyBackupIntegrity(manifest);
        Assert.True(isValid);
    }

    private class FakeClock : IClock
    {
        public DateTime UtcNow => new(2026, 8, 26, 12, 0, 0, DateTimeKind.Utc);
    }
}
