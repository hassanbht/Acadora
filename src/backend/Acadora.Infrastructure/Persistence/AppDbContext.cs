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

public sealed class IdempotencyRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public string IdempotencyKey { get; set; } = string.Empty;
    public string RequestPath { get; set; } = string.Empty;
    public string ResponseBody { get; set; } = string.Empty;
    public int StatusCode { get; set; } = 200;
    public DateTime CreatedAtUtc { get; set; }
}

public sealed class SessionCreditLedgerEntry
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid TenantId { get; set; }
    public Guid StudentId { get; set; }
    public Guid ClassGroupId { get; set; }
    public Guid? SessionId { get; set; }
    public int CreditDelta { get; set; } // +N on package purchase, -1 on finalized session, +1 on reverse/correction
    public string Reason { get; set; } = string.Empty;
    public DateTime CreatedAtUtc { get; set; }
}

/// جدول ماندگار idempotency برای دستورات آفلاین موبایل (P1-037) — جایگزین Dictionary در حافظه
public sealed class SyncCommandLogEntry
{
    public Guid CommandId { get; set; }
    public Guid TenantId { get; set; }
    public Guid UserId { get; set; }
    public string? DeviceId { get; set; }
    public string CommandType { get; set; } = string.Empty;
    public string PayloadJson { get; set; } = string.Empty;
    public string Result { get; set; } = string.Empty; // Applied|Duplicate|Rejected|Conflict
    public string? AppliedResultJson { get; set; }
    public string? ServerStateJson { get; set; }
    public string? ErrorMessage { get; set; }
    public DateTime? ClientCreatedAtUtc { get; set; }
    public DateTime ReceivedAtUtc { get; set; }
}

/// جدول ماندگار فید تغییرات سرور برای Delta Sync با Cursor (P1-038) — جایگزین List در حافظه
public sealed class SyncChangeFeedEntry
{
    public long SequenceNumber { get; set; }
    public Guid TenantId { get; set; }
    public string EntityType { get; set; } = string.Empty;
    public Guid EntityId { get; set; }
    public string Action { get; set; } = string.Empty;
    public string DataJson { get; set; } = string.Empty;
    public DateTime OccurredAtUtc { get; set; }
}

public sealed class MoneyValueConverter : ValueConverter<Money, long>
{
    public MoneyValueConverter() : base(v => v.Rials, v => Money.FromRials(v)) { }
}

public sealed class PhoneNumberValueConverter : ValueConverter<PhoneNumber, string>
{
    public PhoneNumberValueConverter() : base(v => v.Value, v => PhoneNumber.Create(v).Value) { }
}

/// <summary>
/// شمارنده per-tenant برای شماره‌گذاری فاکتور بدون race condition.
/// با SELECT ... FOR UPDATE و Optimistic concurrency محافظت می‌شود.
/// </summary>
public sealed class InvoiceSequenceCounter
{
    public Guid TenantId { get; set; }
    public int CurrentValue { get; set; }
    public byte[] RowVersion { get; set; } = [];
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
    public DbSet<AttendanceCorrection> AttendanceCorrections => Set<AttendanceCorrection>();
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
    public DbSet<SessionCreditLedgerEntry> SessionCreditLedgers => Set<SessionCreditLedgerEntry>();
    public DbSet<Invoice> Invoices => Set<Invoice>();
    public DbSet<InvoiceItem> InvoiceItems => Set<InvoiceItem>();
    public DbSet<Installment> Installments => Set<Installment>();
    public DbSet<Coupon> Coupons => Set<Coupon>();
    public DbSet<PaymentTransaction> PaymentTransactions => Set<PaymentTransaction>();
    public DbSet<IdempotencyRecord> IdempotencyRecords => Set<IdempotencyRecord>();
    public DbSet<SyncCommandLogEntry> SyncCommandLogs => Set<SyncCommandLogEntry>();
    public DbSet<SyncChangeFeedEntry> SyncChangeFeed => Set<SyncChangeFeedEntry>();
    public DbSet<StudentWallet> StudentWallets => Set<StudentWallet>();
    public DbSet<SayadCheque> SayadCheques => Set<SayadCheque>();
    public DbSet<TeacherPayrollContract> TeacherPayrollContracts => Set<TeacherPayrollContract>();
    public DbSet<TeacherPayrollPeriod> TeacherPayrollPeriods => Set<TeacherPayrollPeriod>();
    public DbSet<TeacherPayslip> TeacherPayslips => Set<TeacherPayslip>();
    public DbSet<Expense> Expenses => Set<Expense>();

