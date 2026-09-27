using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.SharedKernel;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.Services;

public sealed record WebhookDeliveryResult(
    bool IsSuccess,
    int StatusCode,
    string? ResponseBody,
    TimeSpan Latency,
    string? ErrorMessage = null);

public sealed class WebhookDispatcherEngine
{
    private readonly HttpClient _httpClient;
    private readonly ILogger<WebhookDispatcherEngine>? _logger;

    public WebhookDispatcherEngine(HttpClient? httpClient = null, ILogger<WebhookDispatcherEngine>? logger = null)
    {
        _httpClient = httpClient ?? new HttpClient();
        _logger = logger;
    }

    public static string ComputeHmacSignature(string payload, string secret)
    {
        var keyBytes = Encoding.UTF8.GetBytes(secret);
        var payloadBytes = Encoding.UTF8.GetBytes(payload);

        using var hmac = new HMACSHA256(keyBytes);
        var hash = hmac.ComputeHash(payloadBytes);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }

    public static bool VerifyHmacSignature(string payload, string signature, string secret)
    {
        var expected = ComputeHmacSignature(payload, secret);
        return CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(expected),
            Encoding.UTF8.GetBytes(signature.Trim().ToLowerInvariant())
        );
    }

    public async Task<WebhookDeliveryResult> DispatchAsync(
        string targetUrl,
        string eventType,
        object eventPayload,
        string secretKey,
        CancellationToken ct = default,
        string? deliveryId = null)
    {
        if (string.IsNullOrWhiteSpace(targetUrl))
        {
            return new WebhookDeliveryResult(false, 400, null, TimeSpan.Zero, "Target URL is required.");
        }

        var json = JsonSerializer.Serialize(eventPayload);
        var signature = ComputeHmacSignature(json, secretKey);
        // Phase 7: a caller-supplied id stays the same across retries so the receiver can de-duplicate.
        deliveryId ??= Guid.NewGuid().ToString("N");

        using var request = new HttpRequestMessage(HttpMethod.Post, targetUrl);
        request.Content = new StringContent(json, Encoding.UTF8, "application/json");
        request.Headers.Add("X-Acadora-Event", eventType);
        request.Headers.Add("X-Acadora-Signature", signature);
        request.Headers.Add("X-Acadora-Delivery-Id", deliveryId);

        var stopwatch = System.Diagnostics.Stopwatch.StartNew();

        try
        {
            _logger?.LogInformation("Dispatching webhook {EventType} to {Url} with DeliveryId {DeliveryId}", eventType, targetUrl, deliveryId);

            var response = await _httpClient.SendAsync(request, ct);
            stopwatch.Stop();

            var responseText = await response.Content.ReadAsStringAsync(ct);

            return new WebhookDeliveryResult(
                response.IsSuccessStatusCode,
                (int)response.StatusCode,
                responseText,
                stopwatch.Elapsed
            );
        }
        catch (Exception ex)
        {
            stopwatch.Stop();
            _logger?.LogError(ex, "Failed to dispatch webhook {EventType} to {Url}", eventType, targetUrl);
            return new WebhookDeliveryResult(false, 0, null, stopwatch.Elapsed, ex.Message);
        }
    }
}
