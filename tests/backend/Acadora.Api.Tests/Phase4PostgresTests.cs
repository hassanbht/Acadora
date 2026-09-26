using System.Net;
using System.Text.Json;
using Acadora.Api.Registration;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

/// <summary>Phase 4 data on real PostgreSQL 16 with the restricted (NOBYPASSRLS) application role.</summary>
public sealed class Phase4PostgresFixture : IAsyncLifetime
{
    public AcadoraRestrictedRoleApiTestFactory Factory { get; } = new();
    public Phase4Data Data { get; private set; } = null!;
    public Phase3Api Api { get; private set; } = null!;

    public async Task InitializeAsync()
    {
        await ((IAsyncLifetime)Factory).InitializeAsync();
        Data = await Phase4Data.SeedAsync(Factory.Services);
        Api = new Phase3Api(Factory.CreateClient());
    }

    public async Task DisposeAsync()
    {
        await ((IAsyncLifetime)Factory).DisposeAsync();
        await Factory.DisposeAsync();
    }
}

/// <summary>
/// Phase 4 concurrency/atomicity on PostgreSQL (row locks + unique indexes + RLS): student numbers, refunds, payment
/// settlement and the tenant-scoped waitlist job.
/// </summary>
public class Phase4PostgresTests : IClassFixture<Phase4PostgresFixture>
{
    private readonly Phase4PostgresFixture _f;
    public Phase4PostgresTests(Phase4PostgresFixture fixture) => _f = fixture;

