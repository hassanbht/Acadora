using System.Net;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;

namespace Acadora.Api.Middleware;

public sealed class ProblemDetailsMiddleware
{
    private readonly RequestDelegate _next;
    private readonly ILogger<ProblemDetailsMiddleware> _logger;

    public ProblemDetailsMiddleware(RequestDelegate next, ILogger<ProblemDetailsMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(HttpContext context)
    {
        try
        {
            await _next(context);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Unhandled exception occurred while processing request {Path}", context.Request.Path);

            context.Response.ContentType = "application/problem+json";
            context.Response.StatusCode = (int)HttpStatusCode.InternalServerError;

            var env = context.RequestServices.GetService<Microsoft.Extensions.Hosting.IHostEnvironment>();
            var exMsg = $"{ex.GetType().Name}: {ex.Message}";
            if (ex.InnerException != null)
            {
                exMsg += $" --> {ex.InnerException.GetType().Name}: {ex.InnerException.Message}";
            }

            var problem = new ProblemDetails
            {
                Status = (int)HttpStatusCode.InternalServerError,
                Title = "خطای سرور",
                Detail = (env != null && env.IsDevelopment())
                    ? exMsg
                    : $"یک خطای پیش‌بینی نشده در سیستم رخ داده است. ({ex.Message})",
                Instance = context.Request.Path
            };

            await context.Response.WriteAsync(JsonSerializer.Serialize(problem));
        }
    }
}
