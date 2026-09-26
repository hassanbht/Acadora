using System.Net;
using System.Text.Json;
using Acadora.Api.Registration;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>Phase 4 fixture with an active <c>registration_contract</c> template (v1) — every registration here needs a contract.</summary>
public sealed class Phase4ContractFixture : IAsyncLifetime
{
    public const string TermsV1 = "متن قرارداد ثبت‌نام — نسخه ۱: تعهدات آموزشی و مالی.";
    public const string TermsV2 = "متن قرارداد ثبت‌نام — نسخه ۲: بند جدید لغو و بازپرداخت.";
    public AcadoraApiTestFactory Factory { get; } = new();
    public Phase4Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;
    public Guid TemplateV1Id { get; private set; }

    public async Task InitializeAsync()
    {
        Api = new Phase3Api(Factory.CreateClient());
        Data = await Phase4Data.SeedAsync(Factory.Services);
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var template = FormTemplate.Create(Data.P3.TenantA, RegistrationWorkflow.ContractTemplateKey, "قرارداد ثبت‌نام", "Registration contract", TermsV1, requiresSignature: true).Value;
        db.FormTemplates.Add(template);
        await db.SaveChangesAsync();
        TemplateV1Id = template.Id;
    }

    public Task DisposeAsync() => Factory.DisposeAsync().AsTask();
    public AppDbContext Db(IServiceScope scope) => scope.ServiceProvider.GetRequiredService<AppDbContext>();
}

/// <summary>
/// Phase 4 (P5, prompt §67): contract generated from the active template version, linked to the registration, must be
/// signed before the registration becomes Approved (online payment is refused before signing; a counter payment is
/// recorded but approval waits), guarded lifecycle, historical text/version preserved when the template changes.
/// </summary>
public class Phase4ContractTests : IClassFixture<Phase4ContractFixture>
{
    private readonly Phase4ContractFixture _f;
    private Phase4Data D => _f.Data;
    private Phase3Data P3 => _f.Data.P3;
    private Phase3Api Api => _f.Api;
    private const string Signature = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk";

    public Phase4ContractTests(Phase4ContractFixture fixture) => _f = fixture;

    private async Task<Guid> NewStudentAsync(string last, Guid guardian)
    {
        using var scope = _f.Factory.Services.CreateScope();
        var db = _f.Db(scope);
        var p = Person.Create(P3.TenantA, "قرارداد", last, PersonType.Student, PhoneNumber.Create("0917" + Random.Shared.Next(1000000, 9999999)).Value,
            birthDateUtc: DateTime.UtcNow.AddYears(-12)).Value;
        var profile = StudentProfile.Create(P3.TenantA, p.Id, StudentStatus.Active).Value;
        profile.AssignHomeBranch(P3.BranchA);
        db.Persons.Add(p);
        db.StudentProfiles.Add(profile);
        db.GuardianStudentLinks.Add(GuardianStudentLink.Create(P3.TenantA, guardian, p.Id, "Mother"));
        await db.SaveChangesAsync();
        return p.Id;
    }

