using System.Diagnostics;
using System.Text.RegularExpressions;

namespace Acadora.Api.Middleware;

/// <summary>
/// Phase 7 (§27): the one correlation mechanism. A caller-supplied <c>X-Correlation-ID</c> (safe characters, ≤ 64) is
/// reused, otherwise the W3C trace id of the request (or a new id). It becomes <see cref="HttpContext.TraceIdentifier"/>,
/// is echoed in the response header, is part of every log line of the request (logging scope) and is written to
/// ProblemDetails, payment attempts' logs and outgoing webhooks through <see cref="Current"/>.
/// </summary>
public sealed partial class CorrelationIdMiddleware
{
    public const string HeaderName = "X-Correlation-ID";
    private static readonly AsyncLocal<string?> CurrentId = new();

    private readonly RequestDelegate _next;
    private readonly ILogger<CorrelationIdMiddleware> _logger;

    public CorrelationIdMiddleware(RequestDelegate next, ILogger<CorrelationIdMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    /// <summary>Correlation id of the current request (null outside a request, e.g. in a background job).</summary>
    public static string? Current => CurrentId.Value;

    public async Task InvokeAsync(HttpContext context)
    {
        var incoming = context.Request.Headers[HeaderName].ToString();
        var id = IsSafe(incoming)
            ? incoming
            : Activity.Current?.TraceId.ToString() ?? Guid.NewGuid().ToString("N");

        context.TraceIdentifier = id;
        CurrentId.Value = id;
        context.Response.OnStarting(() =>
        {
            context.Response.Headers[HeaderName] = id;
            return Task.CompletedTask;
        });

        using (_logger.BeginScope(new Dictionary<string, object> { ["CorrelationId"] = id }))
        {
            await _next(context);
        }
    }

    public static bool IsSafe(string? value) => !string.IsNullOrEmpty(value) && value.Length <= 64 && SafeId().IsMatch(value);

    [GeneratedRegex("^[A-Za-z0-9._-]+$")]
    private static partial Regex SafeId();
}
