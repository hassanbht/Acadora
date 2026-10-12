using System.Security.Claims;
using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using FluentValidation;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

/// <summary>Editable identity/contact fields of a <c>person</c> row. Type, tenant and ids are never editable.</summary>
public sealed record UpdatePersonDto(
    string FirstName,
    string LastName,
    string? Mobile,
    string? NationalCode,
    DateTime? BirthDateUtc,
    string? Email,
    string? Address,
    string? EmergencyContact);

public sealed class UpdatePersonDtoValidator : AbstractValidator<UpdatePersonDto>
{
    public UpdatePersonDtoValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().WithMessage("نام الزامی است").MaximumLength(100);
        RuleFor(x => x.LastName).NotEmpty().WithMessage("نام خانوادگی الزامی است").MaximumLength(100);
        RuleFor(x => x.Mobile!)
            .Must(m => PhoneNumber.Create(m).IsSuccess).WithMessage("شماره همراه معتبر نیست")
            .When(x => !string.IsNullOrWhiteSpace(x.Mobile));
        RuleFor(x => x.NationalCode!)
            .Must(IranIdentityValidators.IsValidNationalCode).WithMessage("کد ملی معتبر نیست")
            .When(x => !string.IsNullOrWhiteSpace(x.NationalCode));
        RuleFor(x => x.Email!).EmailAddress().WithMessage("ایمیل معتبر نیست").MaximumLength(200)
            .When(x => !string.IsNullOrWhiteSpace(x.Email));
        RuleFor(x => x.Address).MaximumLength(500);
        RuleFor(x => x.EmergencyContact).MaximumLength(300);
    }
}

/// <summary>
/// Person directory — staff view/edit of the <c>person</c> table (students, guardians, teachers, staff) and the
/// "registered people" list (students with a registration or an enrollment). Authorization has two layers:
/// <list type="bullet">
/// <item><b>Capability per person type</b> — read: students.read / guardians.read / teachers.read / staff.manage;
/// write: students.update / guardians.manage / teachers.manage / staff.manage.</item>
/// <item><b>Data scope</b> — academy-wide sees the tenant; branch staff see in-scope students, guardians linked to
/// them and teachers of their branches' classes (staff persons are academy-wide only). Teachers/families get 403.
/// Out-of-scope ids are 404 (existence not revealed).</item>
/// </list>
/// Writes go through <see cref="Person.Update"/>; the audit interceptor records old/new values (rule 4/9: nothing is
/// logged by this endpoint itself).
/// </summary>
public static class PersonDirectoryEndpoints
{
    private const int PageSizeMax = 100;

