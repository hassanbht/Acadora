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
}

/// <summary>
/// Phase 4: generic per-tenant counter (e.g. <c>student_number</c>). Incremented atomically with
/// <c>INSERT … ON CONFLICT DO UPDATE … RETURNING</c>, so concurrent creations never receive the same value.
/// </summary>
public sealed class TenantSequence
{
    public Guid TenantId { get; set; }
    public string Name { get; set; } = string.Empty;
    public long CurrentValue { get; set; }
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
    public DbSet<OtpChallenge> OtpChallenges => Set<OtpChallenge>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();

    // People (Phase 2)
    public DbSet<StudentProfile> StudentProfiles => Set<StudentProfile>();
    public DbSet<StudentActivityTimeline> StudentActivityTimelines => Set<StudentActivityTimeline>();
    public DbSet<TeacherProfile> TeacherProfiles => Set<TeacherProfile>();
    public DbSet<StaffProfile> StaffProfiles => Set<StaffProfile>();
    public DbSet<PickupAuthorization> PickupAuthorizations => Set<PickupAuthorization>();
    public DbSet<ChildPickupLog> ChildPickupLogs => Set<ChildPickupLog>();
    public DbSet<CustomFieldDefinition> CustomFieldDefinitions => Set<CustomFieldDefinition>();
    public DbSet<CustomFieldValue> CustomFieldValues => Set<CustomFieldValue>();

    // Academic Catalog (Phase 3)
    public DbSet<Department> Departments => Set<Department>();
    public DbSet<CourseCategory> CourseCategories => Set<CourseCategory>();
    public DbSet<Course> Courses => Set<Course>();
    public DbSet<CourseOffering> CourseOfferings => Set<CourseOffering>();
    public DbSet<Term> Terms => Set<Term>();
    public DbSet<Holiday> Holidays => Set<Holiday>();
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

    // Makeup Sessions & Safety Alerts (Phase 6)
    public DbSet<MakeupSessionRequest> MakeupSessionRequests => Set<MakeupSessionRequest>();
    public DbSet<SafetyAlert> SafetyAlerts => Set<SafetyAlert>();
    public DbSet<TeacherLeaveRequest> TeacherLeaveRequests => Set<TeacherLeaveRequest>();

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
    public DbSet<WalletTransaction> WalletTransactions => Set<WalletTransaction>();
    public DbSet<SayadCheque> SayadCheques => Set<SayadCheque>();
    public DbSet<TeacherPayrollContract> TeacherPayrollContracts => Set<TeacherPayrollContract>();
    public DbSet<TeacherPayrollPeriod> TeacherPayrollPeriods => Set<TeacherPayrollPeriod>();
    public DbSet<TeacherPayslip> TeacherPayslips => Set<TeacherPayslip>();
    public DbSet<Expense> Expenses => Set<Expense>();
    public DbSet<ManualPaymentReceipt> ManualPaymentReceipts => Set<ManualPaymentReceipt>();
    public DbSet<RefundRecord> RefundRecords => Set<RefundRecord>();
    public DbSet<TenantPaymentConfig> TenantPaymentConfigs => Set<TenantPaymentConfig>();

    // Forms & Workflow (Phase 8)
    public DbSet<FormTemplate> FormTemplates => Set<FormTemplate>();
    public DbSet<FormSubmission> FormSubmissions => Set<FormSubmission>();
    public DbSet<WorkflowDefinition> WorkflowDefinitions => Set<WorkflowDefinition>();
    public DbSet<WorkflowInstance> WorkflowInstances => Set<WorkflowInstance>();
    public DbSet<AutomationRule> AutomationRules => Set<AutomationRule>();
    public DbSet<AutomationExecutionLog> AutomationExecutionLogs => Set<AutomationExecutionLog>();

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
    public DbSet<WhiteboardRecordingArchive> WhiteboardRecordings => Set<WhiteboardRecordingArchive>();
    public DbSet<TeacherPrivateFeedback> TeacherPrivateFeedbacks => Set<TeacherPrivateFeedback>();
    public DbSet<CourseNpsSurvey> CourseNpsSurveys => Set<CourseNpsSurvey>();
    public DbSet<GeneralFeedback> GeneralFeedbacks => Set<GeneralFeedback>();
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
    public DbSet<TenantSmsWallet> TenantSmsWallets => Set<TenantSmsWallet>();
    public DbSet<UserDeviceToken> UserDeviceTokens => Set<UserDeviceToken>();
    public DbSet<StudentSelfServiceRequest> StudentSelfServiceRequests => Set<StudentSelfServiceRequest>();
    public DbSet<CorporateOrganization> CorporateOrganizations => Set<CorporateOrganization>();
    public DbSet<CorporateEmployee> CorporateEmployees => Set<CorporateEmployee>();
    public DbSet<CampaignLandingPage> CampaignLandingPages => Set<CampaignLandingPage>();
    public DbSet<LandingLeadConversion> LandingLeadConversions => Set<LandingLeadConversion>();
    public DbSet<LoyaltyPointLedgerEntry> LoyaltyPointLedgerEntries => Set<LoyaltyPointLedgerEntry>();

    // Advanced Core & Security
    public DbSet<WebAuthnCredential> WebAuthnCredentials => Set<WebAuthnCredential>();
    public DbSet<KioskDevice> KioskDevices => Set<KioskDevice>();
    public DbSet<StudentAccessEvent> StudentAccessEvents => Set<StudentAccessEvent>();
    public DbSet<UserAccessEvent> UserAccessEvents => Set<UserAccessEvent>();
    public DbSet<StaffTimeLog> StaffTimeLogs => Set<StaffTimeLog>();
    public DbSet<NfcCardBinding> NfcCardBindings => Set<NfcCardBinding>();
    public DbSet<EquipmentAsset> EquipmentAssets => Set<EquipmentAsset>();
    public DbSet<EquipmentLoanRecord> EquipmentLoanRecords => Set<EquipmentLoanRecord>();
    public DbSet<PersonDocument> PersonDocuments => Set<PersonDocument>();
    public DbSet<StoredFileRecord> StoredFiles => Set<StoredFileRecord>();
    public DbSet<RegistrationApplication> Registrations => Set<RegistrationApplication>();
    public DbSet<PkiSignedDocumentToken> PkiSignedDocumentTokens => Set<PkiSignedDocumentToken>();
    public DbSet<WebhookSubscription> WebhookSubscriptions => Set<WebhookSubscription>();