    // Forms & Workflow (Phase 8)
    public DbSet<FormTemplate> FormTemplates => Set<FormTemplate>();
    public DbSet<FormSubmission> FormSubmissions => Set<FormSubmission>();

    // CRM & Growth (Phase 9)
    public DbSet<Lead> Leads => Set<Lead>();
    public DbSet<LeadActivity> LeadActivities => Set<LeadActivity>();
    public DbSet<ReferralCode> ReferralCodes => Set<ReferralCode>();

    // Enterprise & B2B (Phase 10)
    public DbSet<CorporateContract> CorporateContracts => Set<CorporateContract>();

    // Advanced Academic, Certificates & Gamification
    public DbSet<Certificate> Certificates => Set<Certificate>();
    public DbSet<AcademyEvent> AcademyEvents => Set<AcademyEvent>();
    public DbSet<EventRegistration> EventRegistrations => Set<EventRegistration>();
    public DbSet<StudentAssessment> StudentAssessments => Set<StudentAssessment>();
    public DbSet<ProgressReportCard> ProgressReportCards => Set<ProgressReportCard>();
    public DbSet<CourseWaitlistEntry> CourseWaitlistEntries => Set<CourseWaitlistEntry>();
    public DbSet<DigitalEnrollmentContract> DigitalEnrollmentContracts => Set<DigitalEnrollmentContract>();
    public DbSet<DocumentSignature> DocumentSignatures => Set<DocumentSignature>();
    public DbSet<RewardStoreItem> RewardStoreItems => Set<RewardStoreItem>();
    public DbSet<BadgeAward> BadgeAwards => Set<BadgeAward>();
    public DbSet<StudentGamificationProfile> StudentGamificationProfiles => Set<StudentGamificationProfile>();
    public DbSet<OnlineClassroomSession> OnlineClassroomSessions => Set<OnlineClassroomSession>();
    public DbSet<TeacherPrivateFeedback> TeacherPrivateFeedbacks => Set<TeacherPrivateFeedback>();
    public DbSet<CourseNpsSurvey> CourseNpsSurveys => Set<CourseNpsSurvey>();
    public DbSet<RenewalOffer> RenewalOffers => Set<RenewalOffer>();
    public DbSet<HomeworkAssignment> HomeworkAssignments => Set<HomeworkAssignment>();
    public DbSet<HomeworkSubmission> HomeworkSubmissions => Set<HomeworkSubmission>();
    public DbSet<Announcement> Announcements => Set<Announcement>();
    public DbSet<AnnouncementReadLog> AnnouncementReadLogs => Set<AnnouncementReadLog>();
    public DbSet<RoomBooking> RoomBookings => Set<RoomBooking>();
    public DbSet<ExhibitionArtwork> ExhibitionArtworks => Set<ExhibitionArtwork>();
    public DbSet<SmsCampaign> SmsCampaigns => Set<SmsCampaign>();
    public DbSet<NotificationMessage> NotificationMessages => Set<NotificationMessage>();
    public DbSet<NotificationTemplate> NotificationTemplates => Set<NotificationTemplate>();
    public DbSet<UserDeviceToken> UserDeviceTokens => Set<UserDeviceToken>();
    public DbSet<StudentSelfServiceRequest> StudentSelfServiceRequests => Set<StudentSelfServiceRequest>();
    public DbSet<CorporateOrganization> CorporateOrganizations => Set<CorporateOrganization>();

    // Advanced Core & Security
    public DbSet<WebAuthnCredential> WebAuthnCredentials => Set<WebAuthnCredential>();
    public DbSet<KioskDevice> KioskDevices => Set<KioskDevice>();
    public DbSet<NfcCardBinding> NfcCardBindings => Set<NfcCardBinding>();
    public DbSet<EquipmentAsset> EquipmentAssets => Set<EquipmentAsset>();
    public DbSet<EquipmentLoanRecord> EquipmentLoanRecords => Set<EquipmentLoanRecord>();
    public DbSet<PersonDocument> PersonDocuments => Set<PersonDocument>();
    public DbSet<PkiSignedDocumentToken> PkiSignedDocumentTokens => Set<PkiSignedDocumentToken>();
    public DbSet<WebhookSubscription> WebhookSubscriptions => Set<WebhookSubscription>();