    public static void MapPersonDirectoryEndpoints(this WebApplication app)
    {
        var group = app.MapGroup("/api/v1/persons").WithTags("Person Directory").RequireAuthorization();

        group.MapGet("/", async (IAccessScope scope, ClaimsPrincipal user, AppDbContext db,
            string? type, string? q, bool? registeredOnly, int? page, int? pageSize) =>
        {
            var readable = ReadableTypes(user);
            var visible = VisiblePersons(db, scope);
            if (visible == null || readable.Count == 0) return Forbidden();

            if (!string.IsNullOrWhiteSpace(type))
            {
                if (!Enum.TryParse<PersonType>(type, true, out var t) || !Enum.IsDefined(t))
                    return Results.BadRequest(new { error = "person.invalid_type", message = "نوع شخص نامعتبر است" });
                if (!readable.Contains(t)) return Forbidden();
                readable = [t];
            }

            var readableList = readable.ToList();
            var query = visible.Where(p => readableList.Contains(p.Type));

            if (registeredOnly == true)
            {
                // "Registered" = a registration the caller may see, or a live enrollment (legacy/direct enrollments).
                var registered = RegistrationWorkflow.Scoped(db, scope).Select(r => r.StudentPersonId);
                var enrolled = db.Enrollments.Where(e => e.DeletedAtUtc == null).Select(e => e.StudentPersonId);
                query = query.Where(p => p.Type == PersonType.Student && (registered.Contains(p.Id) || enrolled.Contains(p.Id)));
            }

            var term = PersianTextNormalizer.Normalize(q ?? string.Empty).Trim();
            if (term.Length > 0)
            {
                var digits = PersianTextNormalizer.ToEnglishDigits(term);
                var phone = PhoneNumber.Create(digits);
                var numberTerm = digits.ToUpperInvariant();
                var byNumber = db.StudentProfiles.Where(sp => sp.StudentNumber != null && sp.StudentNumber.Contains(numberTerm)).Select(sp => sp.PersonId);

                var termLower = term.ToLower();
                if (phone.IsSuccess)
                {
                    var mobile = phone.Value;
                    query = query.Where(p => p.MobilePhone == mobile
                        || p.FirstName.ToLower().Contains(termLower)
                        || p.LastName.ToLower().Contains(termLower)
                        || (p.FirstName + " " + p.LastName).ToLower().Contains(termLower)
                        || (p.NationalCode != null && p.NationalCode.Contains(digits))
                        || byNumber.Contains(p.Id));
                }
                else
                {
                    query = query.Where(p => p.FirstName.ToLower().Contains(termLower)
                        || p.LastName.ToLower().Contains(termLower)
                        || (p.FirstName + " " + p.LastName).ToLower().Contains(termLower)
                        || (p.NationalCode != null && p.NationalCode.Contains(digits))
                        || byNumber.Contains(p.Id));
                }
            }

            var size = Math.Clamp(pageSize ?? 30, 1, PageSizeMax);
            var pageNo = Math.Max(1, page ?? 1);
            var total = await query.CountAsync();
            var rows = await query.OrderBy(p => p.LastName).ThenBy(p => p.FirstName).ThenBy(p => p.Id)
                .Skip((pageNo - 1) * size).Take(size)
                .Select(p => new { p.Id, p.Type, p.FirstName, p.LastName, p.NationalCode, p.MobilePhone, p.CreatedAtUtc })
                .ToListAsync();

            var ids = rows.Select(r => r.Id).ToList();
            var numbers = await db.StudentProfiles.AsNoTracking().Where(sp => ids.Contains(sp.PersonId))
                .Select(sp => new { sp.PersonId, sp.StudentNumber }).ToListAsync();
            var regStats = await RegistrationWorkflow.Scoped(db, scope).Where(r => ids.Contains(r.StudentPersonId))
                .GroupBy(r => r.StudentPersonId)
                .Select(g => new { PersonId = g.Key, Count = g.Count(), Last = g.Max(r => r.CreatedAtUtc) })
                .ToListAsync();

            return Results.Ok(new
            {
                items = rows.Select(p =>
                {
                    var stat = regStats.FirstOrDefault(s => s.PersonId == p.Id);
                    return new
                    {
                        id = p.Id,
                        type = p.Type.ToString(),
                        firstName = p.FirstName,
                        lastName = p.LastName,
                        fullName = $"{p.FirstName} {p.LastName}".Trim(),
                        // Data minimization: the list shows only the last 4 digits; the full code is in the detail (edit form).
                        nationalCodeLast4 = p.NationalCode is { Length: >= 4 } nc ? nc[^4..] : null,
                        mobile = p.MobilePhone?.Value,
                        studentNumber = numbers.FirstOrDefault(n => n.PersonId == p.Id)?.StudentNumber,
                        registrationCount = stat?.Count ?? 0,
                        lastRegisteredAtUtc = stat?.Last,
                        createdAtUtc = p.CreatedAtUtc
                    };
                }),
                page = pageNo,
                pageSize = size,
                total
            });
        }).DeclaresDataScope("PersonDirectoryEndpoints.VisiblePersons");

        group.MapGet("/{id:guid}", async (Guid id, IAccessScope scope, ClaimsPrincipal user, AppDbContext db) =>
        {
            var person = await FindAsync(db, scope, user, id, write: false);
            if (person.Result != null) return person.Result;
            return Results.Ok(await DetailAsync(db, scope, user, person.Person!));
        }).DeclaresDataScope("PersonDirectoryEndpoints.VisiblePersons");

        group.MapPut("/{id:guid}", async (Guid id, UpdatePersonDto dto, IValidator<UpdatePersonDto> validator,
            IAccessScope scope, ClaimsPrincipal user, AppDbContext db, IClock clock) =>
        {
            var found = await FindAsync(db, scope, user, id, write: true);
            if (found.Result != null) return found.Result;
            var person = found.Person!;

            var validation = await validator.ValidateAsync(dto);
            if (!validation.IsValid)
                return Results.BadRequest(new { error = "person.validation", message = validation.Errors[0].ErrorMessage, errors = validation.ToDictionary() });
            if (dto.BirthDateUtc is { } birth && birth > clock.UtcNow)
                return Results.BadRequest(new { error = "person.birth_date_in_future", message = "تاریخ تولد نمی‌تواند در آینده باشد" });

            var nationalCode = string.IsNullOrWhiteSpace(dto.NationalCode) ? null : PersianTextNormalizer.ToEnglishDigits(dto.NationalCode.Trim());
            if (nationalCode != null && await db.Persons.AnyAsync(p => p.Id != person.Id && p.Type == person.Type
                    && p.DeletedAtUtc == null && p.NationalCode == nationalCode))
                return Results.Conflict(new { error = "person.duplicate_national_code", message = "این کد ملی برای شخص دیگری از همین نوع ثبت شده است" });

            PhoneNumber? mobile = null;
            if (!string.IsNullOrWhiteSpace(dto.Mobile)) mobile = PhoneNumber.Create(dto.Mobile).Value;

            var update = person.Update(
                PersianTextNormalizer.Normalize(dto.FirstName),
                PersianTextNormalizer.Normalize(dto.LastName),
                mobile,
                nationalCode,
                dto.BirthDateUtc is { } b ? DateTime.SpecifyKind(b, DateTimeKind.Utc) : null,
                dto.Email,
                dto.Address,
                dto.EmergencyContact,
                person.PhotoUrl,
                clock.UtcNow);
            if (update.IsFailure)
                return Results.BadRequest(new { error = update.Error!.Code, message = update.Error.Message });

            await db.SaveChangesAsync();
            return Results.Ok(await DetailAsync(db, scope, user, person));
        }).DeclaresDataScope("PersonDirectoryEndpoints.VisiblePersons");
    }

