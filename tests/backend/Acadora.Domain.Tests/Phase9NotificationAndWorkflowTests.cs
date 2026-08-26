using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase9NotificationAndWorkflowTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void NotificationEngine_TemplateInterpolation_ReplacesVariablesAccurately()
    {
        // Arrange
        var templateFa = "هنرجوی گرامی {StudentName}، کلاس {CourseTitle} شما در تاریخ {SessionDate} رأس ساعت {Time} برگزار می‌شود.";
        var parameters = new Dictionary<string, string>
        {
            { "StudentName", "سارا راد" },
            { "CourseTitle", "نقاشی دیجیتال" },
            { "SessionDate", "1405/06/10" },
            { "Time", "16:00" }
        };

        // Act
        var result = NotificationEngine.InterpolateTemplate(templateFa, parameters);

        // Assert
        Assert.Equal("هنرجوی گرامی سارا راد، کلاس نقاشی دیجیتال شما در تاریخ 1405/06/10 رأس ساعت 16:00 برگزار می‌شود.", result);
    }

    [Fact]
    public void NotificationEngine_CalculateSmsParts_CalculatesPersianAndAsciiAccurately()
    {
        // 1. Short Persian text (<= 70 chars) -> 1 Part
        var shortPersian = "سلام، کلاس شما فردا برگزار می‌شود.";
        Assert.Equal(1, NotificationEngine.CalculateSmsParts(shortPersian));

        // 2. Long Persian text (> 70 chars, e.g. 140 chars) -> 3 Parts (70 + 67 + ...)
        var longPersian = new string('ت', 140);
        Assert.Equal(3, NotificationEngine.CalculateSmsParts(longPersian));

        // 3. Short ASCII text (<= 160 chars) -> 1 Part
        var shortAscii = "Your class is scheduled for tomorrow at 10:00 AM.";
        Assert.Equal(1, NotificationEngine.CalculateSmsParts(shortAscii));

        // 4. Long ASCII text (> 160 chars, e.g. 200 chars) -> 2 Parts
        var longAscii = new string('a', 200);
        Assert.Equal(2, NotificationEngine.CalculateSmsParts(longAscii));
    }

    [Fact]
    public void NotificationEngine_QuietHours_DetectsLateNightIranTime()
    {
        // Iran is UTC+3:30
        // 20:00 UTC = 23:30 Iran Time (Night / Quiet Hours)
        var nightUtc = new DateTime(2026, 8, 26, 20, 0, 0, DateTimeKind.Utc);
        Assert.True(NotificationEngine.IsQuietHours(nightUtc));

        // 10:00 UTC = 13:30 Iran Time (Day / Active Hours)
        var dayUtc = new DateTime(2026, 8, 26, 10, 0, 0, DateTimeKind.Utc);
        Assert.False(NotificationEngine.IsQuietHours(dayUtc));

        // 02:00 UTC = 05:30 Iran Time (Early Morning / Quiet Hours)
        var earlyMorningUtc = new DateTime(2026, 8, 26, 2, 0, 0, DateTimeKind.Utc);
        Assert.True(NotificationEngine.IsQuietHours(earlyMorningUtc));
    }

    [Fact]
    public void TenantSmsWallet_CreditAndDeduction_TracksBalanceAndTransactions()
    {
        // Arrange
        var wallet = TenantSmsWallet.Create(_tenantId, initialCharge: Money.FromTomans(50_000));
        Assert.Equal(50_000, wallet.Balance.ToTomans());
        Assert.Single(wallet.Transactions);

        // Act - Deduct for 2 parts SMS (unit price = 120 Tomans / 1200 Rials)
        var deductResult = wallet.DeductForSms(2, "09123456789");

        // Assert
        Assert.True(deductResult.IsSuccess);
        Assert.Equal(2, wallet.TotalSmsSentCount);
        Assert.Equal(49_760, wallet.Balance.ToTomans()); // 50,000 - 240 = 49,760 Tomans
        Assert.Equal(2, wallet.Transactions.Count);

        // Act - Deduct with insufficient balance
        var hugeParts = 100000;
        var failResult = wallet.DeductForSms(hugeParts, "09123456789");
        Assert.True(failResult.IsFailure);
        Assert.Equal("sms_wallet.insufficient_balance", failResult.Error.Code);
    }

    [Fact]
    public void FormValidationEngine_ValidatesRequiredAndFieldConstraints()
    {
        // Arrange
        var engine = new FormValidationEngine();
        var template = FormTemplate.Create(_tenantId, "registration_v1", "فرم ثبت‌نام", "Registration").Value;

        template.AddField(new FormFieldDefinition
        {
            Key = "fullName",
            LabelFa = "نام و نام خانوادگی",
            FieldType = FormFieldType.Text,
            IsRequired = true,
            MinLength = 3
        });

        template.AddField(new FormFieldDefinition
        {
            Key = "nationalId",
            LabelFa = "کد ملی",
            FieldType = FormFieldType.NationalId,
            IsRequired = true
        });

        template.AddField(new FormFieldDefinition
        {
            Key = "mobile",
            LabelFa = "شماره همراه",
            FieldType = FormFieldType.PhoneNumber,
            IsRequired = true
        });

        // Act 1: Missing Required Field
        var emptyAnswers = new Dictionary<string, string>();
        var resultEmpty = engine.ValidateSubmission(template, emptyAnswers);
        Assert.True(resultEmpty.IsFailure);
        Assert.StartsWith("form.field_required", resultEmpty.Error.Code);

        // Act 2: Invalid National ID (< 10 digits)
        var badNationalIdAnswers = new Dictionary<string, string>
        {
            { "fullName", "علی رضایی" },
            { "nationalId", "12345" },
            { "mobile", "09121234567" }
        };
        var resultBadNationalId = engine.ValidateSubmission(template, badNationalIdAnswers);
        Assert.True(resultBadNationalId.IsFailure);
        Assert.Equal("form.invalid_national_id.nationalId", resultBadNationalId.Error.Code);

        // Act 3: Valid Answers
        var validAnswers = new Dictionary<string, string>
        {
            { "fullName", "علی رضایی" },
            { "nationalId", "0012345678" },
            { "mobile", "09121234567" }
        };
        var resultSuccess = engine.ValidateSubmission(template, validAnswers);
        Assert.True(resultSuccess.IsSuccess);
    }

    [Fact]
    public void FormValidationEngine_ShowIfCondition_SkipsValidationWhenHidden()
    {
        // Arrange
        var engine = new FormValidationEngine();
        var template = FormTemplate.Create(_tenantId, "survey_v1", "نظرسنجی", "Survey").Value;

        template.AddField(new FormFieldDefinition
        {
            Key = "reason",
            LabelFa = "علت انتخاب",
            FieldType = FormFieldType.Select,
            IsRequired = true
        });

        template.AddField(new FormFieldDefinition
        {
            Key = "otherDetails",
            LabelFa = "توضیحات بیشتر",
            FieldType = FormFieldType.TextArea,
            IsRequired = true,
            ShowIfCondition = "reason == 'other'"
        });

        // Case 1: reason is 'instagram' -> otherDetails is NOT visible, so NOT required
        var answers1 = new Dictionary<string, string> { { "reason", "instagram" } };
        var result1 = engine.ValidateSubmission(template, answers1);
        Assert.True(result1.IsSuccess);

        // Case 2: reason is 'other' -> otherDetails IS visible and required
        var answers2 = new Dictionary<string, string> { { "reason", "other" } };
        var result2 = engine.ValidateSubmission(template, answers2);
        Assert.True(result2.IsFailure);
        Assert.Equal("form.field_required.otherDetails", result2.Error.Code);
    }

    [Fact]
    public void FormValidationEngine_CalculateDocumentHash_ProducesDeterministicSha256()
    {
        // Arrange
        var answers = new Dictionary<string, string>
        {
            { "firstName", "سحر" },
            { "lastName", "کریمی" },
            { "course", "انیمیشن سه‌بعدی" }
        };

        // Act
        var hash1 = FormValidationEngine.CalculateDocumentHash("enrollment_form", 1, answers);
        var hash2 = FormValidationEngine.CalculateDocumentHash("enrollment_form", 1, answers);

        // Assert
        Assert.NotNull(hash1);
        Assert.Equal(64, hash1.Length); // SHA-256 hex string length
        Assert.Equal(hash1, hash2);
    }

    [Fact]
    public void FormTemplate_Versioning_CreatesNewVersionWithoutAlteringPreviousVersion()
    {
        // Arrange
        var templateV1 = FormTemplate.Create(_tenantId, "medical_info", "اطلاعات پزشکی", "Medical Info").Value;
        templateV1.AddField(new FormFieldDefinition { Key = "allergy", LabelFa = "آلرژی و حساسیت" });

        // Act
        var templateV2 = templateV1.CreateNewVersion("اطلاعات پزشکی و سلامت جامع", "توضیحات تکمیلی");
        templateV2.AddField(new FormFieldDefinition { Key = "bloodType", LabelFa = "گروه خونی" });

        // Assert
        Assert.Equal(1, templateV1.Version);
        Assert.Single(templateV1.Fields);

        Assert.Equal(2, templateV2.Version);
        Assert.Equal(2, templateV2.Fields.Count);
        Assert.Equal("medical_info", templateV2.Key);
    }

    [Fact]
    public void WorkflowInstance_TransitionFlow_LogsActivitiesAndTransitionsToApproved()
    {
        // Arrange
        var workflow = WorkflowDefinition.Create(_tenantId, "withdrawal_v1", "گردش کار انصراف").Value;
        var step1 = new WorkflowStep(_tenantId, workflow.Id, 1, "reception", "بررسی منشی", "Receptionist", 24);
        var step2 = new WorkflowStep(_tenantId, workflow.Id, 2, "finance", "محاسبه مالی", "Accountant", 12);
        var step3 = new WorkflowStep(_tenantId, workflow.Id, 3, "manager", "تأیید مدیر", "Manager", 24);

        workflow.AddStep(step1);
        workflow.AddStep(step2);
        workflow.AddStep(step3);

        var submissionId = Guid.NewGuid();
        var staffId1 = Guid.NewGuid();
        var staffId2 = Guid.NewGuid();
        var managerId = Guid.NewGuid();

        // Act - Step 1: Start & Transition by Receptionist
        var instance = WorkflowInstance.Start(_tenantId, workflow.Key, submissionId, "Receptionist");
        Assert.Equal(WorkflowInstanceStatus.InProgress, instance.Status);
        Assert.Equal(1, instance.CurrentStepOrder);

        var t1 = instance.Transition("Approve", staffId1, "Accountant", isFinalStep: false, "مدارک بررسی و تأیید شد");
        Assert.True(t1.IsSuccess);
        Assert.Equal(2, instance.CurrentStepOrder);
        Assert.Equal("Accountant", instance.CurrentRoleRequired);

        // Act - Step 2: Transition by Accountant
        var t2 = instance.Transition("Calculate", staffId2, "Manager", isFinalStep: false, "مبلغ ۵۰۰,۰۰۰ تومان استرداد محاسبه شد");
        Assert.True(t2.IsSuccess);
        Assert.Equal(3, instance.CurrentStepOrder);
        Assert.Equal("Manager", instance.CurrentRoleRequired);

        // Act - Step 3: Final Approval by Manager
        var t3 = instance.Transition("Approve", managerId, null, isFinalStep: true, "موافقت شد و دستور پرداخت صادر گردید");
        Assert.True(t3.IsSuccess);
        Assert.Equal(WorkflowInstanceStatus.Approved, instance.Status);
        Assert.Equal(3, instance.Logs.Count);
    }

    [Fact]
    public void DocumentSignature_AttachesToFormSubmission()
    {
        // Arrange
        var submission = FormSubmission.Create(
            _tenantId,
            Guid.NewGuid(),
            "consent_v1",
            1,
            Guid.NewGuid(),
            "{\"consent\": true}").Value;

        var docHash = "sha256-mock-hash-content";
        var signerId = Guid.NewGuid();
        var signature = new DocumentSignature(
            _tenantId,
            submission.Id,
            signerId,
            "data:image/png;base64,iVBORw0KGgoAAA...",
            docHash,
            "192.168.1.100",
            "Mozilla/5.0 Android");

        // Act
        submission.Submit(docHash);
        var attachResult = submission.AttachSignature(signature);

        // Assert
        Assert.True(attachResult.IsSuccess);
        Assert.NotNull(submission.Signature);
        Assert.Equal(signerId, submission.Signature.SignerPersonId);
        Assert.Equal(FormSubmissionStatus.Submitted, submission.Status);
        Assert.Equal(docHash, submission.DocumentHash);
    }
}