    // Invoice Sequence (thread-safe numbering per tenant)
    public DbSet<InvoiceSequenceCounter> InvoiceSequenceCounters => Set<InvoiceSequenceCounter>();

    // Infrastructure Outbox
    public DbSet<OutboxMessage> OutboxMessages => Set<OutboxMessage>();

    public AppDbContext(DbContextOptions<AppDbContext> options, ITenantContext tenantContext, IClock clock)
        : base(options)
    {
        _tenantContext = tenantContext;
        _clock = clock;
    }

    protected override void ConfigureConventions(ModelConfigurationBuilder configurationBuilder)
    {
        base.ConfigureConventions(configurationBuilder);
        configurationBuilder.Properties<Money>().HaveConversion<MoneyValueConverter>();
        configurationBuilder.Properties<PhoneNumber>().HaveConversion<PhoneNumberValueConverter>();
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 3. Room
        modelBuilder.Entity<Room>(b =>
        {
            b.ToTable("room");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.BranchId, x.Code }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 4. Person
        modelBuilder.Entity<Person>(b =>
        {
            b.ToTable("person");
            b.HasKey(x => x.Id);
            b.Property(x => x.FirstName).IsRequired().HasMaxLength(64);
            b.Property(x => x.LastName).IsRequired().HasMaxLength(64);
            b.Property(x => x.MobilePhone).HasConversion(phoneConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 5. GuardianStudentLink
        modelBuilder.Entity<GuardianStudentLink>(b =>
        {
            b.ToTable("guardian_student_link");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 6. AppRole
        modelBuilder.Entity<AppRole>(b =>
        {
            b.ToTable("app_role");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.DisplayName).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.Name }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 7. AppUser
        modelBuilder.Entity<AppUser>(b =>
        {
            b.ToTable("app_user");
            b.HasKey(x => x.Id);
            b.Property(x => x.Username).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Username }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 10. TeacherProfile (Phase 2)
        modelBuilder.Entity<TeacherProfile>(b =>
        {
            b.ToTable("teacher_profile");
            b.HasKey(x => x.Id);
            b.Property(x => x.BaseSalary).HasConversion(moneyConverter);
            b.Property(x => x.PerSessionRate).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 11. StaffProfile (Phase 2)
        modelBuilder.Entity<StaffProfile>(b =>
        {
            b.ToTable("staff_profile");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 12. PickupAuthorization (Phase 2)
        modelBuilder.Entity<PickupAuthorization>(b =>
        {
            b.ToTable("pickup_authorization");
            b.HasKey(x => x.Id);
            b.Property(x => x.PhoneNumber).HasConversion(phoneConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 13. ChildPickupLog (Phase 2)
        modelBuilder.Entity<ChildPickupLog>(b =>
        {
            b.ToTable("child_pickup_log");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.PickedUpAtUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 14. CourseCategory (Phase 3)
        modelBuilder.Entity<CourseCategory>(b =>
        {
            b.ToTable("course_category");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.Slug).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Slug }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 15. Course (Phase 3)
        modelBuilder.Entity<Course>(b =>
        {
            b.ToTable("course");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 17. CoursePrerequisite (Phase 3)
        modelBuilder.Entity<CoursePrerequisite>(b =>
        {
            b.ToTable("course_prerequisite");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.CourseId, x.PrerequisiteCourseId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 18. CoursePackage (Phase 3)
        modelBuilder.Entity<CoursePackage>(b =>
        {
            b.ToTable("course_package");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 19. PackageAddon (Phase 3)
        modelBuilder.Entity<PackageAddon>(b =>
        {
            b.ToTable("package_addon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 20. TeacherCourseQualification (Phase 3)
        modelBuilder.Entity<TeacherCourseQualification>(b =>
        {
            b.ToTable("teacher_course_qualification");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.CourseId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 21. ClassGroup & ClassSchedulePattern (Phase 4)
        modelBuilder.Entity<ClassGroup>(b =>
        {
            b.ToTable("class_group");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSchedulePattern>(b =>
        {
            b.ToTable("class_schedule_pattern");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.ClassGroupId, x.DayOfWeek });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSession>(b =>
        {
            b.ToTable("class_session");
            b.HasKey(x => x.Id);
            b.HasMany(x => x.AttendanceRecords).WithOne().HasForeignKey(x => x.ClassSessionId);
            b.HasIndex(x => new { x.ClassGroupId, x.SessionNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.ScheduledStartUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceRecord>(b =>
        {
            b.ToTable("attendance_record");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.ClassSessionId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherSessionConfirmation>(b =>
        {
            b.ToTable("teacher_session_confirmation");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceCorrection>(b =>
        {
            b.ToTable("attendance_correction");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.AttendanceRecordId });
            b.HasIndex(x => new { x.TenantId, x.ClassSessionId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 22. PlacementTest (Phase 5)
        modelBuilder.Entity<PlacementTest>(b =>
        {
            b.ToTable("placement_test");
            b.HasKey(x => x.Id);
            b.Property(x => x.Fee).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.CourseId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 23. Enrollment (Phase 5)
        modelBuilder.Entity<Enrollment>(b =>
        {
            b.ToTable("enrollment");
            b.HasKey(x => x.Id);
            b.Property(x => x.FinalTuitionAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountApplied).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 24. ClassTransfer (Phase 5)
        modelBuilder.Entity<ClassTransfer>(b =>
        {
            b.ToTable("class_transfer");
            b.HasKey(x => x.Id);
            b.Property(x => x.TuitionDifference).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.EnrollmentId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 25. MakeupSessionRequest (Phase 6)
        modelBuilder.Entity<MakeupSessionRequest>(b =>
        {
            b.ToTable("makeup_session_request");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 26. Finance & Invoicing (Phase 7)
        modelBuilder.Entity<BillingAccount>(b =>
        {
            b.ToTable("billing_account");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.OwnerPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AccountLedgerEntry>(b =>
        {
            b.ToTable("account_ledger");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.BalanceAfter).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.BillingAccountId, x.CreatedAtUtc });
            b.HasIndex(x => x.CorrelationId);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<InvoiceItem>(b =>
        {
            b.ToTable("invoice_item");
            b.HasKey(x => x.Id);
            b.Property(x => x.UnitPrice).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Installment>(b =>
        {
            b.ToTable("installment");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.Property(x => x.PenaltyAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId, x.InstallmentNumber });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PaymentTransaction>(b =>
        {
            b.ToTable("payment_transaction");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 27. Outbox
        // InvoiceSequenceCounter — one row per tenant, protected by row version
        modelBuilder.Entity<InvoiceSequenceCounter>(b =>
        {
            b.ToTable("invoice_sequence_counter");
            b.HasKey(x => x.TenantId);
            b.Property(x => x.CurrentValue).IsConcurrencyToken();
            b.Property(x => x.RowVersion).IsRowVersion();
        });

        modelBuilder.Entity<OutboxMessage>(b =>
        {
            b.ToTable("outbox_message");
            b.HasKey(x => x.Id);
        });

        // 28. Idempotency Records
        modelBuilder.Entity<IdempotencyRecord>(b =>
        {
            b.ToTable("idempotency_record");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique();
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // P1-037: Sync Command Log (ماندگار، جایگزین Dictionary در حافظه OfflineSyncEngine)
        modelBuilder.Entity<SyncCommandLogEntry>(b =>
        {
            b.ToTable("sync_command_log");
            b.HasKey(x => x.CommandId);
            b.HasIndex(x => x.TenantId);
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // P1-038: Sync Change Feed (ماندگار، جایگزین List در حافظه OfflineSyncEngine)
        modelBuilder.Entity<SyncChangeFeedEntry>(b =>
        {
            b.ToTable("sync_change_feed");
            b.HasKey(x => x.SequenceNumber);
            b.Property(x => x.SequenceNumber).ValueGeneratedOnAdd();
            b.HasIndex(x => new { x.TenantId, x.SequenceNumber });
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 29. Session Credit Ledger
        modelBuilder.Entity<SessionCreditLedgerEntry>(b =>
        {
            b.ToTable("session_credit_ledger");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentId, x.ClassGroupId });
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 30. Form Template
        modelBuilder.Entity<FormTemplate>(b =>
        {
            b.ToTable("form_template");
            b.HasKey(x => x.Id);
            b.Ignore(x => x.Fields);
            b.HasIndex(x => new { x.TenantId, x.Key, x.Version });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 31. Form Submission
        modelBuilder.Entity<FormSubmission>(b =>
        {
            b.ToTable("form_submission");
            b.HasKey(x => x.Id);
            b.Ignore(x => x.Signature);
            b.HasIndex(x => new { x.TenantId, x.FormTemplateId });
        });

        // 32. Lead & CRM
        modelBuilder.Entity<Lead>(b =>
        {
            b.ToTable("lead");
            b.HasKey(x => x.Id);
            b.Property(x => x.Mobile).HasConversion(phoneConverter);
            b.Ignore(x => x.Activities);
            b.HasIndex(x => new { x.TenantId, x.Stage });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<LeadActivity>(b =>
        {
            b.ToTable("lead_activity");
            b.HasKey(x => x.Id);
            b.HasIndex(x => x.LeadId);
        });

        // 33. Student Wallet
        modelBuilder.Entity<StudentWallet>(b =>
        {
            b.ToTable("student_wallet");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.Ignore(x => x.Transactions);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId }).IsUnique();
        });

        // 34. Corporate Contract
        modelBuilder.Entity<CorporateContract>(b =>
        {
            b.ToTable("corporate_contract");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.OrganizationId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 35. Certificate
        modelBuilder.Entity<Certificate>(b =>
        {
            b.ToTable("certificate");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.VerificationCode }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 36. Sayad Cheque
        modelBuilder.Entity<SayadCheque>(b =>
        {
            b.ToTable("sayad_cheque");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.SayadId16Digits });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 37. Teacher Payroll Contract, Period & Payslip
        modelBuilder.Entity<TeacherPayrollContract>(b =>
        {
            b.ToTable("teacher_payroll_contract");
            b.HasKey(x => x.Id);
            b.Property(x => x.BaseSalary).HasConversion(moneyConverter);
            b.Property(x => x.PerSessionRate).HasConversion(moneyConverter);
            b.Property(x => x.PerHourRate).HasConversion(moneyConverter);
            b.Property(x => x.PerStudentRate).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPayrollPeriod>(b =>
        {
            b.ToTable("teacher_payroll_period");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPayslip>(b =>
        {
            b.ToTable("teacher_payslip");
            b.HasKey(x => x.Id);
            b.Property(x => x.GrossAmount).HasConversion(moneyConverter);
            b.Property(x => x.BonusAmount).HasConversion(moneyConverter);
            b.Property(x => x.DeductionAmount).HasConversion(moneyConverter);
            b.Property(x => x.TaxAmount).HasConversion(moneyConverter);
            b.Property(x => x.InsuranceAmount).HasConversion(moneyConverter);
            b.Ignore(x => x.LineItems);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 38. Academy Events
        modelBuilder.Entity<AcademyEvent>(b =>
        {
            b.ToTable("academy_event");
            b.HasKey(x => x.Id);
            b.Property(x => x.TicketPrice).HasConversion(moneyConverter);
            b.Ignore(x => x.Registrations);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<EventRegistration>(b =>
        {
            b.ToTable("event_registration");
            b.HasKey(x => x.Id);
            b.Property(x => x.TicketPricePaid).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 39. Assessments & Reports
        modelBuilder.Entity<StudentAssessment>(b =>
        {
            b.ToTable("student_assessment");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ProgressReportCard>(b =>
        {
            b.ToTable("progress_report_card");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        // 40. Waitlist, Digital Contract, Rewards, Online Classroom & Hardware
        modelBuilder.Entity<CourseWaitlistEntry>(b =>
        {
            b.ToTable("course_waitlist");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<DigitalEnrollmentContract>(b =>
        {
            b.ToTable("digital_contract");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<DocumentSignature>(b =>
        {
            b.ToTable("document_signature");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RewardStoreItem>(b =>
        {
            b.ToTable("reward_store_item");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<StudentGamificationProfile>(b =>
        {
            b.ToTable("student_gamification_profile");
            b.HasKey(x => x.Id);
            b.Ignore(x => x.Badges);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<BadgeAward>(b =>
        {
            b.ToTable("badge_award");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<OnlineClassroomSession>(b =>
        {
            b.ToTable("online_classroom_session");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<WebAuthnCredential>(b =>
        {
            b.ToTable("webauthn_credential");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<KioskDevice>(b =>
        {
            b.ToTable("kiosk_device");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NfcCardBinding>(b =>
        {
            b.ToTable("nfc_card_binding");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<EquipmentAsset>(b =>
        {
            b.ToTable("equipment_asset");
            b.HasKey(x => x.Id);
            b.Property(x => x.DailyOverdueFine).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<EquipmentLoanRecord>(b =>
        {
            b.ToTable("equipment_loan_record");
            b.HasKey(x => x.Id);
            b.Property(x => x.DepositAmount).HasConversion(moneyConverter);
            b.Property(x => x.OverdueFinePaid).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PersonDocument>(b =>
        {
            b.ToTable("person_document");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PkiSignedDocumentToken>(b =>
        {
            b.ToTable("pki_signed_token");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<WebhookSubscription>(b =>
        {
            b.ToTable("webhook_subscription");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ReferralCode>(b =>
        {
            b.ToTable("referral_code");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CoursePackage>(b =>
        {
            b.ToTable("course_package");
            b.HasKey(x => x.Id);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasMany(x => x.Addons).WithOne().HasForeignKey(x => x.CoursePackageId);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PackageAddon>(b =>
        {
            b.ToTable("package_addon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Price).HasConversion(moneyConverter);
        });

        modelBuilder.Entity<Installment>(b =>
        {
            b.ToTable("installment");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.Property(x => x.PenaltyAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RenewalOffer>(b =>
        {
            b.ToTable("renewal_offer");
            b.HasKey(x => x.Id);
            b.Property(x => x.SpecialPrice).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPrivateFeedback>(b =>
        {
            b.ToTable("teacher_private_feedback");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CourseNpsSurvey>(b =>
        {
            b.ToTable("course_nps_survey");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Expense>(b =>
        {
            b.ToTable("expense");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Certificate>(b =>
        {
            b.ToTable("certificate");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<HomeworkAssignment>(b =>
        {
            b.ToTable("homework_assignment");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<HomeworkSubmission>(b =>
        {
            b.ToTable("homework_submission");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Announcement>(b =>
        {
            b.ToTable("announcement");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AnnouncementReadLog>(b =>
        {
            b.ToTable("announcement_read_log");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RoomBooking>(b =>
        {
            b.ToTable("room_booking");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ExhibitionArtwork>(b =>
        {
            b.ToTable("exhibition_artwork");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<SmsCampaign>(b =>
        {
            b.ToTable("sms_campaign");
            b.HasKey(x => x.Id);
            b.Property(x => x.TotalCost).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPayslip>(b =>
        {
            b.ToTable("teacher_payslip");
            b.HasKey(x => x.Id);
            b.Property(x => x.GrossAmount).HasConversion(moneyConverter);
            b.Property(x => x.BonusAmount).HasConversion(moneyConverter);
            b.Property(x => x.DeductionAmount).HasConversion(moneyConverter);
            b.Property(x => x.TaxAmount).HasConversion(moneyConverter);
            b.Property(x => x.InsuranceAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NotificationMessage>(b =>
        {
            b.ToTable("notification_message");
            b.HasKey(x => x.Id);
            b.Property(x => x.Cost).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NotificationTemplate>(b =>
        {
            b.ToTable("notification_template");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<StudentSelfServiceRequest>(b =>
        {
            b.ToTable("student_self_service_request");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CorporateOrganization>(b =>
        {
            b.ToTable("corporate_organization");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CorporateContract>(b =>
        {
            b.ToTable("corporate_contract");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.TenantId == Guid.Empty || x.TenantId == _tenantContext.TenantId));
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

