using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

// --- Phase 3 DTOs ---
public sealed record CreateDepartmentDto(
    string Name,
    string? Code = null,
    string? Description = null,
    Guid? ManagerPersonId = null,
    bool IsActive = true);

public sealed record UpdateDepartmentDto(
    string Name,
    string? Code = null,
    string? Description = null,
    Guid? ManagerPersonId = null,
    bool? IsActive = null);

public sealed record CreateCategoryDto(
    string Name,
    string Slug,
    string? Description = null,
    string? IconName = null,
    int DisplayOrder = 0,
    Guid? DepartmentId = null,
    Guid? ParentCategoryId = null);

public sealed record CreateTermDto(
    string Name,
    DateOnly StartsOn,
    DateOnly EndsOn,
    string? Code = null,
    DateOnly? RegistrationStartsOn = null,
    DateOnly? RegistrationEndsOn = null,
    TermStatus Status = TermStatus.Upcoming);

public sealed record UpdateTermDto(
    string Name,
    DateOnly StartsOn,
    DateOnly EndsOn,
    string? Code = null,
    DateOnly? RegistrationStartsOn = null,
    DateOnly? RegistrationEndsOn = null,
    TermStatus? Status = null,
    bool? IsActive = null);

public sealed record CreateHolidayDto(
    DateOnly Date,
    string Title,
    bool IsOfficial = true,
    Guid? BranchId = null);

public sealed record CreateCourseDto(
    string Title,
    string Code,
    Guid? CategoryId = null,
    string? Description = null,
    string? Syllabus = null,
    int DefaultDurationMinutes = 90,
    int DefaultSessionsCount = 12,
    bool CertificateEnabled = true,
    Guid? DepartmentId = null,
    DifficultyLevel DifficultyLevel = DifficultyLevel.Beginner,
    int? MinAge = null,
    int? MaxAge = null,
    bool AllowOnlineRegistration = true,
    bool AllowInstallment = true,
    bool AllowDiscount = true,
    bool RequirePlacement = false,
    bool RequireApproval = false,
    int? Capacity = null,
    long? TuitionFeeTomans = null);

public sealed record UpdateCourseDto(
    string Title,
    string Code,
    Guid? CategoryId = null,
    string? Description = null,
    string? Syllabus = null,
    int? DefaultDurationMinutes = null,
    int? DefaultSessionsCount = null,
    bool CertificateEnabled = true,
    Guid? DepartmentId = null,
    DifficultyLevel DifficultyLevel = DifficultyLevel.Beginner,
    int? MinAge = null,
    int? MaxAge = null,
    bool AllowOnlineRegistration = true,
    bool AllowInstallment = true,
    bool AllowDiscount = true,
    bool RequirePlacement = false,
    bool RequireApproval = false,
    int? Capacity = null,
    long? TuitionFeeTomans = null);

public sealed record CreateCourseOfferingDto(
    Guid CourseId,
    Guid BranchId,
    Guid? AcademicTermId = null,
    DateTime? StartDateUtc = null,
    DateTime? EndDateUtc = null,
    int SessionCount = 12,
    int SessionDurationMinutes = 90,
    int Capacity = 15,
    long BasePriceRials = 0,
    long RegistrationFeeRials = 0,
    long MaterialFeeRials = 0,
    string? Notes = null,
    bool IsActive = true);

public sealed record UpdateCourseOfferingDto(
    Guid? AcademicTermId = null,
    DateTime? StartDateUtc = null,
    DateTime? EndDateUtc = null,
    int SessionCount = 12,
    int SessionDurationMinutes = 90,
    int Capacity = 15,
    long BasePriceRials = 0,
    long RegistrationFeeRials = 0,
    long MaterialFeeRials = 0,
    string? Notes = null,
    bool? IsActive = null);

public sealed record CreateCourseLevelDto(
    string Title,
    string Code,
    int LevelOrder,
    int SessionsCount,
    long TuitionRials,
    int MinAge = 0,
    int MaxAge = 99,
    int DurationMinutes = 90);

public sealed record AddPrerequisiteDto(
    Guid PrerequisiteCourseId,
    Guid? PrerequisiteLevelId,
    bool IsMandatory = true);

