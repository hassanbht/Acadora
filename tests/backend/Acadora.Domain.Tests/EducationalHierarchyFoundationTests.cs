using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class EducationalHierarchyFoundationTests
{
    [Fact]
    public void Department_Create_EnforcesInvariantsAndNormalizes()
    {
        var tenantId = Guid.NewGuid();
        var managerId = Guid.NewGuid();

        // Invalid: empty name
        var invalid = Department.Create(tenantId, "   ", "ART");
        Assert.True(invalid.IsFailure);
        Assert.Equal("department.name_empty", invalid.Error.Code);

        // Valid creation
        var valid = Department.Create(tenantId, " دپارتمان هنرهای تجسمی ", " art-dep ", "شامل نقاشی و مجسمه‌سازی", managerId, true);
        Assert.True(valid.IsSuccess);
        var dept = valid.Value;

        Assert.Equal("دپارتمان هنرهای تجسمی", dept.Name);
        Assert.Equal("ART-DEP", dept.Code);
        Assert.Equal("شامل نقاشی و مجسمه‌سازی", dept.Description);
        Assert.Equal(managerId, dept.ManagerPersonId);
        Assert.True(dept.IsActive);
        Assert.Null(dept.DeletedAtUtc);

        // Update
        var updateRes = dept.Update("دپارتمان هنر و انیمیشن", "ART-ANI", "توضیحات جدید", null, false);
        Assert.True(updateRes.IsSuccess);
        Assert.Equal("دپارتمان هنر و انیمیشن", dept.Name);
        Assert.Equal("ART-ANI", dept.Code);
        Assert.Null(dept.ManagerPersonId);
        Assert.False(dept.IsActive);

        // Soft delete
        var deleteTime = DateTime.UtcNow;
        dept.SoftDelete(deleteTime);
        Assert.Equal(deleteTime, dept.DeletedAtUtc);
    }

    [Fact]
    public void CourseOffering_EnforcesFeeCalculationAndInvariants()
    {
        var tenantId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var termId = Guid.NewGuid();

        var basePrice = Money.FromTomans(2500000); // 25,000,000 Rials
        var regFee = Money.FromTomans(200000);     // 2,000,000 Rials
        var matFee = Money.FromTomans(300000);     // 3,000,000 Rials

        // Invalid: empty CourseId
        var invCourse = CourseOffering.Create(tenantId, Guid.Empty, branchId, termId, null, null, 12, 90, 15, basePrice);
        Assert.True(invCourse.IsFailure);
        Assert.Equal("offering.course_empty", invCourse.Error.Code);

        // Invalid: zero capacity
        var invCapacity = CourseOffering.Create(tenantId, courseId, branchId, termId, null, null, 12, 90, 0, basePrice);
        Assert.True(invCapacity.IsFailure);
        Assert.Equal("offering.invalid_capacity", invCapacity.Error.Code);

        // Invariant: Money value object disallows negative amounts
        Assert.Throws<ArgumentOutOfRangeException>(() => Money.FromRials(-100));

        // Valid creation
        var res = CourseOffering.Create(
            tenantId,
            courseId,
            branchId,
            termId,
            DateTime.UtcNow,
            DateTime.UtcNow.AddMonths(3),
            sessionCount: 16,
            sessionDurationMinutes: 120,
            capacity: 20,
            basePrice: basePrice,
            registrationFee: regFee,
            materialFee: matFee,
            notes: "کلاس ویژه ترم تابستان",
            isActive: true);

        Assert.True(res.IsSuccess);
        var offering = res.Value;

        Assert.Equal(courseId, offering.CourseId);
        Assert.Equal(branchId, offering.BranchId);
        Assert.Equal(termId, offering.AcademicTermId);
        Assert.Equal(16, offering.SessionCount);
        Assert.Equal(120, offering.SessionDurationMinutes);
        Assert.Equal(20, offering.Capacity);
        Assert.Equal(basePrice.Rials, offering.BasePrice.Rials);
        Assert.Equal(regFee.Rials, offering.RegistrationFee.Rials);
        Assert.Equal(matFee.Rials, offering.MaterialFee.Rials);

        // TotalBasePrice = BasePrice + RegistrationFee + MaterialFee
        var expectedTotalRials = basePrice.Rials + regFee.Rials + matFee.Rials;
        Assert.Equal(expectedTotalRials, offering.TotalBasePrice.Rials);
        Assert.Equal(3000000, offering.TotalBasePrice.ToTomans());

        // Update offering
        var newBase = Money.FromTomans(3000000);
        var updateRes = offering.Update(
            termId,
            offering.StartDateUtc,
            offering.EndDateUtc,
            sessionCount: 18,
            sessionDurationMinutes: 90,
            capacity: 25,
            basePrice: newBase,
            registrationFee: Money.Zero,
            materialFee: matFee,
            notes: "به‌روزرسانی شهریه",
            isActive: true);

        Assert.True(updateRes.IsSuccess);
        Assert.Equal(18, offering.SessionCount);
        Assert.Equal(25, offering.Capacity);
        Assert.Equal(newBase.Rials + matFee.Rials, offering.TotalBasePrice.Rials);
    }

    [Fact]
    public void Term_ValidatesRegistrationRangeAndCode()
    {
        var tenantId = Guid.NewGuid();
        var termStart = new DateOnly(2026, 7, 1);
        var termEnd = new DateOnly(2026, 9, 30);

        // Invalid: registration end before registration start
        var invReg = Term.Create(
            tenantId,
            "ترم تابستان ۱۴۰۵",
            termStart,
            termEnd,
            code: "SUM-1405",
            registrationStartsOn: new DateOnly(2026, 6, 25),
            registrationEndsOn: new DateOnly(2026, 6, 20));

        Assert.True(invReg.IsFailure);
        Assert.Equal("term.invalid_registration_range", invReg.Error.Code);

        // Valid creation
        var validTerm = Term.Create(
            tenantId,
            "ترم تابستان ۱۴۰۵",
            termStart,
            termEnd,
            code: "sum-1405",
            registrationStartsOn: new DateOnly(2026, 6, 1),
            registrationEndsOn: new DateOnly(2026, 6, 28),
            status: TermStatus.Upcoming);

        Assert.True(validTerm.IsSuccess);
        var term = validTerm.Value;
        Assert.Equal("SUM-1405", term.Code);
        Assert.Equal(TermStatus.Upcoming, term.Status);
        Assert.True(term.IsActive);
    }

    [Fact]
    public void Course_SupportsEducationalHierarchy_AndEnforcesAgeInvariants()
    {
        var tenantId = Guid.NewGuid();
        var deptId = Guid.NewGuid();
        var catId = Guid.NewGuid();

        // Invalid: min age > max age
        var invAge = Course.Create(
            tenantId,
            "دوره دیجیتال پینتینگ",
            "DP-01",
            categoryId: catId,
            departmentId: deptId,
            minAge: 16,
            maxAge: 12);

        Assert.True(invAge.IsFailure);
        Assert.Equal("course.invalid_age_range", invAge.Error.Code);

        // Valid course with full educational configuration
        var validCourse = Course.Create(
            tenantId,
            "دوره دیجیتال پینتینگ",
            "dp-01",
            categoryId: catId,
            description: "طراحی کانسپت با قلم نوری",
            syllabus: "طراحی مقدماتی، پرسپکتیو، رنگ‌شناسی",
            defaultDurationMinutes: 90,
            defaultSessionsCount: 12,
            certificateEnabled: true,
            departmentId: deptId,
            difficultyLevel: DifficultyLevel.Intermediate,
            minAge: 10,
            maxAge: 18,
            allowOnlineRegistration: true,
            allowInstallment: true,
            allowDiscount: true,
            requirePlacement: true,
            requireApproval: false);

        Assert.True(validCourse.IsSuccess);
        var course = validCourse.Value;
        Assert.Equal("DP-01", course.Code);
        Assert.Equal(deptId, course.DepartmentId);
        Assert.Equal(catId, course.CategoryId);
        Assert.Equal(DifficultyLevel.Intermediate, course.DifficultyLevel);
        Assert.Equal(10, course.MinAge);
        Assert.Equal(18, course.MaxAge);
        Assert.True(course.AllowOnlineRegistration);
        Assert.True(course.RequirePlacement);
        Assert.False(course.RequireApproval);
    }
}
