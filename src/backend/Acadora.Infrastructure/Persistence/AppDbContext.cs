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

    public DbSet<Tenant> Tenants => Set<Tenant>();
    public DbSet<Branch> Branches => Set<Branch>();
    public DbSet<Person> Persons => Set<Person>();
    public DbSet<GuardianStudentLink> GuardianStudentLinks => Set<GuardianStudentLink>();
    public DbSet<AppUser> Users => Set<AppUser>();

    public DbSet<Course> Courses => Set<Course>();
    public DbSet<CourseLevel> CourseLevels => Set<CourseLevel>();
    public DbSet<ClassGroup> ClassGroups => Set<ClassGroup>();
    public DbSet<ClassSession> ClassSessions => Set<ClassSession>();
    public DbSet<AttendanceRecord> AttendanceRecords => Set<AttendanceRecord>();
    public DbSet<TeacherSessionConfirmation> TeacherSessionConfirmations => Set<TeacherSessionConfirmation>();

    public DbSet<BillingAccount> BillingAccounts => Set<BillingAccount>();
    public DbSet<AccountLedgerEntry> AccountLedgerEntries => Set<AccountLedgerEntry>();
    public DbSet<Invoice> Invoices => Set<Invoice>();
    public DbSet<InvoiceItem> InvoiceItems => Set<InvoiceItem>();
    public DbSet<Installment> Installments => Set<Installment>();
    public DbSet<PaymentTransaction> PaymentTransactions => Set<PaymentTransaction>();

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

        var phoneConverter = new ValueConverter<PhoneNumber?, string?>(
            v => v != null ? v.Value : null,
            v => v != null ? PhoneNumber.Create(v).Value : null
        );

        // Model Configurations
        modelBuilder.Entity<Tenant>(b =>
        {
            b.ToTable("tenant");
            b.HasKey(x => x.Id);
            b.Property(x => x.Slug).IsRequired().HasMaxLength(64);
            b.HasIndex(x => x.Slug).IsUnique();
        });

        modelBuilder.Entity<Branch>(b =>
        {
            b.ToTable("branch");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Person>(b =>
        {
            b.ToTable("person");
            b.HasKey(x => x.Id);
            b.Property(x => x.MobilePhone).HasConversion(phoneConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<GuardianStudentLink>(b =>
        {
            b.ToTable("guardian_student_link");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AppUser>(b =>
        {
            b.ToTable("app_user");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Course>(b =>
        {
            b.ToTable("course");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CourseLevel>(b =>
        {
            b.ToTable("course_level");
            b.HasKey(x => x.Id);
            b.Property(x => x.Tuition).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassGroup>(b =>
        {
            b.ToTable("class_group");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSession>(b =>
        {
            b.ToTable("class_session");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceRecord>(b =>
        {
            b.ToTable("attendance_record");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherSessionConfirmation>(b =>
        {
            b.ToTable("teacher_session_confirmation");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<BillingAccount>(b =>
        {
            b.ToTable("billing_account");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AccountLedgerEntry>(b =>
        {
            b.ToTable("account_ledger");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Invoice>(b =>
        {
            b.ToTable("invoice");
            b.HasKey(x => x.Id);
            b.Property(x => x.TotalAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<InvoiceItem>(b =>
        {
            b.ToTable("invoice_item");
            b.HasKey(x => x.Id);
            b.Property(x => x.UnitPrice).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Installment>(b =>
        {
            b.ToTable("installment");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PaymentTransaction>(b =>
        {
            b.ToTable("payment_transaction");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => !x.IsDeleted && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<OutboxMessage>(b =>
        {
            b.ToTable("outbox_message");
            b.HasKey(x => x.Id);
        });
    }

    public override async Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        // Intercept domain events and write to outbox in same transaction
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