public sealed record CreateCoursePackageDto(
    Guid CourseLevelId,
    string Title,
    int SessionCount,
    int ValidityDays,
    long PriceRials,
    long DiscountAmountRials = 0);

public sealed record AddPackageAddonDto(
    string Title,
    long PriceRials,
    bool IsMandatory = false,
    string? Description = null);

public sealed record AssignTeacherQualificationDto(
    Guid TeacherPersonId,
    Guid CourseId,
    Guid? CourseLevelId,
    bool IsLeadTeacher = false,
    string? Notes = null);

// --- Phase 4: Class & Schedule DTOs ---
public sealed record CreateClassGroupDto(
    Guid BranchId,
    Guid CourseLevelId,
    Guid TeacherPersonId,
    string Title,
    string Code,
    int MinCapacity,
    int MaxCapacity,
    DateTime StartDateUtc,
    Guid? RoomId = null,
    ClassType ClassType = ClassType.Group,
    GenderPolicy GenderPolicy = GenderPolicy.CoEd,
    DeliveryMode DeliveryMode = DeliveryMode.InPerson,
    int TotalPlannedSessions = 12,
    int DurationHours = 36,
    string? Syllabus = null,
    Guid? CourseOfferingId = null);

public sealed record UpdateClassGroupDto(
    Guid TeacherPersonId,
    string Title,
    string Code,
    int MaxCapacity,
    DateTime StartDateUtc,
    int DurationHours = 36,
    string? Syllabus = null);

public sealed record TransitionClassStatusDto(
    ClassGroupStatus TargetStatus,
    string? Reason = null);

public sealed record AddSchedulePatternDto(
    int DayOfWeek, // الفهرس روز هفته ایرانی: 0=شنبه، 1=یکشنبه، ...، 6=جمعه
    TimeSpan StartTime,
    TimeSpan EndTime,
    Guid? RoomId = null);

public sealed record GenerateSessionsDto(
    DateTime StartDateUtc,
    int TotalSessions,
    List<DateTime>? HolidaysUtc = null);

public sealed record RescheduleSessionDto(
    DateTime NewStartUtc,
    DateTime NewEndUtc,
    string Reason);

public sealed record CancelSessionDto(
    string Reason);

public sealed record AssignSubstituteTeacherDto(
    Guid SubstituteTeacherPersonId,
    string? Notes = null);

public sealed record CheckConflictRequestDto(
    Guid? TeacherPersonId,
    Guid? RoomId,
    DateTime StartUtc,
    DateTime EndUtc,
    Guid? ExcludeSessionId = null);

public sealed record TeacherConfirmSessionDto(
    Guid TeacherPersonId,
    string? TopicsCovered = null,
    string? Notes = null);

public sealed class TeacherConfirmSessionDtoValidator : AbstractValidator<TeacherConfirmSessionDto>
{
    public TeacherConfirmSessionDtoValidator()
    {
        RuleFor(x => x.TeacherPersonId).NotEmpty().WithMessage("شناسه مربی الزامی است");
    }
}

// --- Phase 5: Enrollment & Placement DTOs ---
public sealed record CreatePlacementTestDto(
    Guid StudentPersonId,
    Guid CourseId,
    Guid AssessorTeacherPersonId,
    DateTime TestDateUtc,
    long FeeRials = 0);

public sealed record CompletePlacementTestDto(
    Guid RecommendedCourseLevelId,
    decimal Score,
    string? Notes = null);

public sealed record CreateEnrollmentDto(
    Guid StudentPersonId,
    Guid ClassGroupId,
    int StudentAgeYears,
    EnrollmentType EnrollmentType = EnrollmentType.FullCourse,
    Guid? PackageId = null,
    long DiscountAmountRials = 0);

public sealed record TransferClassDto(
    Guid ToClassGroupId,
    int SessionsAttendedCount,
    long TuitionDifferenceRials,
    string? Reason = null);

public sealed record DropEnrollmentDto(
    string Reason,
    int TotalSessions,
    int SessionsAttended,
    bool IsClassStarted);

