using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase29AdvancedOperationsTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void AcademyEvent_CreateAndRegister_DecrementsRemainingCapacity()
    {
        var ev = AcademyEvent.Create(
            _tenantId,
            title: "مسترکلاس طراحی دیجیتال با قلم نوری",
            description: "ورکشاپ ۴ ساعته آموزش اصول کانسپت آرت",
            type: EventType.Workshop,
            startDateTimeUtc: DateTime.UtcNow.AddDays(5),
            endDateTimeUtc: DateTime.UtcNow.AddDays(5).AddHours(4),
            capacity: 15,
            ticketPrice: Money.FromTomans(450_000),
            instructorNames: "استاد بهرامی"
        );

        Assert.True(ev.IsSuccess);
        Assert.Equal(15, ev.Value.RemainingCapacity);

        var regRes = ev.Value.RegisterAttendee(Guid.NewGuid(), "آرتین بهتویی", "09120000000", Money.FromTomans(450_000));
        Assert.True(regRes.IsSuccess);
        Assert.Equal(1, ev.Value.RegisteredCount);
        Assert.Equal(14, ev.Value.RemainingCapacity);
    }

    [Fact]
    public void SmsCampaign_Create_CalculatesTotalCostAndSetsStatus()
    {
        var staffId = Guid.NewGuid();
        var campaign = SmsCampaign.Create(
            _tenantId,
            title: "اطلاعیه یادآوری تسویه شهریه پایان ترم",
            messageTemplate: "سلام %name% عزیز، لطفاً نسبت به تسویه حساب ترم جاری اقدام فرمایید.",
            targetAudience: SmsCampaignAudience.DebtorsOnly,
            recipientsCount: 45,
            sentByStaffId: staffId,
            unitCost: Money.FromTomans(200)
        );

        Assert.True(campaign.IsSuccess);
        Assert.Equal(45, campaign.Value.RecipientsCount);
        Assert.Equal(SmsCampaignStatus.Sent, campaign.Value.Status);
        Assert.Equal(9000, campaign.Value.TotalCost.ToTomans()); // 45 * 200 = 9000 Tomans
    }

    [Fact]
    public void StudentSkillGrowth_GenerateReport_CalculatesMetricsCorrectly()
    {
        var studentId = Guid.NewGuid();
        var engine = new StudentSkillGrowthInfographicEngine();

        var report = engine.GenerateGrowthReport(
            studentId,
            completedProjects: 8,
            onTimeSubmissions: 8,
            attendanceRatePercent: 100,
            teacherEvaluationScore: 90
        );

        Assert.Equal(studentId, report.StudentId);
        Assert.Equal(95, report.CreativityScore);
        Assert.Equal(100, report.TechniqueScore);
        Assert.Equal(90, report.ProblemSolvingScore);
        Assert.Equal(100, report.DisciplineScore);
        Assert.True(report.OverallGrowthPercentage >= 90);
        Assert.Contains("رشد مهارتی و خلاقیت فوق‌العاده", report.SummaryNarrative);
    }

    [Fact]
    public void ExhibitionArtwork_CreateLikeAndFeature_OperatesProperly()
    {
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var artwork = ExhibitionArtwork.Create(
            _tenantId,
            studentId,
            courseId,
            title: "پرتره گربه با کلاه شعبده‌بازی",
            description: "طراحی دیجیتال در فتوشاپ با براش‌های آبرنگی",
            mediumOrSoftware: "Photoshop & Wacom",
            imageUrl: "https://acadora.ir/gallery/cat_portrait.jpg"
        );

        Assert.True(artwork.IsSuccess);
        Assert.Equal(0, artwork.Value.LikesCount);
        Assert.False(artwork.Value.IsFeaturedOfMonth);

        artwork.Value.AddLike();
        artwork.Value.AddLike();
        Assert.Equal(2, artwork.Value.LikesCount);

        artwork.Value.SetFeatured(true);
        Assert.True(artwork.Value.IsFeaturedOfMonth);
    }

    [Fact]
    public void TeacherPayslip_GenerateApproveAndPay_TransitionsCorrectly()
    {
        var teacherId = Guid.NewGuid();
        var staffId = Guid.NewGuid();

        var payslip = TeacherPayslip.Create(
            _tenantId,
            teacherId,
            Guid.NewGuid(),
            Guid.NewGuid(),
            TeacherPayrollModel.PerSession,
            grossAmount: Money.FromTomans(6_000_000), // 20 sessions * 300,000 Tomans
            totalSessions: 20,
            totalMinutes: 1800,
            pendingUnconfirmedSessions: 0
        );

        payslip.ApplyAdjustments(
            bonus: Money.FromTomans(500_000),
            deduction: Money.FromTomans(100_000),
            tax: Money.Zero,
            insurance: Money.Zero
        );

        Assert.Equal(6_400_000, payslip.NetAmount.ToTomans()); // 6.0M + 0.5M - 0.1M = 6.4M
        Assert.Equal(PayslipStatus.Draft, payslip.Status);

        var approveRes = payslip.Approve(staffId, DateTime.UtcNow);
        Assert.True(approveRes.IsSuccess);
        Assert.Equal(PayslipStatus.Approved, payslip.Status);

        var payRes = payslip.MarkPaid(DateTime.UtcNow);
        Assert.True(payRes.IsSuccess);
        Assert.Equal(PayslipStatus.Paid, payslip.Status);
    }
}
