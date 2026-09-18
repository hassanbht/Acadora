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
                "آموزشگاه تخصصی هنر و انیمیشن آکادورا",
                "acadora-central",
                "آکادورا شعبه مرکزی",
                "02188881000",
                "info@acadora.ir"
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
            branch = Branch.Create(DemoTenantId, "شعبه مرکزی ونک", "BR-01", "تهران، میدان ونک، ملاصدرا", "02188881000").Value;
            db.Branches.Add(branch);
            await db.SaveChangesAsync();
        }

        var room1 = await db.Rooms.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DemoTenantId && r.Code == "RM-01");
        if (room1 == null)
        {
            room1 = Room.Create(DemoTenantId, branch.Id, "اتاق طراحی ۱", "RM-01", 12).Value;
            db.Rooms.Add(room1);
        }

        var room2 = await db.Rooms.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DemoTenantId && r.Code == "RM-02");
        if (room2 == null)
        {
            room2 = Room.Create(DemoTenantId, branch.Id, "سایت انیمیشن و کامپیوتر", "RM-02", 15).Value;
            db.Rooms.Add(room2);
        }
        await db.SaveChangesAsync();

        // 3. Roles
        var adminRole = await db.Roles.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DemoTenantId && r.Name == "AcademyOwner");
        if (adminRole == null)
        {
            adminRole = AppRole.CreateCustom(DemoTenantId, "AcademyOwner", "مدیر ارشد آموزشگاه", "دسترسی کامل مدیریت", AppPermissions.All).Value;
            db.Roles.Add(adminRole);
        }

        var teacherRole = await db.Roles.IgnoreQueryFilters().FirstOrDefaultAsync(r => r.TenantId == DemoTenantId && r.Name == "Teacher");
        if (teacherRole == null)
        {
            teacherRole = AppRole.CreateCustom(DemoTenantId, "Teacher", "مربی آموزشی", "دسترسی ثبت حضور و کلاس", new[]
            {
                AppPermissions.AttendanceMark,
                AppPermissions.AttendanceFinalize,
                AppPermissions.ClassesRead
            }).Value;
            db.Roles.Add(teacherRole);
        }
        await db.SaveChangesAsync();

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
            var user = AppUser.Create(DemoTenantId, adminPerson.Id, "admin", passwordHash, "admin@acadora.ir", new[] { adminRole.Id }, new[] { branch.Id }).Value;
            typeof(Entity<Guid>).GetProperty("Id")!.SetValue(user, DemoUserId);
            db.Users.Add(user);
            await db.SaveChangesAsync();
        }

        // 5. Persons & Profiles (Teacher & Student demo data)
        if (!await db.Persons.IgnoreQueryFilters().AnyAsync(p => p.TenantId == DemoTenantId && p.Type == PersonType.Teacher))
        {
            var teacherPerson = Person.Create(DemoTenantId, "سحر", "علیزاده", PersonType.Teacher, PhoneNumber.Create("09121112233").Value, "0012345678").Value;
            db.Persons.Add(teacherPerson);
            var teacherProfile = TeacherProfile.Create(DemoTenantId, teacherPerson.Id, null, "مدرس ارشد طراحی فیگوراتیو و نقاشی دیجیتال").Value;
            db.TeacherProfiles.Add(teacherProfile);

            var studentPerson = Person.Create(DemoTenantId, "آوا", "کاظمی", PersonType.Student, PhoneNumber.Create("09129998877").Value, "0087654321").Value;
            db.Persons.Add(studentPerson);
            var studentProfile = StudentProfile.Create(DemoTenantId, studentPerson.Id, StudentStatus.Active, MediaConsentScope.SocialMedia).Value;
            db.StudentProfiles.Add(studentProfile);

            // 6. Course Catalog
            var category = CourseCategory.Create(DemoTenantId, "هنرهای دیجیتال و انیمیشن", "cat-digital").Value;
            db.CourseCategories.Add(category);

            var course = Course.Create(DemoTenantId, "نقاشی دیجیتال و کانسپت آرت", "CRS-DIGITAL-01", category.Id, "آموزش جامع فوتوشاپ و قلم‌نوری").Value;
            db.Courses.Add(course);

            var level = CourseLevel.Create(DemoTenantId, course.Id, "مقدماتی تا متوسط", "LVL-1", 1, 10, Money.FromTomans(3500000)).Value;
            db.CourseLevels.Add(level);

            var package = CoursePackage.Create(DemoTenantId, level.Id, "بسته کامل ترم تابستان (۱۰ جلسه)", 10, 10, Money.FromTomans(3500000)).Value;
            db.CoursePackages.Add(package);

            // 7. Class Group & Sessions
            var classGroup = ClassGroup.Create(
                DemoTenantId,
                branch.Id,
                level.Id,
                teacherPerson.Id,
                "کلاس نقاشی دیجیتال نوجوانان (شنبه‌ها)",
                "CLS-DIG-101",
                5,
                15,
                DateTime.UtcNow.AddDays(7),
                room1.Id
            ).Value;
            db.ClassGroups.Add(classGroup);

            var session = ClassSession.Create(
                DemoTenantId,
                classGroup.Id,
                1,
                DateTime.UtcNow.AddHours(-2),
                DateTime.UtcNow.AddHours(-0.5),
                room1.Id,
                teacherProfile.Id
            ).Value;
            db.ClassSessions.Add(session);

            // 8. Finance / Billing Account
            var account = BillingAccount.Create(DemoTenantId, BillingAccountOwnerType.Student, studentPerson.Id, "حساب مالی آوا کاظمی").Value;
            account.RecordTransaction(LedgerEntryType.Credit, Money.FromTomans(500000), LedgerCategory.Payment, "شارژ اولیه کیف پول هنرجو");
            db.BillingAccounts.Add(account);

            await db.SaveChangesAsync();
        }
    }
}