    [Fact]
    public async Task Contract_Generated_Linked_VersionStored_SignBeforeOnlinePayment_ThenApproved()
    {
        var student = await NewStudentAsync("آنلاین", P3.GuardianB);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        Assert.Equal("PendingSignature", Phase4Api.Str(reg, "contract", "status"));
        Assert.Equal(1, reg.GetProperty("contract").GetProperty("templateVersion").GetInt32());

        var contract = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}/contract", "p3_guardian_b"));
        Assert.Equal(id, Phase4Api.Id(contract, "registrationId"));
        Assert.Equal(Phase4ContractFixture.TermsV1, Phase4Api.Str(contract, "terms"));
        Assert.Equal(RegistrationWorkflow.ContractTemplateKey, Phase4Api.Str(contract, "templateKey"));

        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_b", Phase4Api.Id(reg, "invoice", "id")),
            HttpStatusCode.Conflict, "contract.signature_required");

        var signed = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_guardian_b", new { signatureBase64 = Signature }));
        Assert.Equal("Signed", Phase4Api.Str(signed, "contract", "status"));
        Assert.Equal(P3.GuardianB, Phase4Api.Id(signed, "contract", "signerPersonId"));

        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_b", Phase4Api.Id(reg, "invoice", "id")));
        var verify = await Phase3Api.JsonAsync(await Phase4Api.VerifyAsync(Api, "p3_guardian_b", Phase4Api.Str(init, "paymentCode")));
        Assert.Equal("Approved", Phase4Api.Str(verify, "registrationStatus"));
    }

    [Fact]
    public async Task CounterPaymentBeforeSignature_RecordedButApprovalWaits_SignatureCompletesApproval()
    {
        var student = await NewStudentAsync("حضوری", P3.GuardianB);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_recep_a", Phase3Api.Existing(student, D.ClassP4b)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        await Api.PayCounterAsync(Phase4Api.Id(reg, "invoice", "id"), Phase4Api.Long(reg, "pricing", "finalAmountRials"));
        var waiting = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{id}", "p3_recep_a"));
        Assert.Equal("PendingPayment", Phase4Api.Str(waiting, "status"));
        Assert.Equal("Paid", Phase4Api.Str(waiting, "invoice", "status"));
        Assert.Equal(JsonValueKind.Null, waiting.GetProperty("enrollment").ValueKind);
        Assert.Contains(waiting.GetProperty("history").EnumerateArray(), h =>
            (h.TryGetProperty("note", out var n) || h.TryGetProperty("Note", out n)) && n.GetString() == "awaiting_contract_signature");

        // In-person signature recorded by staff (signer = the guardian on the registration, or the student).
        var signed = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_recep_a", new { signatureBase64 = Signature }));
        Assert.Equal("Approved", Phase4Api.Str(signed, "registration", "status"));
        using var scope = _f.Factory.Services.CreateScope();
        Assert.Equal(1, await _f.Db(scope).Enrollments.CountAsync(e => e.StudentPersonId == student));
    }

    [Fact]
    public async Task SignedContract_IsImmutable_OtherFamily404_TeacherCannotSign()
    {
        var student = await NewStudentAsync("غیرقابل‌تغییر", P3.GuardianB);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        Assert.Equal(HttpStatusCode.NotFound, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_guardian_a", new { signatureBase64 = Signature })).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_teacher_a", new { signatureBase64 = Signature })).StatusCode);
        await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_guardian_b", new { signatureBase64 = Signature }));

        string seal;
        using (var scope = _f.Factory.Services.CreateScope())
            seal = (await _f.Db(scope).DigitalEnrollmentContracts.SingleAsync(c => c.RegistrationId == id)).Sha256IntegrityHash;
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/sign", "p3_guardian_b", new { signatureBase64 = Signature + "AAAA" }),
            HttpStatusCode.Conflict, "contract.not_signable");
        await Phase3Api.AssertErrorAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/decline", "p3_guardian_b", new { reason = "تغییر نظر" }),
            HttpStatusCode.Conflict, "contract.not_signable");
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var contract = await _f.Db(scope).DigitalEnrollmentContracts.SingleAsync(c => c.RegistrationId == id);
            Assert.Equal(seal, contract.Sha256IntegrityHash);
            Assert.Equal(ContractStatus.Signed, contract.Status);
        }
    }

    [Fact]
    public async Task DeclinedContract_BlocksPaymentAndApproval_CancelRegistration_CancelsContract()
    {
        var student = await NewStudentAsync("رد", P3.GuardianB);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(student, D.ClassP4)), HttpStatusCode.Created);
        var id = Phase4Api.Id(reg, "id");
        var declined = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/contract/decline", "p3_guardian_b", new { reason = "شرایط را نمی‌پذیرم" }));
        Assert.Equal("Declined", Phase4Api.Str(declined, "contract", "status"));
        await Phase3Api.AssertErrorAsync(await Phase4Api.InitiateAsync(Api, "p3_guardian_b", Phase4Api.Id(reg, "invoice", "id")), HttpStatusCode.Conflict, "contract.signature_required");
        await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{id}/cancel", "p3_guardian_b", new { reason = "انصراف" }));
        using var scope = _f.Factory.Services.CreateScope();
        Assert.Equal(ContractStatus.Cancelled, (await _f.Db(scope).DigitalEnrollmentContracts.SingleAsync(c => c.RegistrationId == id)).Status);
    }

    [Fact]
    public async Task TemplateUpdate_DoesNotRewriteHistoricalContract_NewRegistrationUsesNewVersion()
    {
        var first = await NewStudentAsync("نسخه۱", P3.GuardianB);
        var reg1 = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(first, D.ClassP4)), HttpStatusCode.Created);
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = _f.Db(scope);
            var v1 = await db.FormTemplates.SingleAsync(t => t.Id == _f.TemplateV1Id);
            var v2 = v1.CreateNewVersion("قرارداد ثبت‌نام", Phase4ContractFixture.TermsV2);
            v1.Deactivate();
            db.FormTemplates.Add(v2);
            await db.SaveChangesAsync();
        }
        try
        {
            var old = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg1, "id")}/contract", "p3_guardian_b"));
            Assert.Equal(Phase4ContractFixture.TermsV1, Phase4Api.Str(old, "terms"));
            Assert.Equal(1, old.GetProperty("templateVersion").GetInt32());

            var second = await NewStudentAsync("نسخه۲", P3.GuardianB);
            var reg2 = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(second, D.ClassP4b)), HttpStatusCode.Created);
            var fresh = await Phase3Api.JsonAsync(await Api.GetAsync($"/api/v1/registrations/{Phase4Api.Id(reg2, "id")}/contract", "p3_guardian_b"));
            Assert.Equal(Phase4ContractFixture.TermsV2, Phase4Api.Str(fresh, "terms"));
            Assert.Equal(2, fresh.GetProperty("templateVersion").GetInt32());
        }
        finally
        {
            // Restore v1 as the only active version for the other tests of this class.
            using var scope = _f.Factory.Services.CreateScope();
            var db = _f.Db(scope);
            foreach (var t in await db.FormTemplates.Where(t => t.Key == RegistrationWorkflow.ContractTemplateKey && t.Version > 1).ToListAsync()) t.Deactivate();
            var v1 = await db.FormTemplates.SingleAsync(t => t.Id == _f.TemplateV1Id);
            db.Entry(v1).Property(nameof(FormTemplate.IsActive)).CurrentValue = true;
            await db.SaveChangesAsync();
        }
    }

    [Fact]
    public async Task FreeRegistration_WaitsForSignature_ThenApproved()
    {
        var student = await NewStudentAsync("رایگان", P3.GuardianB);
        var reg = await Phase3Api.JsonAsync(await Api.RegisterAsync("p3_guardian_b", Phase3Api.Existing(student, D.ClassP4Free)), HttpStatusCode.Created);
        Assert.Equal("PendingPayment", Phase4Api.Str(reg, "status"));
        Assert.Equal("NotRequired", Phase4Api.Str(reg, "paymentState"));
        var signed = await Phase3Api.JsonAsync(await Api.SendAsync(HttpMethod.Post, $"/api/v1/registrations/{Phase4Api.Id(reg, "id")}/contract/sign", "p3_guardian_b",
            new { signatureBase64 = Signature }));
        Assert.Equal("Approved", Phase4Api.Str(signed, "registration", "status"));
    }
}
