using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class FinanceLedgerPersistenceProbeTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly AcadoraApiTestFactory _factory;

    public FinanceLedgerPersistenceProbeTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
    }

    [Fact]
    public async Task RecordTransaction_ThenSaveChanges_PersistsLedgerEntryOnReload()
    {
        Guid accountId;
        using (var createScope = _factory.Services.CreateScope())
        {
            var db = createScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = BillingAccount.Create(DbSeeder.DemoTenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "Probe Account").Value;
            db.BillingAccounts.Add(account);
            await db.SaveChangesAsync();
            accountId = account.Id;
        }

        using (var noopScope = _factory.Services.CreateScope())
        {
            var db = noopScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = await db.BillingAccounts.FirstAsync(a => a.Id == accountId);
            await db.SaveChangesAsync(); // no mutation at all — sanity check plain reload+resave
        }

        using (var transactScope = _factory.Services.CreateScope())
        {
            var db = transactScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = await db.BillingAccounts.FirstAsync(a => a.Id == accountId);
            account.RecordTransaction(LedgerEntryType.Credit, Money.FromTomans(10000), LedgerCategory.Payment, "probe transaction");
            await db.SaveChangesAsync();
        }

        using var readScope = _factory.Services.CreateScope();
        var readDb = readScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var reloadedAccount = await readDb.BillingAccounts.FirstAsync(a => a.Id == accountId);
        var ledgerRows = await readDb.AccountLedgerEntries.Where(e => e.BillingAccountId == accountId).ToListAsync();

        Assert.Equal(10000, reloadedAccount.Balance.ToTomans()); // Balance scalar — expected to work
        Assert.NotEmpty(ledgerRows); // account_ledger row — the actual audit trail AGENTS.md rule 5 requires
    }
}