// --- Phase 6: Attendance & Makeup DTOs ---
public sealed record MarkAttendanceDto(
    Guid StudentPersonId,
    AttendanceStatus Status,
    AttendanceChannelType Channel = AttendanceChannelType.TeacherApp,
    DateTime? CheckInAtUtc = null,
    int LateMinutes = 0,
    string? ExcusedReason = null,
    string? Notes = null);

public sealed record BatchAttendanceItemDto(
    Guid StudentPersonId,
    AttendanceStatus Status,
    string? Notes = null);

public sealed record BatchAttendanceDto(
    AttendanceChannelType Channel,
    List<BatchAttendanceItemDto> Items);

public sealed record CorrectAttendanceDto(
    AttendanceStatus NewStatus,
    string Reason,
    int LateMinutes = 0);

public sealed record RequestMakeupDto(
    Guid StudentPersonId,
    Guid OriginalClassSessionId,
    string? Notes = null);

public sealed record ApproveMakeupDto(
    Guid TargetClassSessionId);

// --- Phase 3 Validators ---
public sealed class CreateDepartmentValidator : AbstractValidator<CreateDepartmentDto>
{
    public CreateDepartmentValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام دپارتمان الزامی است").Length(2, 150).WithMessage("نام دپارتمان باید بین ۲ تا ۱۵۰ کاراکتر باشد");
    }
}

public sealed class UpdateDepartmentValidator : AbstractValidator<UpdateDepartmentDto>
{
    public UpdateDepartmentValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام دپارتمان الزامی است").Length(2, 150).WithMessage("نام دپارتمان باید بین ۲ تا ۱۵۰ کاراکتر باشد");
    }
}

public sealed class CreateCourseOfferingValidator : AbstractValidator<CreateCourseOfferingDto>
{
    public CreateCourseOfferingValidator()
    {
        RuleFor(x => x.CourseId).NotEmpty().WithMessage("شناسه دوره الزامی است");
        RuleFor(x => x.BranchId).NotEmpty().WithMessage("شناسه شعبه الزامی است");
        RuleFor(x => x.SessionCount).GreaterThan(0).WithMessage("تعداد جلسات ارائه باید بیشتر از صفر باشد");
        RuleFor(x => x.SessionDurationMinutes).GreaterThan(0).WithMessage("مدت هر جلسه باید بیشتر از صفر دقیقه باشد");
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت ارائه باید بیشتر از صفر باشد");
        RuleFor(x => x.BasePriceRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ پایه دوره نمی‌تواند منفی باشد");
    }
}

public sealed class UpdateCourseOfferingValidator : AbstractValidator<UpdateCourseOfferingDto>
{
    public UpdateCourseOfferingValidator()
    {
        RuleFor(x => x.SessionCount).GreaterThan(0).WithMessage("تعداد جلسات ارائه باید بیشتر از صفر باشد");
        RuleFor(x => x.SessionDurationMinutes).GreaterThan(0).WithMessage("مدت هر جلسه باید بیشتر از صفر دقیقه باشد");
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت ارائه باید بیشتر از صفر باشد");
        RuleFor(x => x.BasePriceRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ پایه دوره نمی‌تواند منفی باشد");
    }
}

public sealed class CreateCategoryValidator : AbstractValidator<CreateCategoryDto>
{
    public CreateCategoryValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام دسته‌بندی الزامی است").MaximumLength(64);
        RuleFor(x => x.Slug).NotEmpty().WithMessage("شناسه یکتای دسته‌بندی (slug) الزامی است").MaximumLength(64);
    }
}

public sealed class CreateTermValidator : AbstractValidator<CreateTermDto>
{
    public CreateTermValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام ترم الزامی است").MaximumLength(128);
        RuleFor(x => x.EndsOn).GreaterThan(x => x.StartsOn).WithMessage("تاریخ پایان ترم باید بعد از تاریخ شروع باشد");
    }
}

public sealed class CreateHolidayValidator : AbstractValidator<CreateHolidayDto>
{
    public CreateHolidayValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان تعطیلی الزامی است").MaximumLength(128);
    }
}

