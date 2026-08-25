using Acadora.Modules.Academic.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase3AcademicTests
{
    [Fact]
    public void CourseCategory_CreateAndUpdate_ValidatesInvariants()
    {
        var tenantId = Guid.NewGuid();

        // Valid creation
        var catResult = CourseCategory.Create(
            tenantId,
            name: "هنرهای تجسمی",
            slug: "Visual-Arts",
            description: "شامل طراحی، نقاشی، آبرنگ و تصویرسازی",
            iconName: "palette",
            displayOrder: 1
        );

        Assert.True(catResult.IsSuccess);
        var category = catResult.Value;

        Assert.Equal("هنرهای تجسمی", category.Name);
        Assert.Equal("visual-arts", category.Slug); // Lowercase normalization
        Assert.Equal(1, category.DisplayOrder);
        Assert.True(category.IsActive);

        // Update
        var updateResult = category.Update("هنرهای تجسمی و دیجیتال", "visual-digital-arts", "توضیحات تکمیلی", "brush", 2);
        Assert.True(updateResult.IsSuccess);
        Assert.Equal("هنرهای تجسمی و دیجیتال", category.Name);
        Assert.Equal(2, category.DisplayOrder);

        // Deactivate
        category.SetStatus(false);
        Assert.False(category.IsActive);
    }

    [Fact]
    public void Course_And_CourseLevel_EnforcesInvariantsAndAgeRange()
    {
        var tenantId = Guid.NewGuid();
        var categoryId = Guid.NewGuid();

        var courseResult = Course.Create(
            tenantId,
            title: "کارگاه جامع انیمیشن دوبعدی",
            code: "ANI-2D-01",
            categoryId: categoryId,
            description: "آموزش اصول ۱۲ گانه انیمیشن و موهو",
            syllabus: "فصل ۱: حرکت و زمان‌بندی، فصل ۲: متحرک‌سازی کاراکتر",
            defaultDurationMinutes: 90,
            defaultSessionsCount: 16,
            certificateEnabled: true
        );

        Assert.True(courseResult.IsSuccess);
        var course = courseResult.Value;

        Assert.Equal("ANI-2D-01", course.Code);
        Assert.Equal(16, course.DefaultSessionsCount);
        Assert.True(course.CertificateEnabled);

        // Add Level 1: مقدماتی (Age 8 to 14)
        var level1Result = course.AddLevel(
            title: "سطح مقدماتی",
            code: "ANI-2D-L1",
            levelOrder: 1,
            sessionsCount: 12,
            tuition: Money.FromTomans(2_500_000), // 2.5M Tomans = 25M Rials
            minAge: 8,
            maxAge: 14,
            durationMinutes: 90
        );

        Assert.True(level1Result.IsSuccess);
        var level1 = level1Result.Value;
        Assert.Equal(25_000_000, level1.Tuition.Rials);
        Assert.Equal(8, level1.MinAgeYears);
        Assert.Equal(14, level1.MaxAgeYears);
        Assert.Single(course.Levels);

        // Add Level with Invalid Age Range (MinAge > MaxAge e.g. 16 to 10 -> Must Fail)
        var invalidLevelResult = course.AddLevel(
            title: "سطح پیشرفته",
            code: "ANI-2D-L2",
            levelOrder: 2,
            sessionsCount: 12,
            tuition: Money.FromTomans(3_000_000),
            minAge: 16,
            maxAge: 10 // Invalid
        );

        Assert.True(invalidLevelResult.IsFailure);
        Assert.Equal("course_level.invalid_age_range", invalidLevelResult.Error.Code);
    }

    [Fact]
    public void CoursePrerequisites_PreventsSelfReferenceAndDuplicates()
    {
        var tenantId = Guid.NewGuid();

        var course = Course.Create(tenantId, "تصویرسازی دیجیتال پیشرفته", "ILLUST-ADV").Value;
        var basicCourseId = Guid.NewGuid();

        // 1. Valid Prerequisite
        var prereqResult = course.AddPrerequisite(basicCourseId, isMandatory: true);
        Assert.True(prereqResult.IsSuccess);
        Assert.Single(course.Prerequisites);

        // 2. Duplicate Prerequisite (Must Fail)
        var duplicateResult = course.AddPrerequisite(basicCourseId, isMandatory: true);
        Assert.True(duplicateResult.IsFailure);
        Assert.Equal("course.prerequisite_exists", duplicateResult.Error.Code);

        // 3. Self-Referencing Prerequisite (Course cannot be prerequisite of itself -> Must Fail)
        var selfPrereqResult = course.AddPrerequisite(course.Id);
        Assert.True(selfPrereqResult.IsFailure);
        Assert.Equal("course.self_prerequisite", selfPrereqResult.Error.Code);

        // 4. Remove Prerequisite
        course.RemovePrerequisite(prereqResult.Value.Id);
        Assert.Empty(course.Prerequisites);
    }

    [Fact]
    public void CoursePackage_And_Addons_CalculatesPricingAndValidity()
    {
        var tenantId = Guid.NewGuid();
        var levelId = Guid.NewGuid();

        var packageResult = CoursePackage.Create(
            tenantId,
            levelId,
            title: "بسته ترم بهار (۱۲ جلسه + کیت طراحی)",
            sessionCount: 12,
            validityDays: 120, // 4 months
            price: Money.FromTomans(3_200_000),
            discount: Money.FromTomans(200_000)
        );

        Assert.True(packageResult.IsSuccess);
        var package = packageResult.Value;

        Assert.Equal(12, package.SessionCount);
        Assert.Equal(120, package.ValidityDays);
        Assert.Equal(32_000_000, package.Price.Rials);
        Assert.Equal(2_000_000, package.DiscountAmount.Rials);

        // Add Addons
        var addon1 = package.AddAddon("کیت رنگ و قلم‌مو حرفه‌ای", Money.FromTomans(450_000), isMandatory: true, "شامل ۱۰ رنگ و ۳ قلم");
        var addon2 = package.AddAddon("کتاب راهنمای تصویرسازی", Money.FromTomans(150_000), isMandatory: false);

        Assert.True(addon1.IsSuccess);
        Assert.True(addon2.IsSuccess);
        Assert.Equal(2, package.Addons.Count);
        Assert.True(package.Addons.First(a => a.Title.Contains("کیت")).IsMandatory);
    }

    [Fact]
    public void TeacherCourseQualification_AssignsLeadTeacherAndCourse()
    {
        var tenantId = Guid.NewGuid();
        var teacherPersonId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var levelId = Guid.NewGuid();

        var qualResult = TeacherCourseQualification.Create(
            tenantId,
            teacherPersonId,
            courseId,
            levelId,
            isLeadTeacher: true,
            notes: "مدرس ارشد و طراح سرفصل‌های دوره"
        );

        Assert.True(qualResult.IsSuccess);
        var qual = qualResult.Value;

        Assert.Equal(teacherPersonId, qual.TeacherPersonId);
        Assert.Equal(courseId, qual.CourseId);
        Assert.Equal(levelId, qual.CourseLevelId);
        Assert.True(qual.IsLeadTeacher);
        Assert.Equal("مدرس ارشد و طراح سرفصل‌های دوره", qual.Notes);
    }
}
