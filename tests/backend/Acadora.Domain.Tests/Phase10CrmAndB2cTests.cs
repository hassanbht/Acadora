using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase10CrmAndB2cTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void Lead_PipelineStages_TransitionsProperlyAndTracksLostReason()
    {
        // Arrange
        var mobile = PhoneNumber.Create("09121234567").Value;
        var lead = Lead.Create(_tenantId, "نیلوفر امینی", mobile, LeadSource.Instagram).Value;

        Assert.Equal(LeadPipelineStage.New, lead.Stage);
        Assert.Equal(LeadSource.Instagram, lead.Source);

        // Act 1: Transition to Contacted
        lead.UpdateStage(LeadPipelineStage.Contacted);
        Assert.Equal(LeadPipelineStage.Contacted, lead.Stage);

        // Act 2: Transition to Consultation
        lead.UpdateStage(LeadPipelineStage.Consultation);
        Assert.Equal(LeadPipelineStage.Consultation, lead.Stage);

        // Act 3: Transition to Lost with Reason
        lead.UpdateStage(LeadPipelineStage.Lost, LeadLostReason.Price, "شهریه از بودجه خانواده بالاتر بود");
        Assert.Equal(LeadPipelineStage.Lost, lead.Stage);
        Assert.Equal(LeadLostReason.Price, lead.LostReason);
        Assert.Equal("شهریه از بودجه خانواده بالاتر بود", lead.LostNotes);
    }

    [Fact]
    public void LeadActivity_AddActivity_AppendsToHistoryAndUpdatesNextFollowUp()
    {
        // Arrange
        var mobile = PhoneNumber.Create("09351234567").Value;
        var lead = Lead.Create(_tenantId, "پرهام حسینی", mobile, LeadSource.Website).Value;
        var staffId = Guid.NewGuid();
        var nextFollowUp = DateTime.UtcNow.AddDays(2);

        // Act
        lead.AddActivity(LeadActivityType.PhoneCall, "تماس گرفته شد، برای کارگاه انیمیشن مشتاق است", staffId, nextFollowUp);
        lead.AddActivity(LeadActivityType.Note, "ارسال کاتالوگ دوره‌ها از طریق ایتا", staffId);

        // Assert
        Assert.Equal(2, lead.Activities.Count);
        Assert.Equal(nextFollowUp, lead.NextFollowUpAtUtc);
    }

    [Fact]
    public void LeadService_ConvertLead_CreatesStudentProfileAndMarksConverted()
    {
        // Arrange
        var mobile = PhoneNumber.Create("09191234567").Value;
        var lead = Lead.Create(_tenantId, "آرین شجاعی", mobile, LeadSource.Referral).Value;
        var leadService = new LeadService();

        // Act
        var result = leadService.ConvertLeadToStudent(
            lead,
            nationalId: "0087654321",
            birthDateUtc: new DateTime(2015, 5, 10, 0, 0, 0, DateTimeKind.Utc),
            emergencyContactName: "مادر - خانم احمدی");

        // Assert
        Assert.True(result.IsSuccess);
        var student = result.Value.StudentProfile;
        Assert.Equal(result.Value.Person.Id, student.PersonId);
        Assert.Equal(StudentStatus.Registered, student.Status);
        Assert.Equal(LeadPipelineStage.Converted, lead.Stage);
        Assert.Equal(student.Id, lead.ConvertedStudentPersonId);
        Assert.NotNull(lead.ConvertedAtUtc);

        // Act - Attempt converting again should fail
        var secondConvert = leadService.ConvertLeadToStudent(lead, "0087654321");
        Assert.True(secondConvert.IsFailure);
        Assert.Equal("lead.already_converted", secondConvert.Error.Code);
    }

    [Fact]
    public void StudentSelfServiceRequest_ApprovalAndRejectionFlow()
    {
        // Arrange
        var studentId = Guid.NewGuid();
        var staffId = Guid.NewGuid();

        // Act 1: Submit Excused Absence
        var request = StudentSelfServiceRequest.Submit(
            _tenantId,
            studentId,
            StudentSelfServiceRequestType.ExcusedAbsence,
            "بیماری و گواهی پزشک",
            attachmentPath: "/docs/medical-cert.pdf").Value;

        Assert.Equal(StudentSelfServiceRequestStatus.Pending, request.Status);

        // Act 2: Approve Request
        var approveResult = request.Approve(staffId, "با غیبت موجه موافقت شد و اعتبار جبرانی افزوده شد");
        Assert.True(approveResult.IsSuccess);
        Assert.Equal(StudentSelfServiceRequestStatus.Approved, request.Status);
        Assert.Equal(staffId, request.ReviewedByStaffPersonId);

        // Act 3: Double action should fail
        var rejectAfterApprove = request.Reject(staffId, "رد شد");
        Assert.True(rejectAfterApprove.IsFailure);
    }

    [Fact]
    public void ReferralCode_GenerateAndRecordUsage_TracksUsageLimit()
    {
        // Arrange
        var ownerId = Guid.NewGuid();
        var code = ReferralCode.Generate(
            _tenantId,
            ownerId,
            customCode: "REF-SUMMER",
            discountPercentage: 15m,
            referrerReward: Money.FromTomans(250_000),
            maxUsages: 2).Value;

        Assert.Equal("REF-SUMMER", code.Code);
        Assert.Equal(15m, code.NewStudentDiscountPercentage);
        Assert.Equal(250_000, code.ReferrerRewardAmount.ToTomans());

        // Act 1: Usage 1
        var u1 = code.RecordUsage();
        Assert.True(u1.IsSuccess);
        Assert.Equal(1, code.UsagesCount);

        // Act 2: Usage 2 (Max reached)
        var u2 = code.RecordUsage();
        Assert.True(u2.IsSuccess);
        Assert.Equal(2, code.UsagesCount);

        // Act 3: Usage 3 (Exceeds max)
        var u3 = code.RecordUsage();
        Assert.True(u3.IsFailure);
        Assert.Equal("referral.max_usages_reached", u3.Error.Code);
    }

    [Fact]
    public void RenewalAndLoyaltyService_ApplyReferralReward_CalculatesRewardsAccurately()
    {
        // Arrange
        var service = new RenewalAndLoyaltyService();
        var referrerPersonId = Guid.NewGuid();
        var newStudentId = Guid.NewGuid();

        var referralCode = ReferralCode.Generate(
            _tenantId,
            referrerPersonId,
            customCode: "RAD-FAMILY",
            discountPercentage: 10m,
            referrerReward: Money.FromTomans(200_000)).Value;

        var referrerAccount = BillingAccount.Create(
            _tenantId,
            BillingAccountOwnerType.Family,
            referrerPersonId,
            "حساب خانواده راد").Value;

        var tuitionAmount = Money.FromTomans(2_500_000); // 2,500,000 Tomans tuition

        // Act
        var result = service.CalculateReferralReward(referralCode, newStudentId, tuitionAmount);

        // Assert
        Assert.True(result.IsSuccess);
        // Student discount = 10% of 2.5M = 250,000 Tomans
        Assert.Equal(250_000, result.Value.studentDiscount.ToTomans());
        Assert.Equal(200_000, result.Value.referrerRewardAmount.ToTomans());

        // Credit to Referrer Billing Account in Append-Only Ledger
        var ledgerEntry = referrerAccount.RecordTransaction(
            LedgerEntryType.Credit,
            result.Value.referrerRewardAmount,
            LedgerCategory.Payment,
            result.Value.rewardDescription).Value;

        Assert.Equal(200_000, referrerAccount.Balance.ToTomans());
        Assert.Equal(200_000, ledgerEntry.Amount.ToTomans());
        Assert.Single(referrerAccount.LedgerEntries);
    }

    [Fact]
    public void RenewalAndLoyaltyService_IsEligibleForEarlyRenewal_DetectsAccurately()
    {
        var service = new RenewalAndLoyaltyService();

        // 12 sessions total, 10 completed -> 2 remaining (<= 3) -> Eligible
        Assert.True(service.IsEligibleForEarlyRenewal(12, 10, remainingSessionsThreshold: 3));

        // 12 sessions total, 6 completed -> 6 remaining (> 3) -> Not eligible
        Assert.False(service.IsEligibleForEarlyRenewal(12, 6, remainingSessionsThreshold: 3));
    }

    [Fact]
    public void LoyaltyPointLedger_AppendsPointsAndMaintainsBalance()
    {
        // Arrange
        var studentId = Guid.NewGuid();

        // Act 1: Earn points for full attendance
        var entry1 = LoyaltyPointLedgerEntry.Record(
            _tenantId,
            studentId,
            LoyaltyPointTransactionType.EarnedForAttendance,
            pointsChange: 50,
            currentBalance: 0,
            description: "حضور کامل و بدون تأخیر در ترم تابستان");

        Assert.Equal(50, entry1.BalanceAfter);

        // Act 2: Earn points for early renewal
        var entry2 = LoyaltyPointLedgerEntry.Record(
            _tenantId,
            studentId,
            LoyaltyPointTransactionType.EarnedForEarlyRenewal,
            pointsChange: 100,
            currentBalance: entry1.BalanceAfter,
            description: "ثبت‌نام زودهنگام ترم پاییز");

        Assert.Equal(150, entry2.BalanceAfter);

        // Act 3: Redeem points for discount
        var entry3 = LoyaltyPointLedgerEntry.Record(
            _tenantId,
            studentId,
            LoyaltyPointTransactionType.RedeemedForDiscount,
            pointsChange: -80,
            currentBalance: entry2.BalanceAfter,
            description: "تبدیل ۸۰ امتیاز به تخفیف شهریه");

        Assert.Equal(70, entry3.BalanceAfter);
    }
}
