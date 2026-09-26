using System.Diagnostics;
using System.Net;
using Acadora.Api.Registration;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using Xunit.Abstractions;

namespace Acadora.Api.Tests;

/// <summary>Counts executed SQL commands (EF Core diagnostic events) while it is enabled.</summary>
public sealed class SqlCommandCounter : IObserver<DiagnosticListener>, IObserver<KeyValuePair<string, object?>>, IDisposable
{
    private readonly List<IDisposable> _subscriptions = new();
    private readonly IDisposable _all;
    private int _count;
    public volatile bool Enabled;

    public SqlCommandCounter() => _all = DiagnosticListener.AllListeners.Subscribe(this);
    public int Count => _count;
    public void Reset() => Interlocked.Exchange(ref _count, 0);

    public void OnNext(DiagnosticListener listener)
    {
        if (listener.Name == DbLoggerCategory.Name)
            lock (_subscriptions) _subscriptions.Add(listener.Subscribe(this));
    }

    public void OnNext(KeyValuePair<string, object?> value)
    {
        if (Enabled && value.Key == RelationalEventId.CommandExecuted.Name) Interlocked.Increment(ref _count);
    }

    public void OnCompleted() { }
    public void OnError(Exception error) { }

    public void Dispose()
    {
        _all.Dispose();
        lock (_subscriptions) foreach (var s in _subscriptions) s.Dispose();
    }
}

[CollectionDefinition("Phase4 SQL measurement", DisableParallelization = true)]
public sealed class Phase4SqlMeasurementCollection;

/// <summary>
/// Phase 4 (P11) — measured on PostgreSQL: the class catalog runs a fixed number of SQL commands regardless of how many
/// classes it returns (previously one context load + seat count + teacher/room/schedule lookups per class).
/// Runs alone (no parallel tests) so the process-wide command counter only sees this test's work.
/// </summary>
[Collection("Phase4 SQL measurement")]
public class Phase4CatalogPerformanceTests : IClassFixture<Phase4PostgresFixture>
{
    private readonly Phase4PostgresFixture _f;
    private readonly ITestOutputHelper _out;

    public Phase4CatalogPerformanceTests(Phase4PostgresFixture fixture, ITestOutputHelper output)
    {
        _f = fixture;
        _out = output;
    }

    [Fact]
    public async Task ClassCatalog_QueryCount_IsConstant_NotPerClass()
    {
        using var counter = new SqlCommandCounter();
        await _f.Api.TokenAsync("p3_recep_a");
        var p3 = _f.Data.P3;

        async Task<(int Commands, int Rows)> MeasureAsync(string url)
        {
            await _f.Api.GetAsync(url, "p3_recep_a"); // warm-up (auth caches, query compilation)
            counter.Reset();
            counter.Enabled = true;
            var res = await _f.Api.GetAsync(url, "p3_recep_a");
            counter.Enabled = false;
            var body = await Phase3Api.JsonAsync(res, HttpStatusCode.OK);
            return (counter.Count, body.GetArrayLength());
        }

        var few = await MeasureAsync($"/api/v1/registrations/catalog/classes?courseOfferingId={p3.OfferingB}"); // branch A staff → 0 rows (other branch)
        var one = await MeasureAsync($"/api/v1/registrations/catalog/classes?courseOfferingId={p3.OfferingA}&branchId={p3.BranchA}&courseLevelId={p3.LevelMain}");
        var many = await MeasureAsync($"/api/v1/registrations/catalog/classes?branchId={p3.BranchA}");
        _out.WriteLine($"catalog: {one.Rows} rows → {one.Commands} commands; {many.Rows} rows → {many.Commands} commands; {few.Rows} rows → {few.Commands} commands");
        Assert.True(many.Rows >= 15, $"expected a large catalog, got {many.Rows}");
        Assert.Equal(one.Commands, many.Commands); // independent of the number of classes

        // The former per-class pattern, measured for one class: context load + seat count (+ teacher/room/schedule).
        using var scope = _f.Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        counter.Reset();
        counter.Enabled = true;
        await RegistrationEligibility.LoadClassAsync(db, _f.Data.ClassP4);
        await RegistrationEligibility.SeatsTakenAsync(db, _f.Data.ClassP4, DateTime.UtcNow);
        counter.Enabled = false;
        var perClassOld = counter.Count + 3; // + teacher, room, schedule lookups the old loop issued per class
        _out.WriteLine($"old per-class cost ≈ {perClassOld} commands → {many.Rows} rows ≈ {1 + perClassOld * many.Rows} commands before");
        Assert.True(perClassOld * many.Rows > many.Commands * 5);
    }
}
