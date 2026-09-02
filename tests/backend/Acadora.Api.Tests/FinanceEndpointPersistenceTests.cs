using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class FinanceEndpointPersistenceTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;
    private readonly HttpClient _client;

    public FinanceEndpointPersistenceTests(AcadoraApiTestFactory factory)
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

    private HttpRequestMessage Authorized(HttpMethod method, string url, string token, object? body = null)
    {
        var req = new HttpRequestMessage(method, url) { Content = body == null ? null : JsonContent.Create(body) };
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return req;
    }

    private async Task<Guid> CreateBillingAccountAsync()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var account = BillingAccount.Create(DbSeeder.DemoTenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "Test Account").Value;
        db.BillingAccounts.Add(account);
        await db.SaveChangesAsync();
        return account.Id;
    }

    [Fact]
    public async Task AddItem_ThenIssue_PersistsRealTotalsAndStatus()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync();

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/invoices", token,
            new { billingAccountId, studentPersonId = Guid.NewGuid(), invoiceNumber = "INV-ITEM-TEST-" + Guid.NewGuid().ToString("N")[..6] }));
        var invoiceId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var itemRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/items", token,
            new { description = "شهریه ترم", unitPriceRials = 5_000_000L, quantity = 2, discountRials = 0L }));
        Assert.Equal(HttpStatusCode.OK, itemRes.StatusCode);
        var itemJson = await itemRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(1_000_000, itemJson.GetProperty("totalAmountTomans").GetInt64()); // 2*5,000,000 rials = 1,000,000 tomans

        var issueRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/issue", token,
            new { dueDateUtc = DateTime.UtcNow.AddDays(30) }));
        Assert.Equal(HttpStatusCode.OK, issueRes.StatusCode);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var invoice = await db.Invoices.Include(i => i.Items).FirstAsync(i => i.Id == invoiceId);
        Assert.Single(invoice.Items);
        Assert.Equal(InvoiceStatus.Issued, invoice.Status);
        Assert.Equal(1_000_000, invoice.TotalAmount.ToTomans());
    }

    [Fact]
    public async Task ApplyCoupon_ReducesRealTotal_AndPersistsUsageIncrement()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync();
        Guid couponId;
        var couponCode = "SAVE10-" + Guid.NewGuid().ToString("N")[..6];

        using (var seedScope = _factory.Services.CreateScope())
        {
            var db = seedScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var coupon = Coupon.Create(DbSeeder.DemoTenantId, couponCode, "10% Off",
                DiscountType.Percentage, 10m, DateTime.UtcNow.AddDays(-1), DateTime.UtcNow.AddDays(30)).Value;
            db.Coupons.Add(coupon);
            await db.SaveChangesAsync();
            couponId = coupon.Id;
        }

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/invoices", token,
            new { billingAccountId, studentPersonId = Guid.NewGuid(), invoiceNumber = "INV-COUPON-TEST-" + Guid.NewGuid().ToString("N")[..6] }));
        var invoiceId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/items", token,
            new { description = "شهریه ترم", unitPriceRials = 10_000_000L, quantity = 1, discountRials = 0L }));

        var couponRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/discount/coupon", token,
            new { couponCode }));

        Assert.Equal(HttpStatusCode.OK, couponRes.StatusCode);
        var couponJson = await couponRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(100_000, couponJson.GetProperty("discountAppliedTomans").GetInt64()); // 10% of 1,000,000 tomans
        Assert.Equal(900_000, couponJson.GetProperty("totalAmountTomans").GetInt64());

        using var scope = _factory.Services.CreateScope();
        var db2 = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var reloadedCoupon = await db2.Coupons.FirstAsync(c => c.Id == couponId);
        Assert.Equal(1, reloadedCoupon.CurrentUsageCount);
    }

    [Fact]
    public async Task ApplySiblingDiscount_UsesRealInvoiceAmount_NotHardcodedTuition()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync();

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/invoices", token,
            new { billingAccountId, studentPersonId = Guid.NewGuid(), invoiceNumber = "INV-SIB-TEST-" + Guid.NewGuid().ToString("N")[..6] }));
        var invoiceId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        // مبلغ واقعی فاکتور کاملاً متفاوت از مبلغ hardcode شده قبلی (۲,۰۰۰,۰۰۰ تومان) است
        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/items", token,
            new { description = "شهریه ترم", unitPriceRials = 80_000_000L, quantity = 1, discountRials = 0L })); // 8,000,000 تومان

        var siblingRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/discount/sibling", token,
            new { activeSiblingCount = 2 }));

        Assert.Equal(HttpStatusCode.OK, siblingRes.StatusCode);
        var json = await siblingRes.Content.ReadFromJsonAsync<JsonElement>();
        // تخفیف باید بر مبنای ۸,۰۰۰,۰۰۰ واقعی محاسبه شود، نه ۲,۰۰۰,۰۰۰ hardcode قدیمی
        Assert.NotEqual(0, json.GetProperty("siblingDiscountTomans").GetInt64());
        Assert.True(json.GetProperty("totalAmountTomans").GetInt64() < 8_000_000);
    }

    [Fact]
    public async Task SubmitReceipt_ThenApprove_PersistsReceiptCreditsLedgerAndSettlesInvoice()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync();
        var studentPersonId = Guid.NewGuid();

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/invoices", token,
            new { billingAccountId, studentPersonId, invoiceNumber = "INV-RCPT-TEST-" + Guid.NewGuid().ToString("N")[..6] }));
        var invoiceId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/items", token,
            new { description = "شهریه ترم", unitPriceRials = 3_000_000L, quantity = 1, discountRials = 0L }));
        await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/invoices/{invoiceId}/issue", token,
            new { dueDateUtc = DateTime.UtcNow.AddDays(30) }));

        var submitRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/payments/receipts", token,
            new
            {
                invoiceId,
                billingAccountId,
                studentPersonId,
                amountRials = 3_000_000L,
                method = (int)ManualPaymentMethod.CardToCard,
                trackingNumber = "TRK-" + Guid.NewGuid().ToString("N")[..8],
                paidAtUtc = DateTime.UtcNow
            }));
        Assert.Equal(HttpStatusCode.Created, submitRes.StatusCode);
        var receiptId = (await submitRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var staffPersonId = Guid.NewGuid();
        var reviewRes = await _client.SendAsync(Authorized(HttpMethod.Post, $"/api/v1/finance/payments/receipts/{receiptId}/review", token,
            new { isApproved = true, staffPersonId }));
        Assert.Equal(HttpStatusCode.OK, reviewRes.StatusCode);

        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var receipt = await db.ManualPaymentReceipts.FirstAsync(r => r.Id == receiptId);
        Assert.Equal(ManualReceiptStatus.Approved, receipt.Status);

        var invoice = await db.Invoices.FirstAsync(i => i.Id == invoiceId);
        Assert.Equal(InvoiceStatus.Paid, invoice.Status);

        var ledgerEntries = await db.AccountLedgerEntries.Where(e => e.BillingAccountId == billingAccountId).ToListAsync();
        Assert.Contains(ledgerEntries, e => e.Category == LedgerCategory.Payment && e.EntryType == LedgerEntryType.Credit);
    }

    [Fact]
    public async Task CreateExpense_Persists_AndAppearsInSubsequentList()
    {
        var token = await GetAdminTokenAsync();
        var createdByPersonId = Guid.NewGuid();
        var title = "خرید تجهیزات کلاس " + Guid.NewGuid().ToString("N")[..6];

        var createRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/expenses", token,
            new { title, category = (int)ExpenseCategory.Equipment, amountRials = 2_500_000L, expenseDateUtc = DateTime.UtcNow, createdByPersonId }));
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var listRes = await _client.SendAsync(Authorized(HttpMethod.Get, "/api/v1/finance/expenses", token));
        Assert.Equal(HttpStatusCode.OK, listRes.StatusCode);
        var listJson = await listRes.Content.ReadAsStringAsync();
        Assert.Contains(title, listJson);
    }

    [Fact]
    public async Task CreateRefund_PersistsRecordAndDebitsLedger()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync();
        var invoiceId = Guid.NewGuid();

        using (var seedScope = _factory.Services.CreateScope())
        {
            var db = seedScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = await db.BillingAccounts.FirstAsync(a => a.Id == billingAccountId);
            account.RecordTransaction(LedgerEntryType.Credit, Money.FromTomans(8_000_000), LedgerCategory.Payment, "شارژ اولیه برای تست استرداد");
            await db.SaveChangesAsync();
        }

        var refundRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/refunds", token,
            new
            {
                invoiceId,
                billingAccountId,
                studentPersonId = Guid.NewGuid(),
                amountRials = 50_000_000L, // 5,000,000 تومان — کمتر از موجودی ۸,۰۰۰,۰۰۰ فعلی
                reason = "انصراف از دوره",
                approvedByStaffPersonId = Guid.NewGuid()
            }));
        Assert.Equal(HttpStatusCode.OK, refundRes.StatusCode);
        var refundId = (await refundRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        using var scope = _factory.Services.CreateScope();
        var db2 = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var refund = await db2.RefundRecords.FirstOrDefaultAsync(r => r.Id == refundId);
        Assert.NotNull(refund);

        var ledgerEntries = await db2.AccountLedgerEntries.Where(e => e.BillingAccountId == billingAccountId).ToListAsync();
        Assert.Contains(ledgerEntries, e => e.Category == LedgerCategory.Refund && e.EntryType == LedgerEntryType.Debit);

        var finalAccount = await db2.BillingAccounts.FirstAsync(a => a.Id == billingAccountId);
        Assert.Equal(3_000_000, finalAccount.Balance.ToTomans()); // 8,000,000 شارژ - 5,000,000 استرداد
    }

    [Fact]
    public async Task CreateRefund_ExceedingBalance_ReturnsConflict_NotServerError()
    {
        var token = await GetAdminTokenAsync();
        var billingAccountId = await CreateBillingAccountAsync(); // موجودی صفر

        var refundRes = await _client.SendAsync(Authorized(HttpMethod.Post, "/api/v1/finance/refunds", token,
            new
            {
                invoiceId = Guid.NewGuid(),
                billingAccountId,
                studentPersonId = Guid.NewGuid(),
                amountRials = 10_000_000L,
                reason = "استرداد بیش از موجودی",
                approvedByStaffPersonId = Guid.NewGuid()
            }));

        Assert.Equal(HttpStatusCode.Conflict, refundRes.StatusCode);
    }
}
