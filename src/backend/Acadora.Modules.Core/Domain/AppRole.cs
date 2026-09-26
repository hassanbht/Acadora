using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class AppRole : AggregateRoot<Guid>
{
    public string Name { get; private set; } = string.Empty;
    public string DisplayName { get; private set; } = string.Empty;
    public string? Description { get; private set; }
    public bool IsSystemRole { get; private set; } = false;

    private readonly List<string> _permissions = new();
    public IReadOnlyCollection<string> Permissions => _permissions.AsReadOnly();

    private AppRole() { }

    public static Result<AppRole> CreateCustom(
        Guid tenantId,
        string name,
        string displayName,
        string? description = null,
        IEnumerable<string>? permissions = null)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Error.Validation("role.name_empty", "نام نقش الزامی است");
        if (string.IsNullOrWhiteSpace(displayName))
            return Error.Validation("role.display_name_empty", "عنوان نمایشی نقش الزامی است");

        var role = new AppRole
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Name = name.Trim(),
            DisplayName = displayName.Trim(),
            Description = description?.Trim(),
            IsSystemRole = false,
            CreatedAtUtc = DateTime.UtcNow
        };

        if (permissions != null)
        {
            foreach (var perm in permissions)
            {
                role.AddPermission(perm);
            }
        }

        return role;
    }

    public static AppRole CreateSystemRole(
        Guid tenantId,
        string name,
        string displayName,
        string description,
        IEnumerable<string> permissions)
    {
        var role = new AppRole
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Name = name,
            DisplayName = displayName,
            Description = description,
            IsSystemRole = true,
            CreatedAtUtc = DateTime.UtcNow
        };

        foreach (var perm in permissions)
        {
            role.AddPermission(perm);
        }

        return role;
    }

    public Result UpdateDetails(string displayName, string? description)
    {
        if (string.IsNullOrWhiteSpace(displayName))
            return Error.Validation("role.display_name_empty", "عنوان نمایشی نقش الزامی است");

        DisplayName = displayName.Trim();
        Description = description?.Trim();
        UpdatedAtUtc = DateTime.UtcNow;
        return Result.Success();
    }

    public void AddPermission(string permission)
    {
        if (string.IsNullOrWhiteSpace(permission)) return;
        var p = permission.Trim().ToLowerInvariant();
        if (!_permissions.Contains(p))
        {
            _permissions.Add(p);
        }
    }

    public void RemovePermission(string permission)
    {
        if (string.IsNullOrWhiteSpace(permission)) return;
        var p = permission.Trim().ToLowerInvariant();
        _permissions.Remove(p);
    }

    public void SetPermissions(IEnumerable<string> permissions)
    {
        _permissions.Clear();
        foreach (var p in permissions)
        {
            AddPermission(p);
        }
        UpdatedAtUtc = DateTime.UtcNow;
    }

    public static IReadOnlyList<AppRole> CreateDefaultSystemRoles(Guid tenantId)
    {
        return
        [
            CreateSystemRole(tenantId, "AcademyOwner", "مالک آموزشگاه", "دسترسی کامل به تمام بخش‌ها، تنظیمات و گزارش‌های مالی",
                [ "*" ]),

            CreateSystemRole(tenantId, "AcademyManager", "مدیر کل آموزشگاه", "مدیریت اجرایی، آموزشی و نظارت بر پرسنل و کلاس‌ها",
                [
                    AppPermissions.BranchesRead, AppPermissions.BranchesManage,
                    AppPermissions.RoomsRead, AppPermissions.RoomsManage,
                    AppPermissions.UsersRead, AppPermissions.UsersManage,
                    AppPermissions.RolesRead,
                    AppPermissions.StudentsRead, AppPermissions.StudentsCreate, AppPermissions.StudentsUpdate,
                    AppPermissions.GuardiansRead, AppPermissions.GuardiansManage,
                    AppPermissions.TeachersRead, AppPermissions.TeachersManage, AppPermissions.StaffManage,
                    AppPermissions.CoursesRead, AppPermissions.CoursesManage,
                    AppPermissions.ClassesRead, AppPermissions.ClassesManage, AppPermissions.ClassesSchedule,
                    AppPermissions.SessionsRead, AppPermissions.SessionsManage,
                    AppPermissions.AttendanceRead, AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize, AppPermissions.AttendanceCorrect,
                    AppPermissions.FinanceRead, AppPermissions.FinanceInvoicesManage, AppPermissions.FinanceCollect, AppPermissions.FinancePayrollManage,
                    AppPermissions.CrmLeadsRead, AppPermissions.CrmLeadsManage,
                    AppPermissions.CommsSend, AppPermissions.FilesManage,
                    AppPermissions.ReportsView, AppPermissions.ReportsFinance, AppPermissions.AuditView,
                    // Phase 1: مدیر کل = داده کل آموزشگاه (همه شعبه‌ها).
                    AppPermissions.ScopeAllBranches
                ]),

            CreateSystemRole(tenantId, "BranchManager", "مدیر شعبه", "مدیریت امور شعبه اختصاص‌یافته، کلاس‌ها و مربیان",
                [
                    AppPermissions.BranchesRead,
                    AppPermissions.RoomsRead, AppPermissions.RoomsManage,
                    AppPermissions.StudentsRead, AppPermissions.StudentsCreate, AppPermissions.StudentsUpdate,
                    AppPermissions.GuardiansRead, AppPermissions.GuardiansManage,
                    AppPermissions.TeachersRead,
                    AppPermissions.CoursesRead,
                    AppPermissions.ClassesRead, AppPermissions.ClassesManage, AppPermissions.ClassesSchedule,
                    AppPermissions.SessionsRead, AppPermissions.SessionsManage,
                    AppPermissions.AttendanceRead, AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize,
                    AppPermissions.FinanceRead, AppPermissions.FinanceCollect,
                    AppPermissions.CrmLeadsRead, AppPermissions.CrmLeadsManage,
                    AppPermissions.CommsSend, AppPermissions.FilesManage,
                    // Phase 2 (P2): branch revenue/KPIs — computed only over the manager's assigned branches.
                    AppPermissions.ReportsView, AppPermissions.ReportsFinance
                ]),

            CreateSystemRole(tenantId, "Receptionist", "منشی و پذیرش", "پذیرش هنرجو، صدور فاکتور، دریافت شهریه و ثبت حضور و غیاب",
                [
                    AppPermissions.BranchesRead,
                    AppPermissions.RoomsRead,
                    AppPermissions.StudentsRead, AppPermissions.StudentsCreate, AppPermissions.StudentsUpdate,
                    AppPermissions.GuardiansRead, AppPermissions.GuardiansManage,
                    AppPermissions.CoursesRead,
                    AppPermissions.ClassesRead,
                    AppPermissions.SessionsRead,
                    AppPermissions.AttendanceRead, AppPermissions.AttendanceMark,
                    AppPermissions.FinanceRead, AppPermissions.FinanceInvoicesManage, AppPermissions.FinanceCollect,
                    AppPermissions.CrmLeadsRead, AppPermissions.CrmLeadsManage,
                    AppPermissions.CommsSend, AppPermissions.FilesManage
                ]),

            CreateSystemRole(tenantId, "Accountant", "حسابدار", "مدیریت صورتحساب‌ها، اقساط، پرداختی‌ها، استرداد و محاسبه حقوق مدرسین",
                [
                    AppPermissions.StudentsRead,
                    AppPermissions.FinanceRead, AppPermissions.FinanceInvoicesManage, AppPermissions.FinanceCollect,
                    AppPermissions.FinanceRefund, AppPermissions.FinancePayrollManage,
                    AppPermissions.ReportsFinance,
                    // Phase 1: حسابداری در سطح آموزشگاه؛ برای حسابدار شعبه، مالک این مجوز را حذف و شعبه تخصیص می‌دهد.
                    AppPermissions.ScopeAllBranches
                ]),

            CreateSystemRole(tenantId, "Teacher", "مدرس / استاد", "مشاهده کلاس‌های خود، ثبت حضور و غیاب و نهایی‌سازی جلسات",
                [
                    AppPermissions.ClassesRead,
                    AppPermissions.SessionsRead,
                    AppPermissions.AttendanceRead, AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize,
                    AppPermissions.FinancePayrollViewOwn
                ]),

            CreateSystemRole(tenantId, "Student", "هنرجو / دانش‌آموز", "مشاهده دوره‌ها، جلسات، وضعیت حضور و پرداخت فاکتورها",
                [
                    // Phase 1: classes/sessions/attendance/finance.read (کل آموزشگاه) حذف شد؛ داده خود هنرجو فقط از
                    // /api/v1/me/student/* و با دامنه «خود شخص» خوانده می‌شود.
                    AppPermissions.CoursesRead,
                    AppPermissions.FinancePayOnline
                ]),

            CreateSystemRole(tenantId, "Guardian", "ولی / سرپرست", "مشاهده وضعیت فرزندان، حضور و غیاب، گزارش‌ها و پرداخت اقساط",
                [
                    // Phase 1: students/attendance/finance.read (کل آموزشگاه) حذف شد؛ داده فرزندان فقط از
                    // /api/v1/me/guardian/* و فقط برای پیوندهای GuardianStudentLink (با پرچم‌های هر پیوند).
                    // SEC-07: finance.collect (اختیارات صندوق‌دار) از ولی حذف شد؛ فقط پرداخت آنلاین.
                    AppPermissions.FinancePayOnline
                ])
        ];
    }
}