public sealed class CreateCourseValidator : AbstractValidator<CreateCourseDto>
{
    public CreateCourseValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان دوره الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد دوره الزامی است").MaximumLength(32);
        RuleFor(x => x.DefaultDurationMinutes).GreaterThan(0).WithMessage("مدت زمان جلسه باید بیشتر از صفر باشد");
        RuleFor(x => x.DefaultSessionsCount).GreaterThan(0).WithMessage("تعداد جلسات باید بیشتر از صفر باشد");
        RuleFor(x => x.Capacity).GreaterThan(0).WithMessage("ظرفیت استاندارد باید بیشتر از صفر باشد")
            .When(x => x.Capacity.HasValue);
    }
}

public sealed class CreateCourseLevelValidator : AbstractValidator<CreateCourseLevelDto>
{
    public CreateCourseLevelValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان سطح دوره الزامی است").MaximumLength(64);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد سطح دوره الزامی است").MaximumLength(32);
        RuleFor(x => x.SessionsCount).GreaterThan(0).WithMessage("تعداد جلسات سطح باید بیشتر از صفر باشد");
        RuleFor(x => x.TuitionRials).GreaterThanOrEqualTo(0).WithMessage("شهریه دوره نمی‌تواند منفی باشد");
        RuleFor(x => x.MinAge).GreaterThanOrEqualTo(0).WithMessage("حداقل سن نمی‌تواند منفی باشد");
        RuleFor(x => x.MaxAge).GreaterThanOrEqualTo(x => x.MinAge).WithMessage("حداکثر سن نمی‌تواند از حداقل سن کمتر باشد");
    }
}

public sealed class CreateCoursePackageValidator : AbstractValidator<CreateCoursePackageDto>
{
    public CreateCoursePackageValidator()
    {
        RuleFor(x => x.CourseLevelId).NotEmpty().WithMessage("شناسه سطح دوره الزامی است");
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان پکیج الزامی است").MaximumLength(128);
        RuleFor(x => x.SessionCount).GreaterThan(0).WithMessage("تعداد جلسات پکیج باید بیشتر از صفر باشد");
        RuleFor(x => x.ValidityDays).GreaterThan(0).WithMessage("مدت اعتبار پکیج باید بیشتر از صفر باشد");
        RuleFor(x => x.PriceRials).GreaterThanOrEqualTo(0).WithMessage("قیمت پکیج نمی‌تواند منفی باشد");
    }
}

public sealed class AddPackageAddonValidator : AbstractValidator<AddPackageAddonDto>
{
    public AddPackageAddonValidator()
    {
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان افزونه الزامی است").MaximumLength(128);
        RuleFor(x => x.PriceRials).GreaterThanOrEqualTo(0).WithMessage("قیمت افزونه نمی‌تواند منفی باشد");
    }
}

// --- Phase 4 Validators ---
public sealed class CreateClassGroupValidator : AbstractValidator<CreateClassGroupDto>
{
    public CreateClassGroupValidator()
    {
        RuleFor(x => x.BranchId).NotEmpty().WithMessage("شناسه شعبه الزامی است");
        RuleFor(x => x.CourseLevelId).NotEmpty().WithMessage("شناسه سطح دوره الزامی است");
        RuleFor(x => x.TeacherPersonId).NotEmpty().WithMessage("شناسه استاد الزامی است");
        RuleFor(x => x.Title).NotEmpty().WithMessage("عنوان کلاس الزامی است").MaximumLength(128);
        RuleFor(x => x.Code).NotEmpty().WithMessage("کد کلاس الزامی است").MaximumLength(32);
        RuleFor(x => x.MinCapacity).GreaterThan(0).WithMessage("حداقل ظرفیت باید بیشتر از صفر باشد");
        RuleFor(x => x.MaxCapacity).GreaterThanOrEqualTo(x => x.MinCapacity).WithMessage("حداکثر ظرفیت نمی‌تواند کمتر از حداقل ظرفیت باشد");
        RuleFor(x => x.TotalPlannedSessions).GreaterThan(0).WithMessage("تعداد جلسات برنامه‌ریزی‌شده باید بیشتر از صفر باشد");
    }
}

