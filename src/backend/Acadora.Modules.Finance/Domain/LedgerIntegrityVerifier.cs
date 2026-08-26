using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record LedgerIntegrityReport(
    int TotalEntriesAudited,
    long TotalDebitsRials,
    long TotalCreditsRials,
    long DiscrepancyRials,
    bool IsBalanced,
    DateTime AuditTimestampUtc);

public sealed class LedgerIntegrityVerifier
{
    public LedgerIntegrityReport VerifyLedgerIntegrity(IEnumerable<AccountLedgerEntry> entries)
    {
        var entryList = entries.ToList();
        var totalDebits = entryList.Where(e => e.EntryType == LedgerEntryType.Debit).Sum(e => e.Amount.Rials);
        var totalCredits = entryList.Where(e => e.EntryType == LedgerEntryType.Credit).Sum(e => e.Amount.Rials);

        var discrepancy = Math.Abs(totalDebits - totalCredits);
        var isBalanced = discrepancy == 0;

        return new LedgerIntegrityReport(
            entryList.Count,
            totalDebits,
            totalCredits,
            discrepancy,
            isBalanced,
            DateTime.UtcNow);
    }
}
