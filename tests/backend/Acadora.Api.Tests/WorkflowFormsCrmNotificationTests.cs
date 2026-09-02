using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Finance = Acadora.Modules.Finance.Domain;

namespace Acadora.Api.Tests;

public class WorkflowFormsCrmNotificationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public WorkflowFormsCrmNotificationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token, object? body = null) => new(method, url)
    {
        Content = body == null ? null : JsonContent.Create(body),
        Headers = { Authorization = new AuthenticationHeaderValue("Bearer", token) }
    };

    [Fact]
    public async Task CreateFormTemplate_WithFields_PersistsFieldsAcrossFreshDbContextScope()
    {
        var token = await GetAdminTokenAsync();
        var key = "form-test-" + Guid.NewGuid().ToString("N")[..6];

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/forms/templates", token, new
        {
            key,
            titleFa = "فرم تست",
            titleEn = "Test Form",
            fields = new[]
            {
                new { key = "reason", labelFa = "دلیل", labelEn = "Reason", fieldType = (int)FormFieldType.Text, isRequired = true }
            }
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
        var templateId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var template = await db.FormTemplates.FirstOrDefaultAsync(t => t.Id == templateId);
        Assert.NotNull(template);
        // اصلاح بحرانی: Fields قبلاً Ignore بود — این‌جا واقعاً بعد از reload چک می‌کنیم که JSON درست ذخیره/بازیابی شده
        Assert.Single(template!.Fields);
        Assert.Equal("reason", template.Fields.First().Key);
    }

    [Fact]
    public async Task SubmitForm_WithWorkflowLinkedTemplate_AutoStartsInstance_AndTransitionMovesToNextStep()
    {
        var token = await GetAdminTokenAsync();
        var workflowKey = "wf-test-" + Guid.NewGuid().ToString("N")[..6];
        var formKey = "form-wf-" + Guid.NewGuid().ToString("N")[..6];

        var workflowRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/workflows", token, new
        {
            key = workflowKey,
            title = "گردش کار تست",
            steps = new[]
            {
                new { stepOrder = 1, stepKey = "review", title = "بررسی", roleRequired = "Receptionist", slaHours = 12 },
                new { stepOrder = 2, stepKey = "approve", title = "تأیید نهایی", roleRequired = "Manager", slaHours = 24 }
            }
        }));
        Assert.Equal(HttpStatusCode.Created, workflowRes.StatusCode);

        var templateRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/forms/templates", token, new
        {
            key = formKey,
            titleFa = "فرم انصراف",
            titleEn = "Withdrawal Form",
            workflowKey
        }));
        var templateId = (await templateRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var submitRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/forms/submissions", token, new
        {
            formTemplateId = templateId,
            templateKey = formKey,
            templateVersion = 1,
            submitterPersonId = Guid.NewGuid(),
            answers = new Dictionary<string, string> { ["reason"] = "تست" }
        }));
        Assert.Equal(HttpStatusCode.Created, submitRes.StatusCode);
        var submissionId = (await submitRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        // اصلاح بحرانی: قبلاً هیچ WorkflowInstance واقعی ساخته نمی‌شد — این‌جا چک می‌کنیم که واقعاً در inbox نقش اول ظاهر شود
        var inboxRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/workflows/inbox/Receptionist", token));
        Assert.Equal(HttpStatusCode.OK, inboxRes.StatusCode);
        var inbox = await inboxRes.Content.ReadFromJsonAsync<JsonElement>();
        var instanceEntry = inbox.EnumerateArray().FirstOrDefault(i => i.GetProperty("referenceId").GetGuid() == submissionId);
        Assert.True(instanceEntry.ValueKind != JsonValueKind.Undefined, "نمونه گردش کار در inbox نقش Receptionist یافت نشد");
        var instanceId = instanceEntry.GetProperty("instanceId").GetGuid();

        var transitionRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/workflows/instances/{instanceId}/transition", token, new
        {
            actionTaken = "Approve",
            actorPersonId = Guid.NewGuid(),
            nextRoleRequired = "Manager",
            isFinalStep = false
        }));
        Assert.Equal(HttpStatusCode.OK, transitionRes.StatusCode);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var instance = await db.WorkflowInstances.Include(i => i.Logs).FirstAsync(i => i.Id == instanceId);
        Assert.Equal(2, instance.CurrentStepOrder);
        Assert.Equal("Manager", instance.CurrentRoleRequired);
        Assert.Single(instance.Logs);
    }

    [Fact]
    public async Task SignFormSubmission_UsesRealDocumentHash_NotMockString()
    {
        var token = await GetAdminTokenAsync();
        var formKey = "form-sign-" + Guid.NewGuid().ToString("N")[..6];

        var templateRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/forms/templates", token, new
        {
            key = formKey,
            titleFa = "فرم امضا",
            titleEn = "Sign Form"
        }));
        var templateId = (await templateRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var submitRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/forms/submissions", token, new
        {
            formTemplateId = templateId,
            templateKey = formKey,
            templateVersion = 1,
            submitterPersonId = Guid.NewGuid(),
            answers = new Dictionary<string, string>()
        }));
        var submitBody = await submitRes.Content.ReadFromJsonAsync<JsonElement>();
        var submissionId = submitBody.GetProperty("id").GetGuid();
        var realHash = submitBody.GetProperty("documentHash").GetString();

        var signRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/forms/submissions/{submissionId}/sign", token, new
        {
            signerPersonId = Guid.NewGuid(),
            signatureImageBase64 = "ZmFrZS1pbWFnZS1kYXRh"
        }));
        Assert.Equal(HttpStatusCode.OK, signRes.StatusCode);
        var signBody = await signRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(realHash, signBody.GetProperty("documentHash").GetString());
        Assert.NotEqual("sha256-mock-hash", signBody.GetProperty("documentHash").GetString());

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var signature = await db.DocumentSignatures.FirstOrDefaultAsync(s => s.SubmissionId == submissionId);
        Assert.NotNull(signature);
    }

    [Fact]
    public async Task CreateLead_AddActivity_ThenConvert_PersistsRealPersonAndStudentProfile()
    {
        var token = await GetAdminTokenAsync();

        var leadRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/crm/leads", token, new
        {
            fullName = "سارا محمدی",
            mobile = "09121230011",
            source = (int)LeadSource.Instagram
        }));
        Assert.Equal(HttpStatusCode.Created, leadRes.StatusCode);
        var leadId = (await leadRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var activityRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/crm/leads/{leadId}/activities", token, new
        {
            activityType = (int)LeadActivityType.PhoneCall,
            notes = "تماس اولیه",
            performedByStaffPersonId = Guid.NewGuid()
        }));
        Assert.Equal(HttpStatusCode.OK, activityRes.StatusCode);

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            // اصلاح بحرانی: Activities قبلاً Ignore بود — این‌جا واقعاً بعد از reload چک می‌کنیم
            var lead = await db.Leads.Include(l => l.Activities).FirstAsync(l => l.Id == leadId);
            Assert.Single(lead.Activities);
        }

        var convertRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/crm/leads/{leadId}/convert", token, new
        {
            nationalId = "0499370899"
        }));
        Assert.Equal(HttpStatusCode.OK, convertRes.StatusCode);
        var convertBody = await convertRes.Content.ReadFromJsonAsync<JsonElement>();
        var personId = convertBody.GetProperty("personId").GetGuid();
        var studentId = convertBody.GetProperty("studentId").GetGuid();

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        // اصلاح بحرانی: قبلاً id/dto نادیده گرفته می‌شد و یک لید هاردکد تبدیل می‌شد؛ Person واقعی هم هرگز ذخیره نمی‌شد
        var person = await readDb.Persons.FirstOrDefaultAsync(p => p.Id == personId);
        Assert.NotNull(person);
        Assert.Equal("سارا", person!.FirstName);
        var studentProfile = await readDb.StudentProfiles.FirstOrDefaultAsync(s => s.Id == studentId);
        Assert.NotNull(studentProfile);
        Assert.Equal(personId, studentProfile!.PersonId);
    }

    [Fact]
    public async Task GenerateReferralCode_ThenApply_CreditsRealBillingAccountLedger()
    {
        var token = await GetAdminTokenAsync();
        Guid billingAccountId;

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = Finance.BillingAccount.Create(DbSeeder.DemoTenantId, Finance.BillingAccountOwnerType.Family, Guid.NewGuid(), "حساب خانواده تست معرف").Value;
            db.BillingAccounts.Add(account);
            await db.SaveChangesAsync();
            billingAccountId = account.Id;
        }

        var customCode = "REFTEST" + Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();
        var generateRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/referrals/generate", token, new
        {
            ownerPersonId = Guid.NewGuid(),
            customCode,
            discountPercentage = 10m,
            referrerRewardRials = 2_000_000L
        }));
        Assert.Equal(HttpStatusCode.Created, generateRes.StatusCode);

        var applyRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/referrals/apply", token, new
        {
            referralCode = customCode,
            newStudentPersonId = Guid.NewGuid(),
            tuitionAmountRials = 50_000_000L,
            referrerBillingAccountId = billingAccountId
        }));
        Assert.Equal(HttpStatusCode.OK, applyRes.StatusCode);

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var account2 = await readDb.BillingAccounts.Include(a => a.LedgerEntries).FirstAsync(a => a.Id == billingAccountId);
        // اصلاح بحرانی: قبلاً کد و حساب کاملاً جعلی (Guid.NewGuid()) بودند و هیچ‌چیز واقعی ذخیره نمی‌شد
        Assert.Single(account2.LedgerEntries);
        Assert.True(account2.Balance.Rials > 0);
    }

    [Fact]
    public async Task CreateAutomationRule_ThenEvaluate_UsesRealStoredRule_NotFabricatedOne()
    {
        var token = await GetAdminTokenAsync();
        var eventName = "student.enrolled." + Guid.NewGuid().ToString("N")[..6];
        var ruleName = "خوش‌آمدگویی تست";

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/automation/rules", token, new
        {
            ruleName,
            triggerEvent = eventName,
            actionType = (int)AutomationActionType.SendSms,
            actionConfigJson = "{\"template\":\"welcome_student\"}"
        }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var evaluateRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/automation/evaluate", token, new
        {
            eventName,
            payload = new Dictionary<string, object>()
        }));
        Assert.Equal(HttpStatusCode.OK, evaluateRes.StatusCode);
        var evalBody = await evaluateRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(evalBody.GetProperty("isSuccess").GetBoolean());

        // رویداد بی‌ربط نباید هیچ قانونی را match کند (قبلاً همیشه یک قانون جعلی می‌ساخت و موفق برمی‌گشت)
        var mismatchRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/automation/evaluate", token, new
        {
            eventName = "no.such.event." + Guid.NewGuid(),
            payload = new Dictionary<string, object>()
        }));
        Assert.Equal(HttpStatusCode.NotFound, mismatchRes.StatusCode);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.True(await db.AutomationRules.AnyAsync(r => r.TriggerEvent == eventName));
        Assert.True(await db.AutomationExecutionLogs.AnyAsync(l => l.TriggerEvent == eventName));
    }

    [Fact]
    public async Task SendNotification_PersistsMessage_AndDebitsRealSmsWallet()
    {
        var token = await GetAdminTokenAsync();
        var templateKey = "welcome-" + Guid.NewGuid().ToString("N")[..6];

        var chargeRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/notifications/wallet/charge", token, new
        {
            amountRials = 5_000_000L
        }));
        Assert.Equal(HttpStatusCode.OK, chargeRes.StatusCode);
        var balanceAfterCharge = (await chargeRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("newBalanceTomans").GetInt64();

        var templateRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/notifications/templates", token, new
        {
            key = templateKey,
            titleFa = "خوش‌آمدگویی",
            titleEn = "Welcome",
            bodyTemplateFa = "سلام {Name}، خوش آمدید",
            preferredChannel = (int)NotificationChannel.Sms
        }));
        Assert.Equal(HttpStatusCode.Created, templateRes.StatusCode);

        var sendRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/notifications/send-via-template", token, new
        {
            recipientPersonId = Guid.NewGuid(),
            recipientPhone = "09121230022",
            templateKey,
            parameters = new Dictionary<string, string> { ["Name"] = "آرین" }
        }));
        Assert.Equal(HttpStatusCode.OK, sendRes.StatusCode);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        // اصلاح بحرانی: قبلاً هر بار کیف پول تازه با موجودی هاردکد ۱۰۰,۰۰۰ تومان ساخته می‌شد و هیچ پیامی ذخیره نمی‌شد
        var wallet = await db.TenantSmsWallets.Include(w => w.Transactions).FirstAsync(w => w.TenantId == DbSeeder.DemoTenantId);
        Assert.True(wallet.Balance.ToTomans() < balanceAfterCharge, "کسر واقعی از کیف پول پیامک انجام نشده است");
        Assert.True(wallet.Transactions.Count >= 2); // شارژ + کسر پیامک
        Assert.True(await db.NotificationMessages.AnyAsync(m => m.TemplateKey == templateKey));
    }
}
