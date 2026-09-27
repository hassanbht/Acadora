using System.Diagnostics;
using System.Security.Claims;
using Acadora.SharedKernel;

namespace Acadora.Api.Middleware;

/// <summary>
/// میدل‌ور لاگ جامع برای ثبت درخواست‌ها و به‌ویژه خطاها و هشدارهای سرور
/// بدون ثبت اطلاعات حساس مانند رمز، OTP، کدملی یا توکن (مطابق قانون ۹ ریپازیتوری).
/// </summary>
public sealed class RequestLoggingMiddleware
{
    private readonly RequestDelegate _next;
    private readonly ILogger<RequestLoggingMiddleware> _logger;

    public RequestLoggingMiddleware(RequestDelegate next, ILogger<RequestLoggingMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(HttpContext context, ITenantContext tenantContext)
    {
        var stopwatch = Stopwatch.StartNew();
        var method = context.Request.Method;
        var path = context.Request.Path.Value ?? "";
        var queryString = context.Request.QueryString.Value ?? "";

        // فیلتر کردن پارامترهای حساس از کوئری‌استرینگ در لاگ
        var sanitizedQuery = SanitizeQuery(queryString);

        // Phase 7 (§26): every log line written while handling the request carries tenant and user (plus the
        // CorrelationId scope opened by CorrelationIdMiddleware). Ids only — never names, phones or tokens.
        using var scope = _logger.BeginScope(new Dictionary<string, object?>
        {
            ["TenantId"] = tenantContext.TenantId,
            ["UserId"] = tenantContext.UserId
        });

        try
        {
            await _next(context);
            stopwatch.Stop();

            var statusCode = context.Response.StatusCode;
            var elapsedMs = stopwatch.ElapsedMilliseconds;

            if (statusCode >= 500)
            {
                _logger.LogError(
                    "[API-ERROR-5XX] {Method} {Path}{Query} -> HTTP {StatusCode} (Tenant: {TenantId}, User: {UserId}) in {ElapsedMs}ms",
                    method, path, sanitizedQuery, statusCode, tenantContext.TenantId, tenantContext.UserId, elapsedMs);
            }
            else if (statusCode >= 400)
            {
                _logger.LogWarning(
                    "[API-WARN-4XX] {Method} {Path}{Query} -> HTTP {StatusCode} (Tenant: {TenantId}, User: {UserId}) in {ElapsedMs}ms",
                    method, path, sanitizedQuery, statusCode, tenantContext.TenantId, tenantContext.UserId, elapsedMs);
            }
            else if (elapsedMs > 1500)
            {
                _logger.LogWarning(
                    "[API-SLOW] {Method} {Path}{Query} -> HTTP {StatusCode} finished in {ElapsedMs}ms (Slow Request)",
                    method, path, sanitizedQuery, statusCode, elapsedMs);
            }
        }
        catch (Exception ex)
        {
            stopwatch.Stop();
            _logger.LogError(
                ex,
                "[API-UNHANDLED-EXCEPTION] {Method} {Path}{Query} failed after {ElapsedMs}ms (Tenant: {TenantId}, User: {UserId})",
                method, path, sanitizedQuery, stopwatch.ElapsedMilliseconds, tenantContext.TenantId, tenantContext.UserId);
            throw; // اجازه به ProblemDetailsMiddleware جهت تولید پاسخ استاندارد
        }
    }

    private static string SanitizeQuery(string query)
    {
        if (string.IsNullOrEmpty(query)) return "";
        // جلوگیری از نشت توکن یا پسورد در صورت ارسال اشتباه در Query
        var lower = query.ToLowerInvariant();
        if (lower.Contains("token") || lower.Contains("password") || lower.Contains("otp") || lower.Contains("nationalcode"))
        {
            return "?[REDACTED_SENSITIVE_PARAMS]";
        }
        return query;
    }
}
