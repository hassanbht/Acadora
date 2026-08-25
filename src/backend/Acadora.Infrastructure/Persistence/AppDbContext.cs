using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace Acadora.Infrastructure.Persistence;

public sealed class OutboxMessage
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public string EventType { get; set; } = string.Empty;
    public string Payload { get; set; } = string.Empty;
    public DateTime OccurredAtUtc { get; set; }
    public DateTime? ProcessedAtUtc { get; set; }
    public string? ErrorMessage { get; set; }
    public int RetryCount { get; set; }
}

public sealed class AppDbContext : DbContext
{
    private readonly ITenantContext _tenantContext;
    private readonly IClock _clock;

    // Core / Foundation / Identity (Phase 0 & 1)
    public DbSet<Tenant> Tenants => Set<Tenant>();
    public DbSet<Branch> Branches => Set<Branch>();
    public DbSet<Room> Rooms => Set<Room>();
    public DbSet<Person> Persons => Set<Person>();
    public DbSet<GuardianStudentLink> GuardianStudentLinks => Set<GuardianStudentLink>();
    public DbSet<AppRole> Roles => Set<AppRole>();
    public DbSet<AppUser> Users => Set<AppUser>();
    public DbSet<AuditLogEntry> AuditLogs => Set<AuditLogEntry>();

    // People (Phase 2)
    public DbSet<StudentProfile> StudentProfiles => Set<StudentProfile>();
    public DbSet<TeacherProfile> TeacherProfiles => Set<TeacherProfile>();
    public DbSet<StaffProfile> StaffProfiles => Set<StaffProfile>();
    public DbSet<PickupAuthorization> PickupAuthorizations => Set<PickupAuthorization>();
    public DbSet<ChildPickupLog> ChildPickupLogs => Set<ChildPickupLog>();

    // Academic Catalog (Phase 3)
    public DbSet<CourseCategory> CourseCategories => Set<CourseCategory>();
    public DbSet<Course> Courses => Set<Course>();
    public DbSet<CourseLevel> CourseLevels => Set<CourseLevel>();
    public DbSet<CoursePrerequisite> CoursePrerequisites => Set<CoursePrerequisite>();
    public DbSet<CoursePackage> CoursePackages => Set<CoursePackage>();
    public DbSet<PackageAddon> PackageAddons => Set<PackageAddon>();
    public DbSet<TeacherCourseQualification> TeacherCourseQualifications => Set<TeacherCourseQualification>();

    // Class & Schedule (Phase 4)
    public DbSet<ClassGroup> ClassGroups => Set<ClassGroup>();
    public DbSet<ClassSchedulePattern> ClassSchedulePatterns => Set<ClassSchedulePattern>();
    public DbSet<ClassSession> ClassSessions => Set<ClassSession>();
    public DbSet<AttendanceRecord> AttendanceRecords => Set<AttendanceRecord>();
    public DbSet<TeacherSessionConfirmation> TeacherSessionConfirmations => Set<TeacherSessionConfirmation>();

    // Enrollment & Placement (Phase 5)
    public DbSet<PlacementTest> PlacementTests => Set<PlacementTest>();
    public DbSet<Enrollment> Enrollments => Set<Enrollment>();
    public DbSet<ClassTransfer> ClassTransfers => Set<ClassTransfer>();

    // Makeup Sessions (Phase 6)
    public DbSet<MakeupSessionRequest> MakeupSessionRequests => Set<MakeupSessionRequest>();

    // Finance & Billing (Phase 7)
    public DbSet<BillingAccount> BillingAccounts => Set<BillingAccount>();
    public DbSet<AccountLedgerEntry> AccountLedgerEntries => Set<AccountLedgerEntry>();
    public DbSet<Invoice> Invoices => Set<Invoice>();
    public DbSet<InvoiceItem> InvoiceItems => Set<InvoiceItem>();
    public DbSet<Installment> Installments => Set<Installment>();
    public DbSet<Coupon> Coupons => Set<Coupon>();
    public DbSet<PaymentTransaction> PaymentTransactions => Set<PaymentTransaction>();

    // Infrastructure Outbox
    public DbSet<OutboxMessage> OutboxMessages => Set<OutboxMessage>();

