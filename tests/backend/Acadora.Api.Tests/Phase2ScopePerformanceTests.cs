using System.Collections.Concurrent;
using System.Diagnostics;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;
using Xunit.Abstractions;

namespace Acadora.Api.Tests;

/// <summary>
/// Phase 2 (§31) — measures what the Phase 1/2 access-scope layer costs per authenticated request on real PostgreSQL
/// (restricted role, RLS on): SQL commands per request (split into tenant-session setup and real queries) and
/// latency. Guards against regressions with a generous upper bound; the measured numbers are written to the test
/// output and recorded in docs/09-SECURITY-MULTITENANCY.md.
/// </summary>
public sealed class Phase2ScopePerformanceTests : IClassFixture<AcadoraRestrictedRoleApiTestFactory>
{
    private readonly AcadoraRestrictedRoleApiTestFactory _factory;
    private readonly ITestOutputHelper _output;

    public Phase2ScopePerformanceTests(AcadoraRestrictedRoleApiTestFactory factory, ITestOutputHelper output)
    {
        _factory = factory;
        _output = output;
    }

    private sealed class CommandCounter : IObserver<DiagnosticListener>, IObserver<KeyValuePair<string, object?>>, IDisposable
    {
        private readonly string _database;
        private readonly List<IDisposable> _subscriptions = new();
        public ConcurrentQueue<string> Commands { get; } = new();

        public CommandCounter(string database)
        {
            _database = database;
            _subscriptions.Add(DiagnosticListener.AllListeners.Subscribe(this));
        }

        public void OnNext(DiagnosticListener listener)
        {
            if (listener.Name == DbLoggerCategory.Name)
                lock (_subscriptions) _subscriptions.Add(listener.Subscribe(this));
        }

        public void OnNext(KeyValuePair<string, object?> e)
        {
            if (e.Key == RelationalEventId.CommandExecuted.Name && e.Value is CommandExecutedEventData data
                && data.Command.Connection?.ConnectionString?.Contains(_database) == true)
                Commands.Enqueue(data.Command.CommandText);
        }

        public void OnCompleted() { }
        public void OnError(Exception error) { }

        public void Dispose()
        {
            lock (_subscriptions) foreach (var s in _subscriptions) s.Dispose();
        }
    }

    [Fact]
    public async Task ScopeLayer_QueriesPerRequest_AreBoundedAndMeasured()
    {
        var client = _factory.CreateClient();
        var login = await client.PostAsJsonAsync("/api/v1/auth/login", new { username = "admin", password = "Admin@123456" });
        login.EnsureSuccessStatusCode();
        var token = (await login.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("accessToken").GetString()!;
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        await client.GetAsync("/api/v1/me"); // warm-up (JIT, pools)

        var database = new NpgsqlConnectionStringBuilder(_factory.AppConnectionString).Host + ":" + new NpgsqlConnectionStringBuilder(_factory.AppConnectionString).Port;
        var dbName = new NpgsqlConnectionStringBuilder(_factory.AppConnectionString).Database!;
        foreach (var url in new[] { "/api/v1/me", "/api/v1/people/students", "/api/v1/academic/classes" })
        {
            const int runs = 5;
            var totalCommands = 0;
            var sw = Stopwatch.StartNew();
            for (var i = 0; i < runs; i++)
            {
                using var counter = new CommandCounter(dbName);
                var res = await client.GetAsync(url);
                res.EnsureSuccessStatusCode();
                totalCommands += counter.Commands.Count;
            }
            sw.Stop();
            var perRequest = (double)totalCommands / runs;
            // EF queries only; the tenant interceptor adds one set_config per connection open (not an EF command).
            _output.WriteLine($"{url} ({database}): {perRequest:0.#} EF queries/request (+1 set_config per connection open), avg {sw.Elapsed.TotalMilliseconds / runs:0.#} ms");
            Assert.True(perRequest <= 20, $"{url}: {perRequest} EF queries per request — scope layer regression?");
        }
    }
}
