using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 6 (§50) — explicit, self-contained academic seed for tests. The demo seeder only creates the admin (SEC-01), so
/// tests must not pick "the first class / course / student" from a shared database: that made them fail on a fresh
/// fixture and pass only when an earlier test happened to create the data (execution-order dependency). Every call
/// creates new rows with unique codes and returns them explicitly.
/// </summary>
public static class TestAcademicSeed
{
    public sealed record SeededClass(Guid TenantId, Branch Branch, Course Course, CourseLevel Level, ClassGroup ClassGroup, Person Teacher);

    public static string UniqueMobile() => "0912" + Random.Shared.Next(1_000_000, 9_999_999).ToString();

    private static string Code(string prefix) => $"{prefix}-{Guid.NewGuid().ToString("N")[..6].ToUpperInvariant()}";

    /// <summary>A new branch + teacher + course + level + class group in <paramref name="tenantId"/>.</summary>
    public static async Task<SeededClass> NewClassAsync(AppDbContext db, Guid tenantId)
    {
        var branch = Branch.Create(tenantId, "شعبه آزمون " + Code("B"), Code("BR")).Value;
        var teacher = Person.Create(tenantId, "مدرس", "آزمون", PersonType.Teacher, PhoneNumber.Create(UniqueMobile()).Value).Value;
        var course = Course.Create(tenantId, "دوره آزمون " + Code("C"), Code("CRS")).Value;
        var level = CourseLevel.Create(tenantId, course.Id, "سطح آزمون", Code("LVL"), 1, 10, Money.FromTomans(1_000_000)).Value;
        var classGroup = ClassGroup.Create(tenantId, branch.Id, level.Id, teacher.Id, "کلاس آزمون", Code("CLS"), 1, 10, DateTime.UtcNow.AddDays(5)).Value;
        db.Branches.Add(branch);
        db.Persons.Add(teacher);
        db.Courses.Add(course);
        db.CourseLevels.Add(level);
        db.ClassGroups.Add(classGroup);
        await db.SaveChangesAsync();
        return new SeededClass(tenantId, branch, course, level, classGroup, teacher);
    }

    /// <summary>A new student (person + student profile) in the tenant.</summary>
    public static async Task<Person> NewStudentAsync(AppDbContext db, Guid tenantId, string firstName = "هنرجو", string lastName = "آزمون")
    {
        var student = Person.Create(tenantId, firstName, lastName, PersonType.Student, PhoneNumber.Create(UniqueMobile()).Value).Value;
        db.Persons.Add(student);
        db.StudentProfiles.Add(StudentProfile.Create(tenantId, student.Id, StudentStatus.Active).Value);
        await db.SaveChangesAsync();
        return student;
    }

    /// <summary>A new student with a confirmed enrollment in <paramref name="classGroup"/>.</summary>
    public static async Task<Person> NewEnrolledStudentAsync(AppDbContext db, ClassGroup classGroup, string firstName = "هنرجو", string lastName = "آزمون")
    {
        var student = await NewStudentAsync(db, classGroup.TenantId, firstName, lastName);
        var enrollment = Enrollment.Create(classGroup.TenantId, student.Id, classGroup.Id, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
        enrollment.Confirm();
        db.Enrollments.Add(enrollment);
        await db.SaveChangesAsync();
        return student;
    }
}