    [Fact]
    public async Task StudentNumber_ConcurrentCreations_NoDuplicates()
    {
        await _f.Api.TokenAsync("p3_recep_a");
        var results = await Task.WhenAll(Enumerable.Range(0, 6).Select(i => _f.Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "هم‌زمان", lastName = "شماره" + i, birthDateUtc = DateTime.UtcNow.AddYears(-22) },
            classGroupId = _f.Data.ClassP4, paymentPlan = "Full"
        })));
        var numbers = new List<string>();
        foreach (var res in results)
            numbers.Add(Phase4Api.Str(await Phase3Api.JsonAsync(res, HttpStatusCode.Created), "student", "studentNumber"));
        Assert.Equal(6, numbers.Distinct().Count());
        Assert.All(numbers, n => Assert.Matches(@"^S-\d{6}$", n));
    }

    private async Task<(Guid InvoiceId, long Final)> PaidRegistrationAsync(string last)
    {
        var reg = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "استرداد", lastName = last, birthDateUtc = DateTime.UtcNow.AddYears(-22) },
            classGroupId = _f.Data.ClassP4, paymentPlan = "Full"
        }), HttpStatusCode.Created);
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        var final = Phase4Api.Long(reg, "pricing", "finalAmountRials");
        await _f.Api.PayCounterAsync(invoiceId, final);
        return (invoiceId, final);
    }

    [Fact]
    public async Task Refund_TwoConcurrentRefundsBeyondTotal_ExactlyOneWins()
    {
        var (invoiceId, final) = await PaidRegistrationAsync("هم‌زمان۱");
        await _f.Api.TokenAsync("p4_accountant");
        var amount = final * 6 / 10;
        var results = await Task.WhenAll(
            Phase4Api.RefundAsync(_f.Api, "p4_accountant", new { invoiceId, amountRials = amount, reason = "هم‌زمان الف" }),
            Phase4Api.RefundAsync(_f.Api, "p4_accountant", new { invoiceId, amountRials = amount, reason = "هم‌زمان ب" }));
        Assert.Equal(1, results.Count(r => r.StatusCode == HttpStatusCode.OK));
        await Phase3Api.AssertErrorAsync(results.Single(r => r.StatusCode != HttpStatusCode.OK), HttpStatusCode.Conflict, "refund.limit_exceeded");

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var invoice = await db.Invoices.SingleAsync(i => i.Id == invoiceId);
        Assert.Equal(amount, invoice.RefundedAmount.Rials);
        Assert.Equal(final - amount, invoice.PaidAmount.Rials);
        Assert.Equal(1, await db.RefundRecords.CountAsync(r => r.InvoiceId == invoiceId));
        Assert.Equal(1, await db.AccountLedgerEntries.CountAsync(e => e.BillingAccountId == invoice.BillingAccountId && e.Category == LedgerCategory.Refund));
    }

    [Fact]
    public async Task Refund_SameKeyConcurrently_OneLogicalRefund()
    {
        var (invoiceId, final) = await PaidRegistrationAsync("هم‌زمان۲");
        await _f.Api.TokenAsync("p4_accountant");
        var key = "pg-refund-" + Guid.NewGuid();
        var body = new { invoiceId, amountRials = final / 4, reason = "کلید یکسان" };
        var results = await Task.WhenAll(Phase4Api.RefundAsync(_f.Api, "p4_accountant", body, key), Phase4Api.RefundAsync(_f.Api, "p4_accountant", body, key));
        var ids = new List<Guid>();
        foreach (var res in results) ids.Add(Phase4Api.Id(await Phase3Api.JsonAsync(res), "id"));
        Assert.Single(ids.Distinct());
        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(final / 4, (await db.Invoices.SingleAsync(i => i.Id == invoiceId)).RefundedAmount.Rials);
    }

    [Fact]
    public async Task OnlinePayment_ConcurrentVerifyOfSameAttempt_SettlesOnce()
    {
        var reg = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p4_guardian_f", Phase3Api.Existing(_f.Data.ChildF2, _f.Data.ClassP4b)), HttpStatusCode.Created);
        var invoiceId = Phase4Api.Id(reg, "invoice", "id");
        var init = await Phase3Api.JsonAsync(await Phase4Api.InitiateAsync(_f.Api, "p4_guardian_f", invoiceId));
        var code = Phase4Api.Str(init, "paymentCode");
        var results = await Task.WhenAll(Enumerable.Range(0, 3).Select(_ => Phase4Api.VerifyAsync(_f.Api, "p4_guardian_f", code)));
        Assert.All(results, r => Assert.Equal(HttpStatusCode.OK, r.StatusCode));

        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var invoice = await db.Invoices.SingleAsync(i => i.Id == invoiceId);
        Assert.Equal(Phase4Api.Long(reg, "pricing", "finalAmountRials"), invoice.PaidAmount.Rials);
        Assert.Equal(1, await db.Enrollments.CountAsync(e => e.StudentPersonId == _f.Data.ChildF2 && e.ClassGroupId == _f.Data.ClassP4b));
        Assert.Equal("Approved", (await db.Registrations.SingleAsync(r => r.Id == Phase4Api.Id(reg, "id"))).Status.ToString());
    }

    [Fact]
    public async Task WaitlistJob_UnderRls_TenantScoped_ExpiresAndOffersNext()
    {
        var x = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "انتظار", lastName = "PG1", birthDateUtc = DateTime.UtcNow.AddYears(-22) },
            classGroupId = _f.Data.ClassP4Wait, paymentPlan = "Full", joinWaitlistIfFull = true
        }), HttpStatusCode.Created);
        var y = await Phase3Api.JsonAsync(await _f.Api.RegisterAsync("p3_recep_a", new
        {
            newStudent = new { firstName = "انتظار", lastName = "PG2", birthDateUtc = DateTime.UtcNow.AddYears(-22) },
            classGroupId = _f.Data.ClassP4Wait, paymentPlan = "Full", joinWaitlistIfFull = true
        }), HttpStatusCode.Created);
        await Phase3Api.JsonAsync(await _f.Api.SendAsync(HttpMethod.Post, $"/api/v1/academic/enrollments/{_f.Data.WaitSeatEnrollment}/drop", "p3_manager",
            new { reason = "انصراف", droppedAtUtc = DateTime.UtcNow }));
        using (var scope = _f.Factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var entry = await db.CourseWaitlistEntries.SingleAsync(w => w.Id == Phase4Api.Id(x, "waitlist", "id"));
            Assert.Equal(WaitlistStatus.OfferedSeat, entry.Status);
            db.Entry(entry).Property(nameof(CourseWaitlistEntry.SeatOfferExpiryUtc)).CurrentValue = DateTime.UtcNow.AddMinutes(-5);
            await db.SaveChangesAsync();
        }

        var runs = await WaitlistOfferExpirationBackgroundService.RunOnceAsync(_f.Factory.Services);
        Assert.Contains(runs, r => r.TenantId == _f.Data.P3.TenantA && r.OffersExpired == 1 && r.OffersMade == 1);
        var again = await WaitlistOfferExpirationBackgroundService.RunOnceAsync(_f.Factory.Services);
        Assert.DoesNotContain(again, r => r.TenantId == _f.Data.P3.TenantA);

        using var check = _f.Factory.Services.CreateScope();
        var cdb = check.ServiceProvider.GetRequiredService<AppDbContext>();
        Assert.Equal(RegistrationApplicationStatus.Cancelled, (await cdb.Registrations.SingleAsync(r => r.Id == Phase4Api.Id(x, "id"))).Status);
        Assert.Equal(WaitlistStatus.OfferedSeat, (await cdb.CourseWaitlistEntries.SingleAsync(w => w.Id == Phase4Api.Id(y, "waitlist", "id"))).Status);
    }
}
