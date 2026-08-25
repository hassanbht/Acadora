using Acadora.Modules.Academic.Domain;
using FluentValidation;

namespace Acadora.Modules.Academic.Validation;

// --- Phase 3 DTOs ---
public sealed record CreateCategoryDto(
    string Name,
    string Slug,
    string? Description,
    string? IconName,
    int DisplayOrder = 0);

public sealed record CreateCourseDto(
    string Title,
    string Code,
    Guid? CategoryId,
    string? Description,
    string? Syllabus,
    int DefaultDurationMinutes = 90,
    int DefaultSessionsCount = 12,
    bool CertificateEnabled = true);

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
    int TotalPlannedSessions = 12);

public sealed record TransitionClassStatusDto(
    ClassGroupStatus TargetStatus,
    string? Reason = null);

public sealed record AddSchedulePatternDto(
    DayOfWeek DayOfWeek,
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

// --- Phase 3 Validators ---
public sealed class CreateCategoryValidator : AbstractValidator<CreateCategoryDto>
{
    public CreateCategoryValidator()
    {
        RuleFor(x => x.Name).NotEmpty().WithMessage("نام دسته‌بندی الزامی است").MaximumLength(64);
        RuleFor(x => x.Slug).NotEmpty().WithMessage("شناسه یکتای دسته‌بندی (slug) الزامی است").MaximumLength(64);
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