    public AppDbContext(DbContextOptions<AppDbContext> options, ITenantContext tenantContext, IClock clock)
        : base(options)
    {
        _tenantContext = tenantContext;
        _clock = clock;
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // Value Converters
        var moneyConverter = new ValueConverter<Money, long>(
            v => v.Rials,
            v => Money.FromRials(v)
        );

        var nullableMoneyConverter = new ValueConverter<Money?, long?>(
            v => v.HasValue ? v.Value.Rials : null,
            v => v.HasValue ? Money.FromRials(v.Value) : null
        );

        var phoneConverter = new ValueConverter<PhoneNumber?, string?>(
            v => v != null ? v.Value : null,
            v => v != null ? PhoneNumber.Create(v).Value : null
        );

        // 1. Tenant
        modelBuilder.Entity<Tenant>(b =>
        {
            b.ToTable("tenant");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.DisplayName).HasMaxLength(128);
            b.Property(x => x.Slug).IsRequired().HasMaxLength(64);
            b.HasIndex(x => x.Slug).IsUnique();
        });

        // 2. Branch
        modelBuilder.Entity<Branch>(b =>
        {
            b.ToTable("branch");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 3. Room
        modelBuilder.Entity<Room>(b =>
        {
            b.ToTable("room");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.BranchId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 4. Person
        modelBuilder.Entity<Person>(b =>
        {
            b.ToTable("person");
            b.HasKey(x => x.Id);
            b.Property(x => x.FirstName).IsRequired().HasMaxLength(64);
            b.Property(x => x.LastName).IsRequired().HasMaxLength(64);
            b.Property(x => x.MobilePhone).HasConversion(phoneConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 5. GuardianStudentLink
        modelBuilder.Entity<GuardianStudentLink>(b =>
        {
            b.ToTable("guardian_student_link");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 6. AppRole
        modelBuilder.Entity<AppRole>(b =>
        {
            b.ToTable("app_role");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.DisplayName).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.Name }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 7. AppUser
        modelBuilder.Entity<AppUser>(b =>
        {
            b.ToTable("app_user");
            b.HasKey(x => x.Id);
            b.Property(x => x.Username).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Username }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 8. AuditLogEntry
        modelBuilder.Entity<AuditLogEntry>(b =>
        {
            b.ToTable("audit_log");
            b.HasKey(x => x.Id);
            b.Property(x => x.Action).IsRequired().HasMaxLength(64);
            b.Property(x => x.EntityName).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.OccurredAtUtc });
            b.HasQueryFilter(x => _tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId);
        });

        // 9. StudentProfile (Phase 2)
        modelBuilder.Entity<StudentProfile>(b =>
        {
            b.ToTable("student_profile");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 10. TeacherProfile (Phase 2)
        modelBuilder.Entity<TeacherProfile>(b =>
        {
            b.ToTable("teacher_profile");
            b.HasKey(x => x.Id);
            b.Property(x => x.BaseSalary).HasConversion(moneyConverter);
            b.Property(x => x.PerSessionRate).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 11. StaffProfile (Phase 2)
        modelBuilder.Entity<StaffProfile>(b =>
        {
            b.ToTable("staff_profile");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 12. PickupAuthorization (Phase 2)
        modelBuilder.Entity<PickupAuthorization>(b =>
        {
            b.ToTable("pickup_authorization");
            b.HasKey(x => x.Id);
            b.Property(x => x.PhoneNumber).HasConversion(phoneConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 13. ChildPickupLog (Phase 2)
        modelBuilder.Entity<ChildPickupLog>(b =>
        {
            b.ToTable("child_pickup_log");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.PickedUpAtUtc });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 14. CourseCategory (Phase 3)
        modelBuilder.Entity<CourseCategory>(b =>
        {
            b.ToTable("course_category");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.Slug).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Slug }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 15. Course (Phase 3)
        modelBuilder.Entity<Course>(b =>
        {
            b.ToTable("course");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 16. CourseLevel (Phase 3)
        modelBuilder.Entity<CourseLevel>(b =>
        {
            b.ToTable("course_level");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(64);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.Property(x => x.Tuition).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.CourseId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 17. CoursePrerequisite (Phase 3)
        modelBuilder.Entity<CoursePrerequisite>(b =>
        {
            b.ToTable("course_prerequisite");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.CourseId, x.PrerequisiteCourseId }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 18. CoursePackage (Phase 3)
        modelBuilder.Entity<CoursePackage>(b =>
        {
            b.ToTable("course_package");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 19. PackageAddon (Phase 3)
        modelBuilder.Entity<PackageAddon>(b =>
        {
            b.ToTable("package_addon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 20. TeacherCourseQualification (Phase 3)
        modelBuilder.Entity<TeacherCourseQualification>(b =>
        {
            b.ToTable("teacher_course_qualification");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.CourseId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 21. ClassGroup & ClassSchedulePattern (Phase 4)
        modelBuilder.Entity<ClassGroup>(b =>
        {
            b.ToTable("class_group");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSchedulePattern>(b =>
        {
            b.ToTable("class_schedule_pattern");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.ClassGroupId, x.DayOfWeek });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSession>(b =>
        {
            b.ToTable("class_session");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.ClassGroupId, x.SessionNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.ScheduledStartUtc });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceRecord>(b =>
        {
            b.ToTable("attendance_record");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.ClassSessionId, x.StudentPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherSessionConfirmation>(b =>
        {
            b.ToTable("teacher_session_confirmation");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 22. PlacementTest (Phase 5)
        modelBuilder.Entity<PlacementTest>(b =>
        {
            b.ToTable("placement_test");
            b.HasKey(x => x.Id);
            b.Property(x => x.Fee).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.CourseId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 23. Enrollment (Phase 5)
        modelBuilder.Entity<Enrollment>(b =>
        {
            b.ToTable("enrollment");
            b.HasKey(x => x.Id);
            b.Property(x => x.FinalTuitionAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountApplied).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.StudentPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 24. ClassTransfer (Phase 5)
        modelBuilder.Entity<ClassTransfer>(b =>
        {
            b.ToTable("class_transfer");
            b.HasKey(x => x.Id);
            b.Property(x => x.TuitionDifference).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.EnrollmentId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 25. MakeupSessionRequest (Phase 6)
        modelBuilder.Entity<MakeupSessionRequest>(b =>
        {
            b.ToTable("makeup_session_request");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 26. Finance & Invoicing (Phase 7)
        modelBuilder.Entity<BillingAccount>(b =>
        {
            b.ToTable("billing_account");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.OwnerPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AccountLedgerEntry>(b =>
        {
            b.ToTable("account_ledger");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.BalanceAfter).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.BillingAccountId, x.CreatedAtUtc });
            b.HasIndex(x => x.CorrelationId);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Invoice>(b =>
        {
            b.ToTable("invoice");
            b.HasKey(x => x.Id);
            b.Property(x => x.InvoiceNumber).IsRequired().HasMaxLength(32);
            b.Property(x => x.TotalAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<InvoiceItem>(b =>
        {
            b.ToTable("invoice_item");
            b.HasKey(x => x.Id);
            b.Property(x => x.UnitPrice).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Installment>(b =>
        {
            b.ToTable("installment");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.Property(x => x.PenaltyAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId, x.InstallmentNumber });
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Coupon>(b =>
        {
            b.ToTable("coupon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.MaxDiscountAmount).HasConversion(nullableMoneyConverter);
            b.Property(x => x.MinInvoiceAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PaymentTransaction>(b =>
        {
            b.ToTable("payment_transaction");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique();
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 27. Outbox
        modelBuilder.Entity<OutboxMessage>(b =>
        {
            b.ToTable("outbox_message");
            b.HasKey(x => x.Id);
        });
    }

    public override async Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        var aggregates = ChangeTracker.Entries<AggregateRoot<Guid>>()
            .Where(e => e.Entity.DomainEvents.Any())
            .Select(e => e.Entity)
            .ToList();

        foreach (var aggregate in aggregates)
        {
            foreach (var domainEvent in aggregate.DomainEvents)
            {
                OutboxMessages.Add(new OutboxMessage
                {
                    TenantId = aggregate.TenantId,
                    EventType = domainEvent.GetType().Name,
                    Payload = System.Text.Json.JsonSerializer.Serialize((object)domainEvent),
                    OccurredAtUtc = domainEvent.OccurredAtUtc
                });
            }
            aggregate.ClearDomainEvents();
        }

        return await base.SaveChangesAsync(cancellationToken);
    }
}
