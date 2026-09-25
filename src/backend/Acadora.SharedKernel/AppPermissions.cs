namespace Acadora.SharedKernel;

public static class AppPermissions
{
    // Academy & Settings
    public const string AcademyManage = "academy.manage";
    public const string AcademySettings = "academy.settings";

    // Branches & Rooms
    public const string BranchesRead = "branches.read";
    public const string BranchesManage = "branches.manage";
    public const string RoomsRead = "rooms.read";
    public const string RoomsManage = "rooms.manage";

    // Identity & Access
    public const string UsersRead = "users.read";
    public const string UsersManage = "users.manage";
    public const string RolesRead = "roles.read";
    public const string RolesManage = "roles.manage";

    // People
    public const string StudentsRead = "students.read";
    public const string StudentsCreate = "students.create";
    public const string StudentsUpdate = "students.update";
    public const string StudentsDelete = "students.delete";
    public const string GuardiansRead = "guardians.read";
    public const string GuardiansManage = "guardians.manage";
    public const string TeachersRead = "teachers.read";
    public const string TeachersManage = "teachers.manage";
    public const string StaffManage = "staff.manage";

    // Academic
    public const string CoursesRead = "courses.read";
    public const string CoursesManage = "courses.manage";
    public const string ClassesRead = "classes.read";
    public const string ClassesManage = "classes.manage";
    public const string ClassesSchedule = "classes.schedule";
    public const string SessionsRead = "sessions.read";
    public const string SessionsManage = "sessions.manage";

    // Attendance
    public const string AttendanceRead = "attendance.read";
    public const string AttendanceMark = "attendance.mark";
    public const string AttendanceFinalize = "attendance.finalize";
    public const string AttendanceCorrect = "attendance.correct";

    // Finance
    public const string FinanceRead = "finance.read";
    public const string FinanceInvoicesManage = "finance.invoices.manage";
    public const string FinanceCollect = "finance.collect";
    // Phase 0 (SEC-07): پرداخت آنلاین از درگاه (و ارسال رسید برای بررسی) — مخصوص ولی/هنرجو.
    // برخلاف finance.collect هیچ ثبت پرداخت دستی، ابطال، تأیید رسید، کوپن، چک یا کیف پول را باز نمی‌کند.
    public const string FinancePayOnline = "finance.pay_online";
    public const string FinanceRefund = "finance.refund";
    public const string FinancePayrollManage = "finance.payroll.manage";
    public const string FinancePayrollViewOwn = "finance.payroll.view_own";

    // Communications & Files (Phase 0): ارسال پیام/اعلان گروهی و حذف فایل فقط برای کارمندان.
    public const string CommsSend = "comms.send";
    public const string FilesManage = "files.manage";

    // CRM & Leads
    public const string CrmLeadsRead = "crm.leads.read";
    public const string CrmLeadsManage = "crm.leads.manage";

    // Data scope (Phase 1): دسترسی داده در سطح کل آموزشگاه (همه شعبه‌ها). بدون آن، کارمند فقط داده
    // شعبه‌های تخصیص‌یافته (AppUser.AssignedBranchIds / StaffProfile.AssignedBranchIds) را می‌بیند.
    // این مجوز «چه کاری» را باز نمی‌کند؛ فقط «روی کدام داده» را گسترش می‌دهد.
    public const string ScopeAllBranches = "scope.all_branches";

    // Reports & Audit
    public const string ReportsView = "reports.view";
    public const string ReportsFinance = "reports.finance";
    public const string AuditView = "audit.view";

    public static readonly IReadOnlyList<string> All =
    [
        AcademyManage, AcademySettings,
        BranchesRead, BranchesManage, RoomsRead, RoomsManage,
        UsersRead, UsersManage, RolesRead, RolesManage,
        StudentsRead, StudentsCreate, StudentsUpdate, StudentsDelete,
        GuardiansRead, GuardiansManage,
        TeachersRead, TeachersManage, StaffManage,
        CoursesRead, CoursesManage,
        ClassesRead, ClassesManage, ClassesSchedule,
        SessionsRead, SessionsManage,
        AttendanceRead, AttendanceMark, AttendanceFinalize, AttendanceCorrect,
        FinanceRead, FinanceInvoicesManage, FinanceCollect, FinancePayOnline, FinanceRefund, FinancePayrollManage, FinancePayrollViewOwn,
        CommsSend, FilesManage,
        ScopeAllBranches,
        CrmLeadsRead, CrmLeadsManage,
        ReportsView, ReportsFinance, AuditView
    ];
}