public sealed class AddSchedulePatternValidator : AbstractValidator<AddSchedulePatternDto>
{
    public AddSchedulePatternValidator()
    {
        RuleFor(x => x.EndTime).GreaterThan(x => x.StartTime).WithMessage("زمان پایان باید بعد از زمان شروع باشد");
    }
}

public sealed class RescheduleSessionValidator : AbstractValidator<RescheduleSessionDto>
{
    public RescheduleSessionValidator()
    {
        RuleFor(x => x.NewEndUtc).GreaterThan(x => x.NewStartUtc).WithMessage("زمان پایان جلسه جدید باید بعد از زمان شروع باشد");
        RuleFor(x => x.Reason).NotEmpty().WithMessage("ثبت دلیل تغییر زمان جلسه الزامی است");
    }
}

public sealed class CancelSessionValidator : AbstractValidator<CancelSessionDto>
{
    public CancelSessionValidator()
    {
        RuleFor(x => x.Reason).NotEmpty().WithMessage("ثبت دلیل لغو جلسه الزامی است");
    }
}

// --- Phase 5 Validators ---
public sealed class CreatePlacementTestValidator : AbstractValidator<CreatePlacementTestDto>
{
    public CreatePlacementTestValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.CourseId).NotEmpty().WithMessage("شناسه دوره الزامی است");
        RuleFor(x => x.AssessorTeacherPersonId).NotEmpty().WithMessage("شناسه استاد ارزیاب الزامی است");
        RuleFor(x => x.FeeRials).GreaterThanOrEqualTo(0).WithMessage("هزینه تعیین سطح نمی‌تواند منفی باشد");
    }
}

public sealed class CompletePlacementTestValidator : AbstractValidator<CompletePlacementTestDto>
{
    public CompletePlacementTestValidator()
    {
        RuleFor(x => x.RecommendedCourseLevelId).NotEmpty().WithMessage("سطح پیشنهادی الزامی است");
        RuleFor(x => x.Score).InclusiveBetween(0, 100).WithMessage("نمره ارزیابی باید بین ۰ تا ۱۰۰ باشد");
    }
}

public sealed class CreateEnrollmentValidator : AbstractValidator<CreateEnrollmentDto>
{
    public CreateEnrollmentValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.ClassGroupId).NotEmpty().WithMessage("شناسه کلاس الزامی است");
        RuleFor(x => x.StudentAgeYears).GreaterThan(0).WithMessage("سن هنرجو باید بزرگتر از صفر باشد");
        RuleFor(x => x.DiscountAmountRials).GreaterThanOrEqualTo(0).WithMessage("تخفیف نمی‌تواند منفی باشد");
    }
}

// --- Phase 6 Validators ---
public sealed class MarkAttendanceValidator : AbstractValidator<MarkAttendanceDto>
{
    public MarkAttendanceValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.LateMinutes).GreaterThanOrEqualTo(0).WithMessage("دقایق تأخیر نمی‌تواند منفی باشد");
    }
}

public sealed class BatchAttendanceValidator : AbstractValidator<BatchAttendanceDto>
{
    public BatchAttendanceValidator()
    {
        RuleFor(x => x.Items).NotEmpty().WithMessage("لیست آیتم‌های حضور و غیاب نمی‌تواند خالی باشد");
    }
}

public sealed class RequestMakeupValidator : AbstractValidator<RequestMakeupDto>
{
    public RequestMakeupValidator()
    {
        RuleFor(x => x.StudentPersonId).NotEmpty().WithMessage("شناسه هنرجو الزامی است");
        RuleFor(x => x.OriginalClassSessionId).NotEmpty().WithMessage("شناسه جلسه غایب الزامی است");
    }
}

public sealed class CorrectAttendanceValidator : AbstractValidator<CorrectAttendanceDto>
{
    public CorrectAttendanceValidator()
    {
        RuleFor(x => x.Reason).NotEmpty().WithMessage("دلیل اصلاح حضور و غیاب الزامی است");
        RuleFor(x => x.LateMinutes).GreaterThanOrEqualTo(0).WithMessage("دقایق تأخیر نمی‌تواند منفی باشد");
    }
}