    /// <summary>Person types the caller may read (capability layer).</summary>
    internal static HashSet<PersonType> ReadableTypes(ClaimsPrincipal user)
    {
        var set = new HashSet<PersonType>();
        if (Has(user, AppPermissions.StudentsRead)) set.Add(PersonType.Student);
        if (Has(user, AppPermissions.GuardiansRead) || Has(user, AppPermissions.GuardiansManage)) set.Add(PersonType.Guardian);
        if (Has(user, AppPermissions.TeachersRead) || Has(user, AppPermissions.TeachersManage)) set.Add(PersonType.Teacher);
        if (Has(user, AppPermissions.StaffManage)) set.Add(PersonType.Staff);
        return set;
    }

    internal static bool CanUpdate(ClaimsPrincipal user, PersonType type) => type switch
    {
        PersonType.Student => Has(user, AppPermissions.StudentsUpdate),
        PersonType.Guardian => Has(user, AppPermissions.GuardiansManage),
        PersonType.Teacher => Has(user, AppPermissions.TeachersManage),
        PersonType.Staff => Has(user, AppPermissions.StaffManage),
        _ => false
    };

    /// <summary>Data-scope layer. <c>null</c> = the caller has no staff data scope (403).</summary>
    internal static IQueryable<Person>? VisiblePersons(AppDbContext db, IAccessScope scope)
    {
        var persons = db.Persons.AsNoTracking().Where(p => p.DeletedAtUtc == null);
        if (scope.IsAcademyWide) return persons;
        if (!scope.IsBranchScoped) return null;

        var students = scope.StudentIds(db)!;
        var guardians = db.GuardianStudentLinks.Where(l => l.DeletedAtUtc == null && students.Contains(l.StudentPersonId)).Select(l => l.GuardianPersonId);
        var branchIds = scope.BranchIds.ToList();
        var teachers = db.ClassGroups.Where(c => branchIds.Contains(c.BranchId)).Select(c => c.TeacherPersonId);
        return persons.Where(p =>
            (p.Type == PersonType.Student && students.Contains(p.Id)) ||
            (p.Type == PersonType.Guardian && guardians.Contains(p.Id)) ||
            (p.Type == PersonType.Teacher && teachers.Contains(p.Id)));
    }