    // Invoice Sequence (thread-safe numbering per tenant)
    public DbSet<InvoiceSequenceCounter> InvoiceSequenceCounters => Set<InvoiceSequenceCounter>();
    public DbSet<TenantSequence> TenantSequences => Set<TenantSequence>();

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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 3. Room
        modelBuilder.Entity<Room>(b =>
        {
            b.ToTable("room");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.BranchId, x.Code }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 4. Person
        modelBuilder.Entity<Person>(b =>
        {
            b.ToTable("person");
            b.HasKey(x => x.Id);
            b.Property(x => x.FirstName).IsRequired().HasMaxLength(64);
            b.Property(x => x.LastName).IsRequired().HasMaxLength(64);
            b.Property(x => x.MobilePhone).HasConversion(phoneConverter);
            b.HasIndex(x => new { x.TenantId, x.NationalCode });
            b.HasIndex(x => new { x.TenantId, x.LastName, x.FirstName });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 5. GuardianStudentLink
        modelBuilder.Entity<GuardianStudentLink>(b =>
        {
            b.ToTable("guardian_student_link");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 6. AppRole
        modelBuilder.Entity<AppRole>(b =>
        {
            b.ToTable("app_role");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.DisplayName).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.Name }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            // اصلاح بحرانی: Permissions قبلاً map نشده بود — هر نقش بعد از reload از DB
            // دسترسی خالی داشت (کل مکانیزم RBAC عملاً غیرفعال بود).
            b.Property<List<string>>("_permissions")
                .HasColumnName("permissions")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
        });

        // 7. AppUser
        modelBuilder.Entity<AppUser>(b =>
        {
            b.ToTable("app_user");
            b.HasKey(x => x.Id);
            b.Property(x => x.Username).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Username }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            // اصلاح بحرانی: RoleIds/AssignedBranchIds قبلاً هیچ‌جا map نشده بودند و همیشه بعد از
            // reload از DB خالی برمی‌گشتند (نقش‌ها هرگز واقعاً ذخیره نمی‌شدند).
            b.Property<List<Guid>>("_roleIds")
                .HasColumnName("role_ids")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
            b.Property<List<Guid>>("_assignedBranchIds")
                .HasColumnName("assigned_branch_ids")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
        });

        // 7a. OtpChallenge — phone-scoped, no tenant filter (identity not resolved yet at OTP time)
        modelBuilder.Entity<OtpChallenge>(b =>
        {
            b.ToTable("otp_challenge");
            b.HasKey(x => x.Id);
            b.Property(x => x.Phone).IsRequired().HasMaxLength(20);
            b.HasIndex(x => new { x.Phone, x.ExpiresAtUtc });
        });

        // 7b. RefreshToken — looked up by Id pre-tenant-context, so no query filter
        modelBuilder.Entity<RefreshToken>(b =>
        {
            b.ToTable("refresh_token");
            b.HasKey(x => x.Id);
            b.HasIndex(x => x.UserId);
        });

        // 8. AuditLogEntry
        modelBuilder.Entity<AuditLogEntry>(b =>
        {
            b.ToTable("audit_log");
            b.HasKey(x => x.Id);
            b.Property(x => x.Action).IsRequired().HasMaxLength(64);
            b.Property(x => x.EntityName).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.OccurredAtUtc });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        // 9. StudentProfile (Phase 2)
        modelBuilder.Entity<StudentProfile>(b =>
        {
            b.ToTable("student_profile");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.HomeBranchId });
            // Phase 4: tenant-wide unique, server-generated student number (backfilled for existing profiles).
            b.Property(x => x.StudentNumber).HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.StudentNumber }).IsUnique().HasFilter("\"StudentNumber\" IS NOT NULL");
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 10. TeacherProfile (Phase 2)
        modelBuilder.Entity<TeacherProfile>(b =>
        {
            b.ToTable("teacher_profile");
            b.HasKey(x => x.Id);
            b.Property(x => x.BaseSalary).HasConversion(moneyConverter);
            b.Property(x => x.PerSessionRate).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            // همان باگ AppUser: _skills/_assignedBranchIds هیچ‌جا map نشده بودند، بعد از reload خالی می‌شدند
            b.Property<List<string>>("_skills")
                .HasColumnName("skills")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
            b.Property<List<Guid>>("_assignedBranchIds")
                .HasColumnName("assigned_branch_ids")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
        });

        // 11. StaffProfile (Phase 2)
        modelBuilder.Entity<StaffProfile>(b =>
        {
            b.ToTable("staff_profile");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.PersonId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            b.Property<List<Guid>>("_assignedBranchIds")
                .HasColumnName("assigned_branch_ids")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
        });