// --- Comprehensive Registration Form 1405 DTOs ---
public sealed record ComprehensiveRegistrationRequestDto(
    string FirstName,
    string LastName,
    string FatherName,
    string NationalCode,
    string BirthDateJalali,
    string HomeAddress,
    string LandlinePhone,
    string MobilePhone,
    List<string>? ReferralSources,
    string? ReferralOtherDetails,
    string Motivation,
    string HealthAndAllergies,
    string LivingSituation,
    string? LivingSituationDetails,
    Guid? CourseId,
    Guid? ClassGroupId,
    string CourseTitle,
    string TeacherName,
    string ScheduleDays,
    string ScheduleHours,
    long TuitionFeeRials,
    long DiscountRials,
    long FinalPayableRials,
    string PaymentMethod,
    string? PaymentRefNumber,
    string ParentName,
    string ParentNationalCode,
    string? ParentSignatureBase64,
    string? StudentSignatureBase64,
    bool RulesAccepted = true,
    bool ConductAccepted = true
);

public sealed class ComprehensiveRegistrationValidator : AbstractValidator<ComprehensiveRegistrationRequestDto>
{
    public ComprehensiveRegistrationValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام هنرجو الزامی است");
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی هنرجو الزامی است");
        RuleFor(x => x.FatherName).NotEmpty().WithMessage("نام پدر / ولی الزامی است");
        RuleFor(x => x.NationalCode).NotEmpty().WithMessage("کد ملی هنرجو الزامی است")
            .Must(nc => IranIdentityValidators.IsValidNationalCode(nc)).WithMessage("کد ملی هنرجو نامعتبر است (۱۰ رقم و بر مبنای الگوریتم ثبت احوال)");
        RuleFor(x => x.MobilePhone).NotEmpty().WithMessage("شماره تلفن همراه الزامی است")
            .Must(m => PhoneNumber.Create(m).IsSuccess).WithMessage("شماره همراه هنرجو نامعتبر است");
        RuleFor(x => x.CourseTitle).NotEmpty().WithMessage("انتخاب دوره یا کلاس الزامی است");
        RuleFor(x => x.TeacherName).NotEmpty().WithMessage("انتخاب نام استاد الزامی است");
        RuleFor(x => x.FinalPayableRials).GreaterThanOrEqualTo(0).WithMessage("مبلغ نهایی قابل پرداخت نامعتبر است");
    }
}

// --- Phase 3: Registration Wizard & Enrollment Automation DTOs ---
public sealed record EnrollmentWizardStudentDto(
    Guid? ExistingStudentPersonId,
    string? FirstName,
    string? LastName,
    string? Mobile,
    string? NationalCode,
    DateTime? BirthDateUtc,
    string? SchoolName = null,
    string? GradeLevel = null,
    string? Allergies = null,
    string? SpecialNeeds = null);

public sealed record EnrollmentWizardGuardianDto(
    Guid? ExistingGuardianPersonId,
    string? FirstName,
    string? LastName,
    string? Mobile,
    string? NationalCode,
    string Relationship = "Parent",
    bool HasFinancialAccess = true,
    bool HasEducationalAccess = true,
    bool CanPickup = true,
    bool IsEmergencyContact = true,
    bool CanConsentMedia = true,
    int PriorityOrder = 1);

public sealed record EnrollmentWizardPaymentDto(
    bool IsInstallment = false,
    int InstallmentCount = 1,
    long DiscountRials = 0,
    string PaymentMethod = "pos",
    string? PaymentRefNumber = null);

public sealed record EnrollmentWizardContractDto(
    bool RulesAccepted = true,
    bool ConductAccepted = true,
    string? ParentSignatureBase64 = null,
    string? StudentSignatureBase64 = null,
    string? Notes = null);

public sealed record EnrollmentWizardDto(
    EnrollmentWizardStudentDto Student,
    EnrollmentWizardGuardianDto? Guardian,
    Guid ClassGroupId,
    EnrollmentWizardPaymentDto Payment,
    EnrollmentWizardContractDto Contract);

