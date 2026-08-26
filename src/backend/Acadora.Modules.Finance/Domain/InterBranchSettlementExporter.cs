using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record BranchNetSettlementSummary(
    Guid DebtorBranchId,
    string DebtorBranchName,
    Guid CreditorBranchId,
    string CreditorBranchName,
    Money NetSettlementAmount,
    int TransferRecordsCount);

public sealed record InterBranchManifestExport(
    string ManifestId,
    DateTime GeneratedAtUtc,
    string IntegrityHashSha256,
    int TotalSettlementsCount,
    Money TotalVolumeAmount,
    string CsvContent,
    IReadOnlyList<BranchNetSettlementSummary> Summaries);

public static class InterBranchSettlementExporter
{
    public static InterBranchManifestExport GenerateSettlementManifest(
        IEnumerable<BranchTransferClearingRecord> clearingRecords,
        IDictionary<Guid, string> branchNames)
    {
        var summaries = new List<BranchNetSettlementSummary>();

        // Group by Source Branch and Target Branch
        var grouped = clearingRecords
            .GroupBy(r => new { r.SourceBranchId, TargetBranchId = r.DestinationBranchId });

        foreach (var group in grouped)
        {
            var srcName = branchNames.TryGetValue(group.Key.SourceBranchId, out var sn) ? sn : "شعبه مبدا";
            var dstName = branchNames.TryGetValue(group.Key.TargetBranchId, out var dn) ? dn : "شعبه مقصد";

            var totalFee = Money.FromRials(group.Sum(r => r.TransferredWalletBalance.Rials));

            summaries.Add(new BranchNetSettlementSummary(
                group.Key.SourceBranchId,
                srcName,
                group.Key.TargetBranchId,
                dstName,
                totalFee,
                group.Count()
            ));
        }

        var csvBuilder = new StringBuilder();
        csvBuilder.AppendLine("شناسه مبدا,نام شعبه مبدا,شناسه مقصد,نام شعبه مقصد,مبلغ خالص تسویه (ریال),مبلغ به تومان,تعداد تراکنش");

        foreach (var s in summaries)
        {
            csvBuilder.AppendLine($"{s.DebtorBranchId},{s.DebtorBranchName},{s.CreditorBranchId},{s.CreditorBranchName},{s.NetSettlementAmount.Rials},{s.NetSettlementAmount.ToTomans()},{s.TransferRecordsCount}");
        }

        var csvText = csvBuilder.ToString();
        var hashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(csvText));
        var integrityHash = Convert.ToHexString(hashBytes).ToLowerInvariant();

        var totalVolume = Money.FromRials(summaries.Sum(s => s.NetSettlementAmount.Rials));
        var manifestId = $"MAN-CLEAR-{DateTime.UtcNow:yyyyMMdd}-{summaries.Count:D4}";

        return new InterBranchManifestExport(
            manifestId,
            DateTime.UtcNow,
            integrityHash,
            summaries.Count,
            totalVolume,
            csvText,
            summaries.AsReadOnly()
        );
    }
}
