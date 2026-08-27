using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase27OperationalAndSecurityTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void PickupAuthorization_CreateAndToggleStatus_WorksCorrectly()
    {
        var studentPersonId = Guid.NewGuid();
        var phone = PhoneNumber.Create("09121112233");
        var person = PickupAuthorization.Create(
            _tenantId,
            studentPersonId,
            authorizedPersonName: "مریم احمدی",
            relationship: "خاله کودک",
            phone: phone.Value,
            nationalCode: "0012345678",
            photoUrl: "https://acadora.ir/photos/pickup1.jpg",
            notes: "مجاز به تحویل‌گیری در روزهای فرد"
        );

        Assert.True(person.IsSuccess);
        Assert.Equal("مریم احمدی", person.Value.AuthorizedPersonName);
        Assert.Equal("خاله کودک", person.Value.Relationship);
        Assert.True(person.Value.IsActive);

        person.Value.SetStatus(false);
        Assert.False(person.Value.IsActive);

        person.Value.SetStatus(true);
        Assert.True(person.Value.IsActive);
    }

    [Fact]
    public void ChildPickupLog_RecordLog_SavesVerificationDetails()
    {
        var studentPersonId = Guid.NewGuid();
        var authorizedPersonId = Guid.NewGuid();
        var staffUserId = Guid.NewGuid();

        var log = ChildPickupLog.Create(
            _tenantId,
            studentPersonId,
            pickedUpByName: "علی رضایی",
            verifiedByStaffUserId: staffUserId,
            pickupAuthorizationId: authorizedPersonId,
            pickedUpAtUtc: DateTime.UtcNow,
            notes: "اسکن موفق QR Code خروج توسط گیت نگهبانی"
        );

        Assert.True(log.IsSuccess);
        Assert.Equal("علی رضایی", log.Value.PickedUpByPersonName);
        Assert.Equal(staffUserId, log.Value.VerifiedByStaffUserId);
        Assert.Equal(authorizedPersonId, log.Value.PickupAuthorizationId);
    }

    [Fact]
    public void Expense_CreateAndMarkPaid_UpdatesLifecycleStatus()
    {
        var staffPersonId = Guid.NewGuid();
        var branchId = Guid.NewGuid();

        var expense = Expense.Create(
            _tenantId,
            title: "خرید رنگ روغن و بوم نقاشی برای کارگاه تابستانه",
            category: ExpenseCategory.Materials,
            amount: Money.FromTomans(850_000),
            expenseDateUtc: DateTime.UtcNow,
            createdByPersonId: staffPersonId,
            branchId: branchId,
            description: "فاکتور خرید شماره ۱۲۴۵ از شهر کتاب",
            receiptAttachmentPath: "/receipts/mat-1245.pdf"
        );

        Assert.True(expense.IsSuccess);
        Assert.Equal(ExpenseCategory.Materials, expense.Value.Category);
        Assert.Equal(Money.FromTomans(850_000), expense.Value.Amount);
        Assert.Equal(ExpenseStatus.Approved, expense.Value.Status);

        expense.Value.MarkPaid();
        Assert.Equal(ExpenseStatus.Paid, expense.Value.Status);
    }

    [Fact]
    public void Certificate_IssueAndVerify_ContainsQrAndValidStatus()
    {
        var studentPersonId = Guid.NewGuid();
        var courseId = Guid.NewGuid();

        var cert = Certificate.Issue(
            _tenantId,
            studentPersonId,
            studentFullName: "آرتین بهتویی",
            courseId: courseId,
            courseTitle: "دوره جامع مدل‌سازی سه‌بعدی و انیمیشن",
            finalGrade: "عالی (A+)",
            scorePercent: 98.5
        );

        Assert.True(cert.IsSuccess);
        Assert.Equal(CertificateStatus.Valid, cert.Value.Status);
        Assert.StartsWith("CERT-", cert.Value.VerificationCode);
        Assert.Contains(cert.Value.VerificationCode, cert.Value.QrCodeData);
    }
}
