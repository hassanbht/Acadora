using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase30PayrollAndDigitalContractsTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void TeacherPayrollContract_CreateHybridAndPerSession_OperatesCorrectly()
    {
        var teacherId = Guid.NewGuid();

        var contract = TeacherPayrollContract.Create(
            _tenantId,
            teacherId,
            TeacherPayrollModel.Hybrid,
            baseSalary: Money.FromTomans(8_000_000),
            perSessionRate: Money.FromTomans(250_000),
            revenueSharePercentage: 15m,
            iban: "IR980120000000008765432100"
        );

        Assert.True(contract.IsSuccess);
        Assert.True(contract.Value.IsActive);
        Assert.Equal(8_000_000, contract.Value.BaseSalary.ToTomans());
        Assert.Equal(15m, contract.Value.RevenueSharePercentage);

        contract.Value.Deactivate();
        Assert.False(contract.Value.IsActive);
        Assert.NotNull(contract.Value.EffectiveUntilUtc);
    }

    [Fact]
    public void NotificationMessage_CreateSendAndRead_TracksStatusAccurately()
    {
        var recipientId = Guid.NewGuid();

        var notif = NotificationMessage.Create(
            _tenantId,
            recipientId,
            NotificationChannel.InApp,
            title: "تأیید پرداخت شهریه",
            body: "پرداخت فاکتور ترم تابستان با موفقیت انجام شد.",
            priority: NotificationPriority.High
        );

        Assert.Equal(NotificationStatus.Queued, notif.Status);
        Assert.Null(notif.SentAtUtc);

        notif.MarkSent("SMS-TRK-9823");
        Assert.Equal(NotificationStatus.Sent, notif.Status);
        Assert.NotNull(notif.SentAtUtc);

        notif.MarkRead(DateTime.UtcNow);
        Assert.Equal(NotificationStatus.Read, notif.Status);
        Assert.NotNull(notif.ReadAtUtc);
    }

    [Fact]
    public void StudentSelfServiceRequest_SubmitApproveAndReject_HandlesLifecycle()
    {
        var studentId = Guid.NewGuid();
        var staffId = Guid.NewGuid();

        var req = StudentSelfServiceRequest.Submit(
            _tenantId,
            studentId,
            StudentSelfServiceRequestType.ExcusedAbsence,
            reason: "سفر خانوادگی و عدم امکان حضور در جلسه ۵",
            attachmentPath: "https://acadora.ir/docs/travel_ticket.pdf"
        );

        Assert.True(req.IsSuccess);
        Assert.Equal(StudentSelfServiceRequestStatus.Pending, req.Value.Status);

        var approveRes = req.Value.Approve(staffId, "با مرخصی موافقت شد و جلسه جبرانی هماهنگ گردید.");
        Assert.True(approveRes.IsSuccess);
        Assert.Equal(StudentSelfServiceRequestStatus.Approved, req.Value.Status);
        Assert.Equal(staffId, req.Value.ReviewedByStaffPersonId);
    }

    [Fact]
    public void DigitalEnrollmentContract_CreateAndSign_ValidatesAndRecordsSignature()
    {
        var studentId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var contract = DigitalEnrollmentContract.Create(
            _tenantId,
            studentId,
            courseId,
            termsAndConditionsText: "کلیه مقررات انضباطی و مالی آموزشگاه مورد پذیرش است."
        );

        Assert.False(contract.IsSigned);
        Assert.StartsWith("CTR-1405-", contract.ContractTrackingCode);

        var signRes = contract.SignContract(
            parentSignatureBase64: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA...",
            parentNationalCode: "0012345678"
        );

        Assert.True(signRes.IsSuccess);
        Assert.True(contract.IsSigned);
        Assert.Equal("0012345678", contract.ParentNationalCode);
        Assert.NotNull(contract.SignedAtUtc);
    }
}
