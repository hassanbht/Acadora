using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Infrastructure.Persistence;

public static class DbSeeder
{
    public static readonly Guid DemoTenantId = Guid.Parse("11111111-1111-1111-1111-111111111111");
    public static readonly Guid DemoUserId = Guid.Parse("22222222-2222-2222-2222-222222222222");

    public static async Task SeedAsync(AppDbContext db, IPasswordHasher hasher)
    {
        if (!db.Database.IsInMemory())
        {
            try
            {
                await db.Database.ExecuteSqlRawAsync($"SET app.tenant_id = '{DemoTenantId}';");
            }
            catch
            {
                // Ignored if raw SQL is not supported or already set
            }
        }

        // 1. Tenant
        var tenant = await db.Tenants.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == DemoTenantId);
        if (tenant == null)
        {
            tenant = Tenant.Create(
                "آموزشگاه هنرهای تجسمی سیب",
                "seeb",
                "آموزشگاه هنرهای تجسمی سیب",
                "01333525734",
                "[EMAIL_ADDRESS]"
            ).Value;

            typeof(Entity<Guid>).GetProperty("Id")!.SetValue(tenant, DemoTenantId);
            typeof(Entity<Guid>).GetProperty("TenantId")!.SetValue(tenant, DemoTenantId);
            db.Tenants.Add(tenant);
            await db.SaveChangesAsync();
        }

        // 2. Branch & Rooms
        var branch = await db.Branches.IgnoreQueryFilters().FirstOrDefaultAsync(b => b.TenantId == DemoTenantId);
        if (branch == null)
        {
            branch = Branch.Create(DemoTenantId, "شعبه مرکزی", "BR-01", "رشت ،بلوار معلم ،ساختمان سیلور ،طبقه دوم", "01333525734").Value;
            db.Branches.Add(branch);
            await db.SaveChangesAsync();
        }
        
        await db.SaveChangesAsync();

        // 3. Roles
        var existingRoles = await db.Roles.IgnoreQueryFilters()
            .Where(r => r.TenantId == DemoTenantId)
            .ToListAsync();

        var systemRoles = AppRole.CreateDefaultSystemRoles(DemoTenantId);
        foreach (var sysRole in systemRoles)
        {
            if (!existingRoles.Any(r => r.Name.Equals(sysRole.Name, StringComparison.OrdinalIgnoreCase)))
            {
                db.Roles.Add(sysRole);
            }
        }
        await db.SaveChangesAsync();

        var adminRole = await db.Roles.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DemoTenantId && r.Name == "AcademyOwner")
            ?? db.Roles.Local.FirstOrDefault(r => r.TenantId == DemoTenantId && r.Name == "AcademyOwner");

        // 4. Permanent Admin Person & User
        var adminUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.Username.ToLower() == "admin");
        if (adminUser == null)
        {
            var adminPerson = await db.Persons.IgnoreQueryFilters().FirstOrDefaultAsync(p => p.TenantId == DemoTenantId && p.Type == PersonType.Staff);
            if (adminPerson == null)
            {
                adminPerson = Person.Create(DemoTenantId, "مدیر کل سامانه", "(Admin)", PersonType.Staff, PhoneNumber.Create("09123456789").Value).Value;
                db.Persons.Add(adminPerson);
                await db.SaveChangesAsync();
            }

            var passwordHash = hasher.HashPassword("Admin@123456");
            var user = AppUser.Create(DemoTenantId, adminPerson.Id, "admin", passwordHash, "admin@acadora.ir", new[] { adminRole!.Id }, new[] { branch.Id }).Value;
            typeof(Entity<Guid>).GetProperty("Id")!.SetValue(user, DemoUserId);
            db.Users.Add(user);
            await db.SaveChangesAsync();
        }

        // 5. Heal users without roles
        var allRoles = await db.Roles.IgnoreQueryFilters()
            .Where(r => r.TenantId == DemoTenantId && r.DeletedAtUtc == null)
            .ToListAsync();
        var studentRole = allRoles.FirstOrDefault(r => r.Name.Equals("Student", StringComparison.OrdinalIgnoreCase));
        var guardianRole = allRoles.FirstOrDefault(r => r.Name.Equals("Guardian", StringComparison.OrdinalIgnoreCase));
        var teacherRoleObj = allRoles.FirstOrDefault(r => r.Name.Equals("Teacher", StringComparison.OrdinalIgnoreCase));

        var usersWithoutRoles = await db.Users.IgnoreQueryFilters()
            .Where(u => u.TenantId == DemoTenantId && u.RoleIds.Count == 0 && u.DeletedAtUtc == null)
            .ToListAsync();

        if (usersWithoutRoles.Count > 0)
        {
            var personIds = usersWithoutRoles.Select(u => u.PersonId).ToList();
            var persons = await db.Persons.IgnoreQueryFilters()
                .Where(p => personIds.Contains(p.Id))
                .ToDictionaryAsync(p => p.Id);

            foreach (var user in usersWithoutRoles)
            {
                if (persons.TryGetValue(user.PersonId, out var person))
                {
                    if (person.Type == PersonType.Student && studentRole != null)
                    {
                        user.AssignRoles([studentRole.Id]);
                    }
                    else if (person.Type == PersonType.Guardian && guardianRole != null)
                    {
                        user.AssignRoles([guardianRole.Id]);
                    }
                    else if (person.Type == PersonType.Teacher && teacherRoleObj != null)
                    {
                        user.AssignRoles([teacherRoleObj.Id]);
                    }
                }
            }
            await db.SaveChangesAsync();
        }        
    }
}
