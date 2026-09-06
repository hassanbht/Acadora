using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Api.Endpoints;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Validation;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Acadora.Api.Tests;

public class ComprehensiveApiParityTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public ComprehensiveApiParityTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        loginRes.EnsureSuccessStatusCode();
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    [Fact]
    public async Task BankCardSettings_CanGetAndPut_Successfully()
    {
        var token = await GetAdminTokenAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var putPayload = new UpdateBankCardRequestDto(
            InstitutionTitle: "آکادمی تخصصی هنر و انیمیشن",
            BankName: "بانک ملت",
            CardNumber: "6104337712345678",
            AccountHolderName: "آموزشگاه هنر پویا",
            ShabaNumber: "IR120120000000001234567890",
            AccountNumber: "123456789",
            AcademicYear: "۱۴۰۴ - ۱۴۰۵",
            DepositNote: "لطفاً پس از واریز، فیش را در اپلیکیشن الصاق فرمایید",
            IsEnabled: true
        );

        var putRes = await _client.PutAsJsonAsync("/api/v1/finance/settings/bank-card", putPayload);
        Assert.Equal(HttpStatusCode.OK, putRes.StatusCode);

        var getRes = await _client.GetAsync("/api/v1/finance/settings/bank-card");
        Assert.Equal(HttpStatusCode.OK, getRes.StatusCode);
        var json = await getRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("بانک ملت", json.GetProperty("bankName").GetString());
        Assert.Equal("6104337712345678", json.GetProperty("cardNumber").GetString());
        Assert.True(json.GetProperty("isEnabled").GetBoolean());
    }

    [Fact]
    public async Task Coupons_CanCreateAndValidate_Successfully()
    {
        var token = await GetAdminTokenAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var couponCode = "NOROOZ" + Guid.NewGuid().ToString("N")[..4].ToUpperInvariant();
        var createPayload = new CreateCouponRequestDto(
            Code: couponCode,
            Title: "تخفیف نوروزی",
            DiscountType: "Percentage",
            Value: 20,
            MaxDiscountTomans: 200000,
            MinTuitionTomans: 500000,
            ValidUntilUtc: DateTime.UtcNow.AddMonths(1),
            MaxUsages: 50,
            Description: "۲۰ درصد تخفیف تا سقف ۲۰۰ هزار تومان"
        );

        var createRes = await _client.PostAsJsonAsync("/api/v1/finance/coupons", createPayload);
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        // Validate coupon on 800,000 Tomans
        var valPayload = new ValidateCouponRequestDto(
            Code: couponCode,
            TuitionAmountTomans: 800000
        );

        var valRes = await _client.PostAsJsonAsync("/api/v1/finance/coupons/validate", valPayload);
        Assert.Equal(HttpStatusCode.OK, valRes.StatusCode);
        var valJson = await valRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(valJson.GetProperty("isValid").GetBoolean());
        // 20% of 800,000 is 160,000
        Assert.Equal(160000, valJson.GetProperty("discountTomans").GetInt64());
        Assert.Equal(640000, valJson.GetProperty("payableTomans").GetInt64());
    }

    [Fact]
    public async Task Certificates_CanIssueAndPubliclyVerify_Successfully()
    {
        var token = await GetAdminTokenAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var certCode = "CERT-" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
        var issuePayload = new IssueCertificateDto(
            StudentPersonId: Guid.NewGuid(),
            StudentFullName: "سارا محمدی",
            CourseId: Guid.NewGuid(),
            CourseTitle: "مبانی انیمیشن دوبعدی",
            FinalGrade: "عالی",
            ScorePercent: 98.5,
            TeacherFullName: "استاد رضایی",
            CustomCode: certCode
        );

        var issueRes = await _client.PostAsJsonAsync("/api/v1/certificates", issuePayload);
        Assert.Equal(HttpStatusCode.Created, issueRes.StatusCode);

        // Anonymous public verification
        using var anonClient = _factory.CreateClient();
        var verifyRes = await anonClient.GetAsync($"/api/v1/certificates/verify/{certCode}");
        Assert.Equal(HttpStatusCode.OK, verifyRes.StatusCode);
        var verifyJson = await verifyRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(verifyJson.GetProperty("isValid").GetBoolean());
        Assert.Equal("سارا محمدی", verifyJson.GetProperty("studentFullName").GetString());
        Assert.Equal("مبانی انیمیشن دوبعدی", verifyJson.GetProperty("courseTitle").GetString());
    }

    [Fact]
    public async Task PosReconciliation_DailyAndSettle_WorkCorrectly()
    {
        var token = await GetAdminTokenAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var getRes = await _client.GetAsync("/api/v1/finance/reconciliation/daily");
        Assert.Equal(HttpStatusCode.OK, getRes.StatusCode);

        var settlePayload = new SettleDailyPosRequestDto(
            TerminalId: "POS-TEP-8841",
            ActualPosSlipAmountTomans: 12400000,
            ActualCashCountTomans: 2400000,
            Notes: "شیفت عصر بسته شد",
            SupervisorName: "منشی پذیرش"
        );

        var settleRes = await _client.PostAsJsonAsync("/api/v1/finance/reconciliation/settle", settlePayload);
        Assert.Equal(HttpStatusCode.OK, settleRes.StatusCode);
        var settleJson = await settleRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(settleJson.GetProperty("isSettled").GetBoolean());
        Assert.Equal(0, settleJson.GetProperty("discrepancyTomans").GetInt64());
    }

    [Fact]
    public async Task EventTypes_CanFetchAndCreateCustom()
    {
        var token = await GetAdminTokenAsync();
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var listRes = await _client.GetAsync("/api/v1/academic/event-types");
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        var listJson = await listRes.Content.ReadFromJsonAsync<List<JsonElement>>();
        Assert.NotEmpty(listJson!);

        var createPayload = new CreateCustomEventTypeDto(
            Name: "ژوژمان پایان‌ترم",
            Code: "jaujman",
            Description: "ارزیابی حضوری پروژه‌های پایان دوره",
            ColorHex: "#4F46E5",
            IconName: "palette"
        );

        var createRes = await _client.PostAsJsonAsync("/api/v1/academic/event-types", createPayload);
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);
    }
}
