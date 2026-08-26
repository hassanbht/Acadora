using System.Collections.Concurrent;
using System.Diagnostics;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

public sealed record BenchmarkExecutionMetric(
    int TotalOperations,
    int SuccessfulOperations,
    int FailedOperations,
    double TotalDurationMs,
    double MeanLatencyMs,
    double P50LatencyMs,
    double P95LatencyMs,
    double P99LatencyMs,
    double MaxLatencyMs);

public sealed class ConcurrencyBenchmarkEngine
{
    public async Task<BenchmarkExecutionMetric> ExecuteConcurrentLedgerStressTestAsync(
        int totalWorkers,
        int operationsPerWorker,
        Func<int, Task<bool>> operationAction)
    {
        var totalOps = totalWorkers * operationsPerWorker;
        var latencies = new ConcurrentBag<double>();
        var successCounter = 0;
        var failureCounter = 0;

        var globalStopwatch = Stopwatch.StartNew();

        var tasks = Enumerable.Range(0, totalWorkers).Select(workerId => Task.Run(async () =>
        {
            for (var i = 0; i < operationsPerWorker; i++)
            {
                var opSw = Stopwatch.StartNew();
                try
                {
                    var isSuccess = await operationAction(workerId * operationsPerWorker + i);
                    opSw.Stop();
                    latencies.Add(opSw.Elapsed.TotalMilliseconds);

                    if (isSuccess)
                        Interlocked.Increment(ref successCounter);
                    else
                        Interlocked.Increment(ref failureCounter);
                }
                catch
                {
                    opSw.Stop();
                    latencies.Add(opSw.Elapsed.TotalMilliseconds);
                    Interlocked.Increment(ref failureCounter);
                }
            }
        }));

        await Task.WhenAll(tasks);
        globalStopwatch.Stop();

        var sortedLatencies = latencies.OrderBy(l => l).ToList();
        if (sortedLatencies.Count == 0)
        {
            return new BenchmarkExecutionMetric(0, 0, 0, 0, 0, 0, 0, 0, 0);
        }

        var mean = sortedLatencies.Average();
        var p50 = GetPercentile(sortedLatencies, 0.50);
        var p95 = GetPercentile(sortedLatencies, 0.95);
        var p99 = GetPercentile(sortedLatencies, 0.99);
        var max = sortedLatencies.Last();

        return new BenchmarkExecutionMetric(
            TotalOperations: totalOps,
            SuccessfulOperations: successCounter,
            FailedOperations: failureCounter,
            TotalDurationMs: globalStopwatch.Elapsed.TotalMilliseconds,
            MeanLatencyMs: mean,
            P50LatencyMs: p50,
            P95LatencyMs: p95,
            P99LatencyMs: p99,
            MaxLatencyMs: max);
    }

    private static double GetPercentile(List<double> sortedValues, double percentile)
    {
        var index = (int)Math.Ceiling(percentile * sortedValues.Count) - 1;
        return sortedValues[Math.Clamp(index, 0, sortedValues.Count - 1)];
    }
}