public sealed record SignEnrollmentContractDto(
    string ParentSignatureBase64,
    string ParentNationalCode);

public sealed class EnrollmentWizardValidator : AbstractValidator<EnrollmentWizardDto>
{
    public EnrollmentWizardValidator()
    {
        RuleFor(x => x.ClassGroupId).NotEmpty().WithMessage("انتخاب کلاس الزامی است");
        RuleFor(x => x.Contract.RulesAccepted).Equal(true).WithMessage("پذیرش قوانین و مقررات آموزشگاه الزامی است");
        RuleFor(x => x.Payment.InstallmentCount).InclusiveBetween(1, 12).WithMessage("تعداد اقساط باید بین ۱ تا ۱۲ قسط باشد");

        When(x => !x.Student.ExistingStudentPersonId.HasValue, () =>
        {
            RuleFor(x => x.Student.FirstName).NotEmpty().WithMessage("نام هنرجو الزامی است");
            RuleFor(x => x.Student.LastName).NotEmpty().WithMessage("نام خانوادگی هنرجو الزامی است");
            RuleFor(x => x.Student.NationalCode).Must(nc => IranIdentityValidators.IsValidNationalCode(nc))
                .When(x => !string.IsNullOrWhiteSpace(x.Student.NationalCode))
                .WithMessage("کد ملی هنرجو نامعتبر است");
        });

        When(x => x.Guardian != null && !x.Guardian.ExistingGuardianPersonId.HasValue && !string.IsNullOrWhiteSpace(x.Guardian.FirstName), () =>
        {
            RuleFor(x => x.Guardian!.LastName).NotEmpty().WithMessage("نام خانوادگی ولی الزامی است");
            RuleFor(x => x.Guardian!.NationalCode).Must(nc => IranIdentityValidators.IsValidNationalCode(nc))
                .When(x => !string.IsNullOrWhiteSpace(x.Guardian!.NationalCode))
                .WithMessage("کد ملی ولی نامعتبر است");
        });
    }
}

public sealed class SignEnrollmentContractValidator : AbstractValidator<SignEnrollmentContractDto>
{
    public SignEnrollmentContractValidator()
    {
        RuleFor(x => x.ParentSignatureBase64).NotEmpty().WithMessage("داده امضای دیجیتال الزامی است");
        RuleFor(x => x.ParentNationalCode).NotEmpty().WithMessage("کد ملی ولی امضاکننده الزامی است")
            .Must(nc => IranIdentityValidators.IsValidNationalCode(nc)).WithMessage("کد ملی نامعتبر است");
    }
}

// --- Phase 4: 1-Click Attendance, Safety Alerts & Holiday DTOs ---
public sealed record QuickLateStudentDto(Guid StudentPersonId, int LateMinutes);

public sealed record QuickMarkAllAttendanceDto(
    AttendanceChannelType Channel = AttendanceChannelType.TeacherApp,
    List<Guid>? AbsentStudentIds = null,
    List<QuickLateStudentDto>? LateStudents = null,
    string? TopicsCovered = null,
    string? Notes = null,
    bool ConfirmSession = true);

public sealed class QuickMarkAllAttendanceValidator : AbstractValidator<QuickMarkAllAttendanceDto>
{
    public QuickMarkAllAttendanceValidator()
    {
        RuleForEach(x => x.LateStudents).ChildRules(c =>
        {
            c.RuleFor(l => l.LateMinutes).GreaterThan(0).WithMessage("دقایق تأخیر باید بیشتر از صفر باشد");
        });
    }
}

public sealed record AcknowledgeSafetyAlertDto(string? Notes = null);

public sealed record ResolveSafetyAlertDto(string ResolutionNotes);

public sealed class ResolveSafetyAlertValidator : AbstractValidator<ResolveSafetyAlertDto>
{
    public ResolveSafetyAlertValidator()
    {
        RuleFor(x => x.ResolutionNotes).NotEmpty().WithMessage("شرح اقدامات و دلیل مختومه شدن هشدار الزامی است");
    }
}

