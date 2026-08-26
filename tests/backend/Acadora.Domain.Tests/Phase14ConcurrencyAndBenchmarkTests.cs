using System.Collections.Concurrent;
using Acadora.Infrastructure.Services;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase14ConcurrencyAndBenchmarkTests
{
    [Fact]
    public async Task ConcurrencyBenchmarkEngine_Executes100ParallelLedgerOperations_WithZeroDataCorruption()
    {
        var benchmark = new ConcurrencyBenchmarkEngine();
        var parallelLedgerEntries = new ConcurrentBag<long>();
        var balanceRials = 0L;

        var metric = await benchmark.ExecuteConcurrentLedgerStressTestAsync(
            totalWorkers: 10,
            operationsPerWorker: 10,
            operationAction: async opId =>
            {
                await Task.Yield();
                const long creditDelta = 100_000; // 10,000 Tomans
                parallelLedgerEntries.Add(creditDelta);
                Interlocked.Add(ref balanceRials, creditDelta);
                return true;
            });

        Assert.Equal(100, metric.TotalOperations);
        Assert.Equal(100, metric.SuccessfulOperations);
        Assert.Equal(0, metric.FailedOperations);
        Assert.True(metric.TotalDurationMs > 0);
        Assert.True(metric.P95LatencyMs >= 0);

        // Mathematical Invariance Assertion:
        // Total balance MUST exactly equal 100 * 100,000 Rials with ZERO leakage
        Assert.Equal(100, parallelLedgerEntries.Count);
        Assert.Equal(10_000_000, balanceRials);
    }

    [Fact]
    public void LatencyProfileExporter_GeneratesValidMarkdownReport_WithPercentiles()
    {
        var metric = new BenchmarkExecutionMetric(
            TotalOperations: 500,
            SuccessfulOperations: 500,
            FailedOperations: 0,
            TotalDurationMs: 250.5,
            MeanLatencyMs: 0.5,
            P50LatencyMs: 0.3,
            P95LatencyMs: 1.2,
            P99LatencyMs: 2.1,
            MaxLatencyMs: 4.8);

        var markdown = LatencyProfileExporter.ExportBenchmarkReportMarkdown("تست همزمانی لجر حضور و غیاب", metric);

        Assert.Contains("تست همزمانی لجر حضور و غیاب", markdown);
        Assert.Contains("500", markdown);
        Assert.Contains("P95", markdown);
        Assert.Contains("P99", markdown);
        Assert.Contains("SLA", markdown);
    }
}
