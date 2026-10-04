using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum SubscriptionPlan
{
    Starter = 1,
    Professional = 2,
    Enterprise = 3
}

public sealed class TenantFeatureFlagManager
{
    private static readonly HashSet<string> StarterFeatures = new(StringComparer.OrdinalIgnoreCase)
    {
        "CoreAcademic", "Attendance", "Invoicing", "StudentPortals"
    };

    private static readonly HashSet<string> ProfessionalFeatures = new(StringComparer.OrdinalIgnoreCase)
    {
        "CoreAcademic", "Attendance", "Invoicing", "StudentPortals",
        "CustomSmsLine", "BiAnalytics", "NpsSurveys", "Workflows"
    };

    private static readonly HashSet<string> EnterpriseFeatures = new(StringComparer.OrdinalIgnoreCase)
    {
        "CoreAcademic", "Attendance", "Invoicing", "StudentPortals",
        "CustomSmsLine", "BiAnalytics", "NpsSurveys", "Workflows",
        "KioskAttendance", "B2BPortals", "Webhooks", "CustomDomain", "MultiBranch"
    };

    public bool IsFeatureEnabled(SubscriptionPlan plan, string featureKey)
    {
        var features = plan switch
        {
            SubscriptionPlan.Starter => StarterFeatures,
            SubscriptionPlan.Professional => ProfessionalFeatures,
            SubscriptionPlan.Enterprise => EnterpriseFeatures,
            _ => StarterFeatures
        };

        return features.Contains(featureKey);
    }
}

public sealed class CorporateOrganization : AggregateRoot<Guid>
{
    public string OrgName { get; private set; } = string.Empty;
    public string RegistrationNumber { get; private set; } = string.Empty;
    public string ContactPhone { get; private set; } = string.Empty;
    public string? Email { get; private set; }
    public bool IsActive { get; private set; } = true;

    private CorporateOrganization() { }

    public static CorporateOrganization Create(
        Guid tenantId,
        string orgName,
        string registrationNumber,
        string contactPhone,
        string? email = null,
        bool isActive = true)
    {
        return new CorporateOrganization
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            OrgName = orgName.Trim(),
            RegistrationNumber = registrationNumber.Trim(),
            ContactPhone = contactPhone.Trim(),
            Email = email?.Trim(),
            IsActive = isActive,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class CorporateContract : AggregateRoot<Guid>
{
    public Guid OrganizationId { get; private set; }
    public string ContractTitle { get; private set; } = string.Empty;
    public decimal EmployerSharePercentage { get; private set; }
    public decimal EmployeeSharePercentage { get; private set; }
    public int MaxStudentsQuota { get; private set; }
    public DateTime StartDateUtc { get; private set; }
    public DateTime EndDateUtc { get; private set; }
    public bool IsActive { get; private set; } = true;

    private CorporateContract() { }

    public static Result<CorporateContract> Create(
        Guid tenantId,
        Guid organizationId,
        string contractTitle,
        decimal employerSharePercentage,
        decimal employeeSharePercentage,
        int maxStudentsQuota,
        DateTime startDateUtc,
        DateTime endDateUtc)
    {
        if (employerSharePercentage + employeeSharePercentage != 100m)
        {
            return Error.Validation("contract.invalid_shares", "مجموع سهم کارفرما و کارمند باید دقیقاً ۱۰۰ درصد باشد");
        }

        if (endDateUtc <= startDateUtc)
        {
            return Error.Validation("contract.invalid_dates", "تاریخ پایان قرارداد باید بعد از تاریخ شروع باشد");
        }

        return new CorporateContract
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            OrganizationId = organizationId,
            ContractTitle = contractTitle.Trim(),
            EmployerSharePercentage = employerSharePercentage,
            EmployeeSharePercentage = employeeSharePercentage,
            MaxStudentsQuota = maxStudentsQuota,
            StartDateUtc = startDateUtc,
            EndDateUtc = endDateUtc,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public (Money EmployerShare, Money EmployeeShare) CalculateShares(long totalTuitionRials)
    {
        var totalMoney = Money.FromRials(totalTuitionRials);
        var employerAmountRials = (long)Math.Round(totalTuitionRials * (EmployerSharePercentage / 100m));
        var employeeAmountRials = totalTuitionRials - employerAmountRials;

        return (Money.FromRials(employerAmountRials), Money.FromRials(employeeAmountRials));
    }
}

public sealed class CorporateEmployee : AggregateRoot<Guid>
{
    public Guid OrganizationId { get; private set; }
    public Guid ContractId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public Guid EnrollmentId { get; private set; }
    public string EmployeeFullName { get; private set; } = string.Empty;
    public bool IsActive { get; private set; } = true;

    private CorporateEmployee() { }

    public static Result<CorporateEmployee> Create(
        Guid tenantId,
        Guid organizationId,
        Guid contractId,
        Guid studentPersonId,
        Guid enrollmentId,
        string employeeFullName)
    {
        if (string.IsNullOrWhiteSpace(employeeFullName))
            return Error.Validation("corporate_employee.name_empty", "نام کارمند الزامی است");

        return new CorporateEmployee
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            OrganizationId = organizationId,
            ContractId = contractId,
            StudentPersonId = studentPersonId,
            EnrollmentId = enrollmentId,
            EmployeeFullName = employeeFullName.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

/// <summary>
/// شمارش‌های واقعی یک مستأجر که endpoint خروجی از دیتابیس می‌خواند و به سرویس می‌دهد.
/// AGENTS rule 11: مقادیر نمونه (۵ دوره/۱۴۰ هنرجو/۱۸۰ فاکتور) حذف شدند — خروجی whole-tenant نباید عدد جعلی داشته باشد.
/// </summary>
public sealed record TenantExportCounts(
    int TotalCourses,
    int TotalClasses,
    int TotalStudents,
    int TotalInvoices,
    long AuditLogCount,
    bool LedgerIntegrityVerified);

public sealed class TenantDataExportService
{
    public string GenerateExportJson(Guid tenantId, string tenantName, TenantExportCounts counts)
    {
        var exportPayload = new
        {
            tenantId = tenantId,
            tenantName = tenantName,
            exportedAtUtc = DateTime.UtcNow,
            schemaVersion = "2.0",
            modules = new
            {
                academic = new
                {
                    totalCourses = counts.TotalCourses,
                    totalClasses = counts.TotalClasses,
                    totalStudents = counts.TotalStudents
                },
                finance = new
                {
                    totalInvoices = counts.TotalInvoices,
                    ledgerIntegrityVerified = counts.LedgerIntegrityVerified
                },
                security = new
                {
                    // فقط تجمیع/شمارش است — هیچ ردیف شخصی (PII) در خروجی نیست.
                    privacySanitized = true,
                    auditLogCount = counts.AuditLogCount
                }
            }
        };

        var options = new JsonSerializerOptions
        {
            WriteIndented = true,
            Encoder = System.Text.Encodings.Web.JavaScriptEncoder.Create(System.Text.Unicode.UnicodeRanges.All)
        };

        return JsonSerializer.Serialize(exportPayload, options);
    }
}
