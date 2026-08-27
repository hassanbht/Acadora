using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase28InteractiveFeaturesTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void Homework_CreateAssignment_SubmitAndReview_CalculatesCorrectly()
    {
        var classId = Guid.NewGuid();
        var courseId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var studentId = Guid.NewGuid();

        var assignment = HomeworkAssignment.Create(
            _tenantId,
            classId,
            courseId,
            teacherId,
            title: "طراحی کاراکتر حیوان فانتزی",
            description: "طراحی یک کاراکتر گربه با خطوط نرم در فتوشاپ",
            dueDateUtc: DateTime.UtcNow.AddDays(7),
            maxScore: 100,
            attachmentUrl: "https://acadora.ir/files/homework1.pdf"
        );

        Assert.True(assignment.IsSuccess);
        Assert.Equal("طراحی کاراکتر حیوان فانتزی", assignment.Value.Title);

        var submission = HomeworkSubmission.Submit(
            _tenantId,
            assignment.Value.Id,
            studentId,
            fileAttachmentUrl: "https://acadora.ir/submissions/cat_artin.psd",
            studentNotes: "استاد روی سایه‌زنی گوش‌ها خیلی وقت گذاشتم."
        );

        Assert.True(submission.IsSuccess);
        Assert.Null(submission.Value.Score);

        var reviewRes = submission.Value.Review(
            teacherId,
            score: 95,
            feedback: "آفرین آرتین عزیز، سایه‌زنی و رنگ‌آمیزی بسیار خلاقانه بود.",
            sticker: HomeworkStickerReward.SuperArtist
        );

        Assert.True(reviewRes.IsSuccess);
        Assert.Equal(95, submission.Value.Score);
        Assert.Equal(HomeworkStickerReward.SuperArtist, submission.Value.Sticker);
    }

    [Fact]
    public void ReferralCode_GenerateAndUse_AppliesRewardCorrectly()
    {
        var ownerId = Guid.NewGuid();
        var refCode = ReferralCode.Generate(
            _tenantId,
            ownerId,
            customCode: "ARTIN-2026",
            discountPercentage: 15m,
            referrerReward: Money.FromTomans(150_000),
            maxUsages: 10
        );

        Assert.True(refCode.IsSuccess);
        Assert.Equal("ARTIN-2026", refCode.Value.Code);
        Assert.Equal(0, refCode.Value.UsagesCount);

        var useRes = refCode.Value.RecordUsage();
        Assert.True(useRes.IsSuccess);
        Assert.Equal(1, refCode.Value.UsagesCount);
    }

    [Fact]
    public void RoomBooking_BookResource_ValidatesTimeAndConfirms()
    {
        var roomId = Guid.NewGuid();
        var branchId = Guid.NewGuid();
        var staffId = Guid.NewGuid();

        var startTime = DateTime.UtcNow.AddDays(1);
        var endTime = startTime.AddHours(2);

        var booking = RoomBooking.Book(
            _tenantId,
            roomId,
            branchId,
            title: "کارگاه ورکشاپ انیمیشن استاپ موشن",
            reservedByStaffId: staffId,
            startTimeUtc: startTime,
            endTimeUtc: endTime,
            purpose: RoomBookingPurpose.Workshop,
            notes: "نیاز به ۱۰ دستگاه سه‌پایه و دوربین عکاسی"
        );

        Assert.True(booking.IsSuccess);
        Assert.True(booking.Value.IsConfirmed);
        Assert.Equal(RoomBookingPurpose.Workshop, booking.Value.Purpose);
    }

    [Fact]
    public void Announcement_CreateAndMarkRead_SetsStateProperly()
    {
        var staffId = Guid.NewGuid();
        var userId = Guid.NewGuid();

        var ann = Announcement.Create(
            _tenantId,
            title: "تعطیلی اضطراری کلاس‌ها به علت برودت هوا",
            content: "تمامی کلاس‌های شیفت عصر امروز به صورت جبرانی در پایان ترم برگزار خواهد شد.",
            authorStaffId: staffId,
            category: AnnouncementCategory.Urgent,
            isUrgent: true
        );

        Assert.True(ann.IsSuccess);
        Assert.True(ann.Value.IsUrgent);
        Assert.Equal(AnnouncementCategory.Urgent, ann.Value.Category);

        var readLog = AnnouncementReadLog.MarkRead(_tenantId, ann.Value.Id, userId);
        Assert.True(readLog.IsSuccess);
        Assert.Equal(ann.Value.Id, readLog.Value.AnnouncementId);
    }
}