        // 12. PickupAuthorization (Phase 2)
        modelBuilder.Entity<PickupAuthorization>(b =>
        {
            b.ToTable("pickup_authorization");
            b.HasKey(x => x.Id);
            b.Property(x => x.PhoneNumber).HasConversion(phoneConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 13. ChildPickupLog (Phase 2)
        modelBuilder.Entity<ChildPickupLog>(b =>
        {
            b.ToTable("child_pickup_log");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.PickedUpAtUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 13a. StudentActivityTimeline (Phase 2 & Data & Form Spec Module 10)
        modelBuilder.Entity<StudentActivityTimeline>(b =>
        {
            b.ToTable("student_activity_timeline");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(256);
            b.Property(x => x.Description).HasMaxLength(2000);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.OccurredAtUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 13b. CustomFieldDefinition & CustomFieldValue (Phase 2 & Data & Form Spec Module 34)
        modelBuilder.Entity<CustomFieldDefinition>(b =>
        {
            b.ToTable("custom_field_definition");
            b.HasKey(x => x.Id);
            b.Property(x => x.EntityType).IsRequired().HasMaxLength(64);
            b.Property(x => x.FieldKey).IsRequired().HasMaxLength(64);
            b.Property(x => x.LabelFa).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.EntityType, x.FieldKey }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CustomFieldValue>(b =>
        {
            b.ToTable("custom_field_value");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.DefinitionId, x.EntityId });
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 13b. Department (Data & Form Spec Module 03)
        modelBuilder.Entity<Department>(b =>
        {
            b.ToTable("department");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(150);
            b.Property(x => x.Code).HasMaxLength(32);
            b.Property(x => x.Description).HasMaxLength(500);
            b.HasIndex(x => new { x.TenantId, x.Name }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 14. CourseCategory (Phase 3 & Data & Form Spec Module 05)
        modelBuilder.Entity<CourseCategory>(b =>
        {
            b.ToTable("course_category");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(64);
            b.Property(x => x.Slug).IsRequired().HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.Slug }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 14a. Term (P1-010 & Data & Form Spec Module 04)
        modelBuilder.Entity<Term>(b =>
        {
            b.ToTable("term");
            b.HasKey(x => x.Id);
            b.Property(x => x.Name).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.IsActive });
            b.HasIndex(x => new { x.TenantId, x.StartsOn, x.EndsOn });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 14b. Holiday (P1-014)
        modelBuilder.Entity<Holiday>(b =>
        {
            b.ToTable("holiday");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.Date, x.BranchId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 15. Course (Phase 3 & Data & Form Spec Module 06)
        modelBuilder.Entity<Course>(b =>
        {
            b.ToTable("course");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.Property(x => x.Capacity).HasDefaultValue(12);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.CategoryId });
            b.HasIndex(x => new { x.TenantId, x.DepartmentId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 15a. CourseOffering (Data & Form Spec Module 07)
        modelBuilder.Entity<CourseOffering>(b =>
        {
            b.ToTable("course_offering");
            b.HasKey(x => x.Id);
            b.Property(x => x.BasePrice).HasConversion(moneyConverter);
            b.Property(x => x.RegistrationFee).HasConversion(moneyConverter);
            b.Property(x => x.MaterialFee).HasConversion(moneyConverter);
            b.Property(x => x.Notes).HasMaxLength(500);
            b.HasIndex(x => new { x.TenantId, x.CourseId, x.BranchId, x.AcademicTermId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 17. CoursePrerequisite (Phase 3)
        modelBuilder.Entity<CoursePrerequisite>(b =>
        {
            b.ToTable("course_prerequisite");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.CourseId, x.PrerequisiteCourseId }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 18. CoursePackage (Phase 3)
        modelBuilder.Entity<CoursePackage>(b =>
        {
            b.ToTable("course_package");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 19. PackageAddon (Phase 3)
        modelBuilder.Entity<PackageAddon>(b =>
        {
            b.ToTable("package_addon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 20. TeacherCourseQualification (Phase 3)
        modelBuilder.Entity<TeacherCourseQualification>(b =>
        {
            b.ToTable("teacher_course_qualification");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.CourseId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 21. ClassGroup & ClassSchedulePattern (Phase 4)
        modelBuilder.Entity<ClassGroup>(b =>
        {
            b.ToTable("class_group");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(128);
            b.Property(x => x.Code).IsRequired().HasMaxLength(32);
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.BranchId });
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId });
            b.HasIndex(x => new { x.TenantId, x.CourseOfferingId });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            // اصلاح بحرانی: قبلاً این رابطه اصلاً map نشده بود — AddSchedulePattern() الگوی جدید را
            // فقط به لیست خصوصی _schedulePatterns اضافه می‌کرد، EF هرگز خبردار نمی‌شد، پس
            // POST /classes/{id}/patterns با موفقیت ۲۰۰ برمی‌گشت ولی الگو ذخیره نمی‌شد.
            b.HasMany(x => x.SchedulePatterns).WithOne().HasForeignKey(x => x.ClassGroupId).OnDelete(DeleteBehavior.Restrict);
            // Phase 6 (§29/§37): sessions carry attendance and session-credit history — deleting a class must never
            // silently erase them (was ON DELETE CASCADE by convention). Classes are soft-deleted.
            b.HasMany(x => x.Sessions).WithOne().HasForeignKey(x => x.ClassGroupId).OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<ClassSchedulePattern>(b =>
        {
            b.ToTable("class_schedule_pattern");
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).ValueGeneratedNever();
            b.HasIndex(x => new { x.ClassGroupId, x.DayOfWeek });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ClassSession>(b =>
        {
            b.ToTable("class_session");
            b.HasKey(x => x.Id);
            // Phase 6: Restrict (was Cascade) — attendance drives the session-credit ledger and payroll source data.
            b.HasMany(x => x.AttendanceRecords).WithOne().HasForeignKey(x => x.ClassSessionId).OnDelete(DeleteBehavior.Restrict);
            b.HasIndex(x => new { x.ClassGroupId, x.SessionNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId, x.ScheduledStartUtc });
            b.HasIndex(x => new { x.TenantId, x.ScheduledStartUtc });
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.ScheduledStartUtc });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceRecord>(b =>
        {
            b.ToTable("attendance_record");
            b.HasKey(x => x.Id);
            // Phase 6: one live record per (session, student) — every write path upserts, this closes the concurrent-insert
            // race that would double-count session credit. Created only when existing data has no duplicates (migration).
            b.HasIndex(x => new { x.TenantId, x.ClassSessionId, x.StudentPersonId }).IsUnique()
                .HasDatabaseName("UX_attendance_record_session_student").HasFilter("\"DeletedAtUtc\" IS NULL");
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.Status });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherSessionConfirmation>(b =>
        {
            b.ToTable("teacher_session_confirmation");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AttendanceCorrection>(b =>
        {
            b.ToTable("attendance_correction");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.AttendanceRecordId });
            b.HasIndex(x => new { x.TenantId, x.ClassSessionId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 22. PlacementTest (Phase 5)
        modelBuilder.Entity<PlacementTest>(b =>
        {
            b.ToTable("placement_test");
            b.HasKey(x => x.Id);
            b.Property(x => x.Fee).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.CourseId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 23. Enrollment (Phase 5)
        modelBuilder.Entity<Enrollment>(b =>
        {
            b.ToTable("enrollment");
            b.HasKey(x => x.Id);
            b.Property(x => x.FinalTuitionAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountApplied).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.StudentPersonId });
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasIndex(x => new { x.TenantId, x.EnrolledAtUtc });
            // Phase 3 (R-09): one live enrollment per (student, class) — PendingPayment(1)/Confirmed(2). DB-level guard
            // behind the registration workflow's own duplicate check; different class/term of the same course is allowed.
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.ClassGroupId })
                .IsUnique()
                .HasFilter("\"Status\" IN (1, 2) AND \"DeletedAtUtc\" IS NULL")
                .HasDatabaseName("UX_enrollment_active_student_class");
            // Phase 3: at most one enrollment per registration (a retried approval can never enroll twice).
            b.HasIndex(x => x.RegistrationId).IsUnique().HasFilter("\"RegistrationId\" IS NOT NULL");
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 24. ClassTransfer (Phase 5)
        modelBuilder.Entity<ClassTransfer>(b =>
        {
            b.ToTable("class_transfer");
            b.HasKey(x => x.Id);
            b.Property(x => x.TuitionDifference).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.EnrollmentId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 24a. DigitalEnrollmentContract (Data & Form Spec Module 11)
        modelBuilder.Entity<DigitalEnrollmentContract>(b =>
        {
            b.ToTable("digital_enrollment_contract");
            b.HasKey(x => x.Id);
            b.Property(x => x.ContractTrackingCode).IsRequired().HasMaxLength(64);
            b.Property(x => x.StudentFullName).IsRequired().HasMaxLength(128);
            b.HasIndex(x => new { x.TenantId, x.ContractTrackingCode }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.StudentId });
            // Phase 4: one contract per registration; template key/version snapshot.
            b.Property(x => x.TemplateKey).HasMaxLength(64);
            b.Property(x => x.StatusReason).HasMaxLength(500);
            b.HasIndex(x => x.RegistrationId).IsUnique().HasFilter("\"RegistrationId\" IS NOT NULL");
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 25. MakeupSessionRequest (Phase 6)
        modelBuilder.Entity<MakeupSessionRequest>(b =>
        {
            b.ToTable("makeup_session_request");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 25a. SafetyAlert (Child Safety Invariant)
        modelBuilder.Entity<SafetyAlert>(b =>
        {
            b.ToTable("safety_alert");
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).IsRequired().HasMaxLength(150);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasIndex(x => new { x.TenantId, x.Status, x.RaisedAtUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 26. Finance & Invoicing (Phase 7)
        modelBuilder.Entity<BillingAccount>(b =>
        {
            b.ToTable("billing_account");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.OwnerPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));

            // اصلاح بحرانی: قبلاً این رابطه اصلاً map نشده بود — RecordTransaction() یک AccountLedgerEntry
            // به لیست خصوصی _ledgerEntries اضافه می‌کرد ولی EF هرگز از وجودش خبردار نمی‌شد، پس هیچ سطری
            // در account_ledger واقعاً ذخیره نمی‌شد (فقط Balance روی خود BillingAccount درست می‌ماند).
            b.HasMany(x => x.LedgerEntries)
                .WithOne()
                .HasForeignKey(x => x.BillingAccountId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<AccountLedgerEntry>(b =>
        {
            b.ToTable("account_ledger");
            b.HasKey(x => x.Id);
            // همان دلیل ValueGeneratedNever در InvoiceItem: این entity هم فقط از طریق
            // BillingAccount.RecordTransaction() (نه Add صریح) کشف می‌شود.
            b.Property(x => x.Id).ValueGeneratedNever();
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.BalanceAfter).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.BillingAccountId, x.CreatedAtUtc });
            b.HasIndex(x => x.CorrelationId);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Invoice>(b =>
        {
            b.ToTable("invoice");
            b.HasKey(x => x.Id);
            b.Property(x => x.InvoiceNumber).IsRequired().HasMaxLength(32);
            b.Property(x => x.TotalAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.Property(x => x.RefundedAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasIndex(x => new { x.TenantId, x.DueDateUtc });
            b.HasIndex(x => new { x.TenantId, x.CreatedAtUtc });
            // Phase 3: one invoice per registration (retry-safe) and the join used by branch revenue attribution.
            b.HasIndex(x => x.RegistrationId).IsUnique().HasFilter("\"RegistrationId\" IS NOT NULL");
            // Phase 6 (§29): invoice lines and installments are financial history — never physically deleted with (or
            // orphaned from) their invoice. Was ON DELETE CASCADE by convention; invoices are cancelled/soft-deleted.
            b.HasMany(x => x.Items).WithOne().HasForeignKey(x => x.InvoiceId).OnDelete(DeleteBehavior.Restrict);
            b.HasMany(x => x.Installments).WithOne().HasForeignKey(x => x.InvoiceId).OnDelete(DeleteBehavior.Restrict);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<InvoiceItem>(b =>
        {
            b.ToTable("invoice_item");
            b.HasKey(x => x.Id);
            // اصلاح بحرانی: چون Id از قبل توسط دامنه ست می‌شود (نه توسط DB)، بدون این خط EF آیتم‌های
            // جدیدی که فقط از طریق Invoice.AddItem() (نه Add() صریح) کشف می‌شوند را Modified علامت
            // می‌زند و DbUpdateConcurrencyException می‌دهد چون چنین ردیفی اصلاً در DB وجود ندارد.
            b.Property(x => x.Id).ValueGeneratedNever();
            b.Property(x => x.UnitPrice).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Installment>(b =>
        {
            b.ToTable("installment");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.PaidAmount).HasConversion(moneyConverter);
            b.Property(x => x.PenaltyAmount).HasConversion(moneyConverter);
            // Phase 6: one live installment per number per invoice (a second schedule can no longer be added — see the
            // /invoices/{id}/installments guard). Created only when existing data has no duplicates (migration).
            b.HasIndex(x => new { x.TenantId, x.InvoiceId, x.InstallmentNumber }).IsUnique()
                .HasDatabaseName("UX_installment_invoice_number").HasFilter("\"DeletedAtUtc\" IS NULL");
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PaymentTransaction>(b =>
        {
            b.ToTable("payment_transaction");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasIndex(x => new { x.TenantId, x.CreatedAtUtc });
            // Phase 4: verify/callback look a transaction up by its gateway code (the anonymous gateway return has no tenant).
            b.Property(x => x.FailureReason).HasMaxLength(256);
            b.HasIndex(x => x.PaymentCode);
            // Phase 6: a gateway code identifies exactly one attempt (the anonymous callback resolves the tenant from it).
            // Created only when existing data has no duplicates (migration).
            b.HasIndex(x => new { x.PaymentCode, x.GatewayProvider }).IsUnique()
                .HasDatabaseName("UX_payment_transaction_gateway_code").HasFilter("\"PaymentCode\" IS NOT NULL");
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 27. Outbox
        // InvoiceSequenceCounter — one row per tenant, protected by row version
        modelBuilder.Entity<InvoiceSequenceCounter>(b =>
        {
            b.ToTable("invoice_sequence_counter");
            b.HasKey(x => x.TenantId);
            // Phase 3: CurrentValue is the optimistic concurrency token (and registrations row-lock the counter). The former
            // RowVersion column was a SQL-Server-style rowversion that PostgreSQL never generates, so the first counter
            // row of a tenant could never be inserted (NOT NULL violation) — dropped in Phase3RegistrationEnrollmentFlow.
            b.Property(x => x.CurrentValue).IsConcurrencyToken();
        });

        modelBuilder.Entity<TenantSequence>(b =>
        {
            b.ToTable("tenant_sequence");
            b.HasKey(x => new { x.TenantId, x.Name });
            b.Property(x => x.Name).HasMaxLength(64);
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
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // P1-037: Sync Command Log (ماندگار، جایگزین Dictionary در حافظه OfflineSyncEngine)
        modelBuilder.Entity<SyncCommandLogEntry>(b =>
        {
            b.ToTable("sync_command_log");
            b.HasKey(x => x.CommandId);
            b.HasIndex(x => x.TenantId);
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // P1-038: Sync Change Feed (ماندگار، جایگزین List در حافظه OfflineSyncEngine)
        modelBuilder.Entity<SyncChangeFeedEntry>(b =>
        {
            b.ToTable("sync_change_feed");
            b.HasKey(x => x.SequenceNumber);
            b.Property(x => x.SequenceNumber).ValueGeneratedOnAdd();
            b.HasIndex(x => new { x.TenantId, x.SequenceNumber });
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 29. Session Credit Ledger
        modelBuilder.Entity<SessionCreditLedgerEntry>(b =>
        {
            b.ToTable("session_credit_ledger");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentId, x.ClassGroupId });
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 30. Form Template
        var formFieldsConverter = new ValueConverter<List<FormFieldDefinition>, string>(
            v => System.Text.Json.JsonSerializer.Serialize(v, (System.Text.Json.JsonSerializerOptions?)null),
            v => System.Text.Json.JsonSerializer.Deserialize<List<FormFieldDefinition>>(v, (System.Text.Json.JsonSerializerOptions?)null) ?? new List<FormFieldDefinition>());

        modelBuilder.Entity<FormTemplate>(b =>
        {
            b.ToTable("form_template");
            b.HasKey(x => x.Id);
            // اصلاح بحرانی: Fields قبلاً Ignore بود — AddField() در حافظه کار می‌کرد ولی هیچ‌وقت ذخیره نمی‌شد.
            // Ignore(x => x.Fields) این‌جا هنوز لازم است چون FormFieldDefinition برای EF شبیه یک entity واقعی
            // به نظر می‌رسد و convention سعی می‌کند برایش جدول/PK بسازد؛ داده واقعی از طریق فیلد خصوصی زیر می‌رود.
            b.Ignore(x => x.Fields);
            b.Property<List<FormFieldDefinition>>("_fields")
                .HasConversion(formFieldsConverter)
                .HasColumnName("fields_json")
                .UsePropertyAccessMode(PropertyAccessMode.Field);
            b.HasIndex(x => new { x.TenantId, x.Key, x.Version });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 31. Form Submission
        modelBuilder.Entity<FormSubmission>(b =>
        {
            b.ToTable("form_submission");
            b.HasKey(x => x.Id);
            b.Ignore(x => x.Signature);
            b.HasIndex(x => new { x.TenantId, x.FormTemplateId });
        });

        // 31a. Workflow (P2-005) — قبلاً هیچ DbSet/جدولی نداشت، endpointها فقط شیء در حافظه می‌ساختند
        modelBuilder.Entity<WorkflowDefinition>(b =>
        {
            b.ToTable("workflow_definition");
            b.HasKey(x => x.Id);
            b.HasMany(x => x.Steps).WithOne().HasForeignKey(s => s.WorkflowDefinitionId).OnDelete(DeleteBehavior.Cascade);
            b.HasIndex(x => new { x.TenantId, x.Key }).IsUnique();
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<WorkflowStep>(b =>
        {
            b.ToTable("workflow_step");
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).ValueGeneratedNever();
            b.Property(x => x.AllowedActions).HasColumnName("allowed_actions");
            b.HasIndex(x => x.WorkflowDefinitionId);
        });

        modelBuilder.Entity<WorkflowInstance>(b =>
        {
            b.ToTable("workflow_instance");
            b.HasKey(x => x.Id);
            b.HasMany(x => x.Logs).WithOne().HasForeignKey(l => l.WorkflowInstanceId).OnDelete(DeleteBehavior.Cascade);
            b.HasIndex(x => new { x.TenantId, x.CurrentRoleRequired, x.Status });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<WorkflowActivityLog>(b =>
        {
            b.ToTable("workflow_activity_log");
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).ValueGeneratedNever();
            b.HasIndex(x => x.WorkflowInstanceId);
        });

        // 31b. Automation Engine (P2-040) — قبلاً هیچ DbSet/جدولی نداشت
        modelBuilder.Entity<AutomationRule>(b =>
        {
            b.ToTable("automation_rule");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.TriggerEvent });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<AutomationExecutionLog>(b =>
        {
            b.ToTable("automation_execution_log");
            b.HasKey(x => x.Id);
            b.HasIndex(x => x.RuleId);
        });

        // 32. Lead & CRM
        modelBuilder.Entity<Lead>(b =>
        {
            b.ToTable("lead");
            b.HasKey(x => x.Id);
            b.Property(x => x.Mobile).HasConversion(phoneConverter);
            // اصلاح بحرانی: Activities قبلاً Ignore بود — lead.AddActivity() در حافظه کار می‌کرد ولی هیچ‌وقت ذخیره نمی‌شد
            b.HasMany(x => x.Activities).WithOne().HasForeignKey(a => a.LeadId).OnDelete(DeleteBehavior.Cascade);
            b.HasIndex(x => new { x.TenantId, x.Stage });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<LeadActivity>(b =>
        {
            b.ToTable("lead_activity");
            b.HasKey(x => x.Id);
            // اضافه‌شده فقط از طریق Lead.AddActivity() (mutation مجموعه aggregate) — بدون این EF آن را Modified می‌شناسد نه Added
            b.Property(x => x.Id).ValueGeneratedNever();
            b.HasIndex(x => x.LeadId);
        });

        // 33. Student Wallet
        modelBuilder.Entity<StudentWallet>(b =>
        {
            b.ToTable("student_wallet");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.HasMany(x => x.Transactions).WithOne().HasForeignKey(x => x.WalletId).OnDelete(DeleteBehavior.Restrict);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId }).IsUnique();
        });

        modelBuilder.Entity<WalletTransaction>(b =>
        {
            b.ToTable("wallet_transaction");
            b.HasKey(x => x.Id);
            // همان دلیل ValueGeneratedNever در InvoiceItem/AccountLedgerEntry: فقط از طریق
            // StudentWallet.TopUp/PayInvoice/Refund (نه Add صریح) کشف می‌شود.
            b.Property(x => x.Id).ValueGeneratedNever();
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.BalanceAfter).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.WalletId, x.CreatedAtUtc });
        });

        // 34. Corporate Contract
        modelBuilder.Entity<CorporateContract>(b =>
        {
            b.ToTable("corporate_contract");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.OrganizationId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 35. Certificate
        modelBuilder.Entity<Certificate>(b =>
        {
            b.ToTable("certificate");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.VerificationCode }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 36. Sayad Cheque
        modelBuilder.Entity<SayadCheque>(b =>
        {
            b.ToTable("sayad_cheque");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.SayadId16Digits });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPayrollPeriod>(b =>
        {
            b.ToTable("teacher_payroll_period");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 38. Academy Events
        modelBuilder.Entity<AcademyEvent>(b =>
        {
            b.ToTable("academy_event");
            b.HasKey(x => x.Id);
            b.Property(x => x.TicketPrice).HasConversion(moneyConverter);
            b.Ignore(x => x.Registrations);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<EventRegistration>(b =>
        {
            b.ToTable("event_registration");
            b.HasKey(x => x.Id);
            b.Property(x => x.TicketPricePaid).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 39. Assessments & Reports
        modelBuilder.Entity<StudentAssessment>(b =>
        {
            b.ToTable("student_assessment");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ProgressReportCard>(b =>
        {
            b.ToTable("progress_report_card");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // 40. Waitlist, Digital Contract, Rewards, Online Classroom & Hardware
        modelBuilder.Entity<CourseWaitlistEntry>(b =>
        {
            b.ToTable("course_waitlist");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.Status });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });



        modelBuilder.Entity<DocumentSignature>(b =>
        {
            b.ToTable("document_signature");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RewardStoreItem>(b =>
        {
            b.ToTable("reward_store_item");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<StudentGamificationProfile>(b =>
        {
            b.ToTable("student_gamification_profile");
            b.HasKey(x => x.Id);
            b.Ignore(x => x.Badges);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<BadgeAward>(b =>
        {
            b.ToTable("badge_award");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<OnlineClassroomSession>(b =>
        {
            b.ToTable("online_classroom_session");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId });
            b.HasIndex(x => new { x.TenantId, x.TeacherPersonId });
            b.HasIndex(x => new { x.TenantId, x.Status });
            b.HasIndex(x => new { x.TenantId, x.ScheduledStartUtc });
            b.HasMany(x => x.Recordings).WithOne().HasForeignKey(x => x.OnlineSessionId).OnDelete(DeleteBehavior.Cascade);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<WhiteboardRecordingArchive>(b =>
        {
            b.ToTable("whiteboard_recording_archive");
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).ValueGeneratedNever();
            b.HasIndex(x => new { x.TenantId, x.OnlineSessionId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<WebAuthnCredential>(b =>
        {
            b.ToTable("webauthn_credential");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<KioskDevice>(b =>
        {
            b.ToTable("kiosk_device");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NfcCardBinding>(b =>
        {
            b.ToTable("nfc_card_binding");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<StudentAccessEvent>(b =>
        {
            b.ToTable("student_access_event");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentId, x.TimestampUtc });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<UserAccessEvent>(b =>
        {
            b.ToTable("user_access_event");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.UserId, x.TimestampUtc });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<StaffTimeLog>(b =>
        {
            b.ToTable("staff_time_log");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StaffPersonId, x.WorkDate });
            b.HasQueryFilter(x => _tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId);
        });

        modelBuilder.Entity<EquipmentAsset>(b =>
        {
            b.ToTable("equipment_asset");
            b.HasKey(x => x.Id);
            b.Property(x => x.DailyOverdueFine).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<EquipmentLoanRecord>(b =>
        {
            b.ToTable("equipment_loan_record");
            b.HasKey(x => x.Id);
            b.Property(x => x.DepositAmount).HasConversion(moneyConverter);
            b.Property(x => x.OverdueFinePaid).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // Phase 2 (P0): file ownership record — every download/delete authorizes against this row.
        modelBuilder.Entity<StoredFileRecord>(b =>
        {
            b.ToTable("stored_file");
            b.HasKey(x => x.Id);
            b.Property(x => x.Category).HasMaxLength(64);
            b.Property(x => x.OriginalFileName).HasMaxLength(260);
            b.Property(x => x.ContentType).HasMaxLength(128);
            b.Property(x => x.StorageKey).HasMaxLength(512);
            b.HasIndex(x => new { x.TenantId, x.OwnerPersonId });
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // Phase 3 — Registration aggregate (docs/registration-domain-decision.md).
        modelBuilder.Entity<RegistrationApplication>(b =>
        {
            b.ToTable("registration");
            b.HasKey(x => x.Id);
            b.Property(x => x.ApplicationNumber).IsRequired().HasMaxLength(32);
            b.Property(x => x.IdempotencyKey).IsRequired().HasMaxLength(128);
            b.Property(x => x.RequestHash).IsRequired().HasMaxLength(64);
            b.Property(x => x.CourseTitle).HasMaxLength(200);
            b.Property(x => x.LevelTitle).HasMaxLength(200);
            b.Property(x => x.ClassTitle).HasMaxLength(200);
            b.Property(x => x.CouponCode).HasMaxLength(64);
            b.Property(x => x.DiscountReason).HasMaxLength(500);
            b.Property(x => x.StatusReason).HasMaxLength(500);
            b.Property(x => x.DiscountSource).HasMaxLength(500);
            b.Property(x => x.DiscountPercent).HasPrecision(5, 2);
            b.Property(x => x.BasePrice).HasConversion(moneyConverter);
            b.Property(x => x.RegistrationFee).HasConversion(moneyConverter);
            b.Property(x => x.MaterialFee).HasConversion(moneyConverter);
            b.Property(x => x.TotalAmount).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.Property(x => x.FinalAmount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.ApplicationNumber }).IsUnique();
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique();
            // One open registration per (student, class): Draft(1)/PendingApproval(2)/PendingPayment(3)/Waitlisted(7).
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.ClassGroupId })
                .IsUnique()
                .HasFilter("\"Status\" IN (1, 2, 3, 7) AND \"DeletedAtUtc\" IS NULL")
                .HasDatabaseName("UX_registration_open_student_class");
            b.HasIndex(x => new { x.TenantId, x.ClassGroupId, x.Status });
            b.HasIndex(x => new { x.TenantId, x.BranchId, x.CreatedAtUtc });
            b.HasIndex(x => x.InvoiceId);
            // Phase 4: a student redeems a referral discount at most once (live registrations; cancelled/rejected free it).
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId })
                .IsUnique()
                .HasFilter("\"DiscountKind\" = 4 AND \"Status\" NOT IN (5, 6) AND \"DeletedAtUtc\" IS NULL")
                .HasDatabaseName("UX_registration_referral_once_per_student");
            b.HasIndex(x => new { x.TenantId, x.PayerPersonId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PersonDocument>(b =>
        {
            b.ToTable("person_document");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PkiSignedDocumentToken>(b =>
        {
            b.ToTable("pki_signed_token");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<WebhookSubscription>(b =>
        {
            b.ToTable("webhook_subscription");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ReferralCode>(b =>
        {
            b.ToTable("referral_code");
            b.HasKey(x => x.Id);
            // Phase 4: registration referral lookup by code (unique per tenant, as in db/schema.sql).
            b.HasIndex(x => new { x.TenantId, x.Code }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CoursePackage>(b =>
        {
            b.ToTable("course_package");
            b.HasKey(x => x.Id);
            b.Property(x => x.Price).HasConversion(moneyConverter);
            b.Property(x => x.DiscountAmount).HasConversion(moneyConverter);
            b.HasMany(x => x.Addons).WithOne().HasForeignKey(x => x.CoursePackageId);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<PackageAddon>(b =>
        {
            b.ToTable("package_addon");
            b.HasKey(x => x.Id);
            b.Property(x => x.Price).HasConversion(moneyConverter);
        });

        // Phase 6: a second Installment configuration block used to live here; being later, its query filter replaced the
        // one above and dropped the soft-delete condition (soft-deleted installments were visible). Removed.

        modelBuilder.Entity<TenantPaymentConfig>(b =>
        {
            b.ToTable("tenant_payment_config");
            b.HasKey(x => x.Id);
            b.Property(x => x.Provider).HasConversion<string>();
            b.Property(x => x.MerchantDisplayName).HasMaxLength(200);
            b.Property(x => x.CredentialHint).HasMaxLength(100);
            // One live row per tenant + provider; replaced rows are soft-deleted (history kept), so the uniqueness only
            // covers live rows — otherwise re-configuring a gateway would violate the index (Phase 6).
            b.HasIndex(x => new { x.TenantId, x.Provider }).IsUnique().HasFilter("\"DeletedAtUtc\" IS NULL");
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RenewalOffer>(b =>
        {
            b.ToTable("renewal_offer");
            b.HasKey(x => x.Id);
            b.Property(x => x.SpecialPrice).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<TeacherPrivateFeedback>(b =>
        {
            b.ToTable("teacher_private_feedback");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CourseNpsSurvey>(b =>
        {
            b.ToTable("course_nps_survey");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<GeneralFeedback>(b =>
        {
            b.ToTable("general_feedback");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CampaignLandingPage>(b =>
        {
            b.ToTable("campaign_landing_page");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.Slug }).IsUnique();
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<LandingLeadConversion>(b =>
        {
            b.ToTable("landing_lead_conversion");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.LandingPageId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<LoyaltyPointLedgerEntry>(b =>
        {
            b.ToTable("loyalty_point_ledger_entry");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.StudentPersonId, x.CreatedAtUtc });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Expense>(b =>
        {
            b.ToTable("expense");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ManualPaymentReceipt>(b =>
        {
            b.ToTable("manual_payment_receipt");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RefundRecord>(b =>
        {
            b.ToTable("refund_record");
            b.HasKey(x => x.Id);
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.InvoiceId });
            // Phase 4: one logical refund per Idempotency-Key; per-payment refunds are summed by PaymentTransactionId.
            b.Property(x => x.IdempotencyKey).HasMaxLength(128);
            b.Property(x => x.RequestHash).HasMaxLength(64);
            b.HasIndex(x => new { x.TenantId, x.IdempotencyKey }).IsUnique().HasFilter("\"IdempotencyKey\" IS NOT NULL");
            b.HasIndex(x => x.PaymentTransactionId);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Certificate>(b =>
        {
            b.ToTable("certificate");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<HomeworkAssignment>(b =>
        {
            b.ToTable("homework_assignment");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<HomeworkSubmission>(b =>
        {
            b.ToTable("homework_submission");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<Announcement>(b =>
        {
            b.ToTable("announcement");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<AnnouncementReadLog>(b =>
        {
            b.ToTable("announcement_read_log");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<RoomBooking>(b =>
        {
            b.ToTable("room_booking");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<ExhibitionArtwork>(b =>
        {
            b.ToTable("exhibition_artwork");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<SmsCampaign>(b =>
        {
            b.ToTable("sms_campaign");
            b.HasKey(x => x.Id);
            b.Property(x => x.TotalCost).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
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
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NotificationMessage>(b =>
        {
            b.ToTable("notification_message");
            b.HasKey(x => x.Id);
            b.Property(x => x.Cost).HasConversion(moneyConverter);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<NotificationTemplate>(b =>
        {
            b.ToTable("notification_template");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        // اضافه‌شده: TenantSmsWallet اصلاً DbSet/جدول نداشت — /notifications/send و /wallet/charge کاملاً جعلی بودند
        modelBuilder.Entity<TenantSmsWallet>(b =>
        {
            b.ToTable("tenant_sms_wallet");
            b.HasKey(x => x.Id);
            b.Property(x => x.Balance).HasConversion(moneyConverter);
            b.Property(x => x.UnitPricePerSmsPart).HasConversion(moneyConverter);
            b.HasMany(x => x.Transactions).WithOne().HasForeignKey(x => x.WalletId).OnDelete(DeleteBehavior.Restrict);
            b.HasIndex(x => x.TenantId).IsUnique();
        });

        modelBuilder.Entity<SmsWalletTransaction>(b =>
        {
            b.ToTable("sms_wallet_transaction");
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).ValueGeneratedNever();
            b.Property(x => x.Amount).HasConversion(moneyConverter);
            b.Property(x => x.BalanceAfter).HasConversion(moneyConverter);
            b.HasIndex(x => new { x.TenantId, x.WalletId });
        });

        modelBuilder.Entity<StudentSelfServiceRequest>(b =>
        {
            b.ToTable("student_self_service_request");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CorporateOrganization>(b =>
        {
            b.ToTable("corporate_organization");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CorporateContract>(b =>
        {
            b.ToTable("corporate_contract");
            b.HasKey(x => x.Id);
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });

        modelBuilder.Entity<CorporateEmployee>(b =>
        {
            b.ToTable("corporate_employee");
            b.HasKey(x => x.Id);
            b.HasIndex(x => new { x.TenantId, x.OrganizationId });
            b.HasQueryFilter(x => x.DeletedAtUtc == null && (_tenantContext.IsSystemContext || x.TenantId == _tenantContext.TenantId));
        });
    }

    public override async Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        if (_tenantContext.TenantId != Guid.Empty && !Database.IsInMemory())
        {
            await Database.ExecuteSqlRawAsync($"SET app.tenant_id = '{_tenantContext.TenantId}';", cancellationToken);
        }

        await AssignStudentNumbersAsync(cancellationToken);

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

    /// <summary>
    /// Phase 4: every new student profile gets its server-generated number here, whichever endpoint, import or
    /// workflow created it (one place instead of every creation path).
    /// </summary>
    private async Task AssignStudentNumbersAsync(CancellationToken ct)
    {
        var pending = ChangeTracker.Entries<StudentProfile>()
            .Where(e => e.State == EntityState.Added && e.Entity.StudentNumber == null)
            .Select(e => e.Entity)
            .ToList();
        foreach (var group in pending.GroupBy(p => p.TenantId))
        {
            var ordered = group.OrderBy(p => p.CreatedAtUtc).ToList();
            var last = await NextSequenceBlockAsync(group.Key, StudentProfile.StudentNumberSequence, ordered.Count, ct);
            var next = last - ordered.Count + 1;
            foreach (var profile in ordered)
                profile.AssignStudentNumber(next++);
        }
    }

    /// <summary>Reserves <paramref name="count"/> consecutive values and returns the last one.</summary>
    public async Task<long> NextSequenceBlockAsync(Guid tenantId, string name, int count, CancellationToken ct = default)
    {
        if (Database.IsRelational())
        {
            var values = await Database.SqlQueryRaw<long>(
                "INSERT INTO tenant_sequence (\"TenantId\", \"Name\", \"CurrentValue\") VALUES ({0}, {1}, {2}) " +
                "ON CONFLICT (\"TenantId\", \"Name\") DO UPDATE SET \"CurrentValue\" = tenant_sequence.\"CurrentValue\" + EXCLUDED.\"CurrentValue\" " +
                "RETURNING \"CurrentValue\" AS \"Value\"", tenantId, name, (long)count).ToListAsync(ct);
            return values.Single();
        }

        // In-memory provider (tests): single-threaded per context; the tracked row is saved with this SaveChanges.
        var row = TenantSequences.Local.FirstOrDefault(x => x.TenantId == tenantId && x.Name == name)
                  ?? await TenantSequences.FirstOrDefaultAsync(x => x.TenantId == tenantId && x.Name == name, ct);
        if (row == null)
        {
            row = new TenantSequence { TenantId = tenantId, Name = name, CurrentValue = 0 };
            TenantSequences.Add(row);
        }
        row.CurrentValue += count;
        return row.CurrentValue;
    }
}