    private static async Task<(Person? Person, IResult? Result)> FindAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, Guid id, bool write)
    {
        var readable = ReadableTypes(user);
        if (readable.Count == 0) return (null, Forbidden());

        // Tracked load by id
        var person = await db.Persons.FirstOrDefaultAsync(p => p.Id == id && p.DeletedAtUtc == null);
        if (person == null) return (null, NotFound());
        if (!readable.Contains(person.Type)) return (null, Forbidden());

        if (!scope.IsAcademyWide)
        {
            var visible = VisiblePersons(db, scope);
            if (visible == null || !await visible.AnyAsync(p => p.Id == id))
                return (null, NotFound());
        }

        if (write && !CanUpdate(user, person.Type))
            return (null, Results.Json(new { error = "person.forbidden", message = "مجوز ویرایش این نوع شخص را ندارید" }, statusCode: 403));

        return (person, null);
    }

    private static async Task<object> DetailAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, Person p)
    {
        var profile = await db.StudentProfiles.AsNoTracking().Where(sp => sp.PersonId == p.Id)
            .Select(sp => new { sp.StudentNumber, status = sp.Status.ToString() }).FirstOrDefaultAsync();
        var registrations = await RegistrationWorkflow.Scoped(db, scope).Where(r => r.StudentPersonId == p.Id)
            .OrderByDescending(r => r.CreatedAtUtc).Take(20)
            .Select(r => new
            {
                id = r.Id, registrationNumber = r.ApplicationNumber, status = r.Status.ToString(),
                courseTitle = r.CourseTitle, classTitle = r.ClassTitle, createdAtUtc = r.CreatedAtUtc
            }).ToListAsync();

        // Linked family members (names + relationship only) within the same visibility rules.
        var visible = VisiblePersons(db, scope)!;
        var links = await db.GuardianStudentLinks.AsNoTracking()
            .Where(l => l.DeletedAtUtc == null && (l.StudentPersonId == p.Id || l.GuardianPersonId == p.Id))
            .Select(l => new { l.StudentPersonId, l.GuardianPersonId, l.Relationship }).ToListAsync();
        var otherIds = links.Select(l => l.StudentPersonId == p.Id ? l.GuardianPersonId : l.StudentPersonId).Distinct().ToList();
        var others = await visible.Where(o => otherIds.Contains(o.Id))
            .Select(o => new { o.Id, o.FirstName, o.LastName, o.Type }).ToListAsync();
        var username = await db.Users.AsNoTracking().Where(u => u.PersonId == p.Id && u.DeletedAtUtc == null)
            .Select(u => u.Username).FirstOrDefaultAsync();

        return new
        {
            id = p.Id,
            type = p.Type.ToString(),
            firstName = p.FirstName,
            lastName = p.LastName,
            fullName = p.FullName,
            nationalCode = p.NationalCode,
            mobile = p.MobilePhone?.Value,
            email = p.Email,
            birthDateUtc = p.BirthDateUtc,
            address = p.Address,
            emergencyContact = p.EmergencyContact,
            photoUrl = p.PhotoUrl,
            studentNumber = profile?.StudentNumber,
            studentStatus = profile?.status,
            loginUsername = username,
            createdAtUtc = p.CreatedAtUtc,
            updatedAtUtc = p.UpdatedAtUtc,
            canEdit = CanUpdate(user, p.Type),
            registrations,
            relatives = others.Select(o => new
            {
                id = o.Id,
                fullName = $"{o.FirstName} {o.LastName}".Trim(),
                type = o.Type.ToString(),
                relationship = links.First(l => l.StudentPersonId == o.Id || l.GuardianPersonId == o.Id).Relationship
            })
        };
    }

    private static bool Has(ClaimsPrincipal user, string permission) => RegistrationWorkflow.HasPermission(user, permission);

    private static IResult Forbidden() =>
        Results.Json(new { error = "person.forbidden", message = "دسترسی مجاز نیست" }, statusCode: 403);

    private static IResult NotFound() =>
        Results.NotFound(new { error = "person.not_found", message = "شخص یافت نشد" });
}
