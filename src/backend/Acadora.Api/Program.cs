using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Acadora.Api.Middleware;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

// Add services
builder.Services.AddOpenApi();

// Core Services & Context
builder.Services.AddSingleton<IClock, SystemClock>();
builder.Services.AddScoped<TenantContext>();
builder.Services.AddScoped<ITenantContext>(sp => sp.GetRequiredService<TenantContext>());

// Postgres Interceptor and EF Core DbContext
builder.Services.AddScoped<PostgresTenantCommandInterceptor>();
builder.Services.AddDbContext<AppDbContext>((sp, options) =>
{
    var connectionString = builder.Configuration.GetConnectionString("DefaultConnection")
        ?? "Host=localhost;Database=acadora_db;Username=postgres;Password=postgres";

    options.UseNpgsql(connectionString)
           .AddInterceptors(sp.GetRequiredService<PostgresTenantCommandInterceptor>());
});

// Adapters
builder.Services.AddScoped<IPaymentGateway, PayPingSandboxPaymentGateway>();
builder.Services.AddScoped<ISmsProvider, SandboxSmsProvider>();

// Authentication & JWT
var jwtKey = builder.Configuration["Jwt:Key"] ?? "Acadora_Secret_Key_For_Jwt_Authentication_Must_Be_Long_Enough_2026!";
var keyBytes = Encoding.UTF8.GetBytes(jwtKey);

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new SymmetricSecurityKey(keyBytes),
            ValidateIssuer = false,
            ValidateAudience = false,
            ClockSkew = TimeSpan.Zero
        };
    });

builder.Services.AddAuthorization();

var app = builder.Build();

// Pipeline
app.UseMiddleware<ProblemDetailsMiddleware>();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseHttpsRedirection();
app.UseAuthentication();
app.UseMiddleware<TenantMiddleware>();
app.UseAuthorization();

// --- Minimal API Endpoints ---

// Health & System Info
app.MapGet("/health", () => Results.Ok(new
{
    status = "Healthy",
    service = "Acadora Backend API",
    version = "1.0.0",
    timeUtc = DateTime.UtcNow,
    jalaliDate = JalaliDate.FromDateTimeUtc(DateTime.UtcNow).ToString()
})).WithName("HealthCheck");

// Auth Endpoints
app.MapPost("/api/v1/auth/login", (LoginRequest req) =>
{
    // Demo/Sandbox auth token generation with tenant, person and capabilities
    var demoTenantId = Guid.Parse("11111111-1111-1111-1111-111111111111");
    var demoUserId = Guid.Parse("22222222-2222-2222-2222-222222222222");

    var claims = new List<Claim>
    {
        new("sub", demoUserId.ToString()),
        new("tid", demoTenantId.ToString()),
        new("username", req.Username),
        new("role", req.Role ?? "Teacher"),
        new("cap", "attendance.mark"),
        new("cap", "attendance.finalize"),
        new("cap", "finance.view"),
        new("cap", "student.manage")
    };

    var tokenDescriptor = new SecurityTokenDescriptor
    {
        Subject = new ClaimsIdentity(claims),
        Expires = DateTime.UtcNow.AddHours(8),
        SigningCredentials = new SigningCredentials(new SymmetricSecurityKey(keyBytes), SecurityAlgorithms.HmacSha256Signature)
    };

    var tokenHandler = new JwtSecurityTokenHandler();
    var token = tokenHandler.CreateToken(tokenDescriptor);

    return Results.Ok(new
    {
        accessToken = tokenHandler.WriteToken(token),
        expiresInSeconds = 28800,
        tenantId = demoTenantId,
        capabilities = new[] { "attendance.mark", "attendance.finalize", "finance.view", "student.manage" }
    });
}).WithName("Login");

// Academic Module Endpoints
var academic = app.MapGroup("/api/v1/academic");

academic.MapGet("/sessions/today", (ITenantContext tenant) =>
{
    var todayUtc = DateTime.UtcNow;
    var demoSession = new
    {
        id = Guid.NewGuid(),
        tenantId = tenant.TenantId,
        courseTitle = "کارگاه نقاشی خلاق و رنگ‌شناسی",
        classCode = "ART-101",
        sessionNumber = 4,
        roomName = "کارگاه شماره ۱",
        startTime = todayUtc.AddHours(2),
        endTime = todayUtc.AddHours(4),
        status = "Scheduled",
        studentsCount = 12,
        teacherName = "استاد رضایی"
    };

    return Results.Ok(new[] { demoSession });
});

academic.MapPost("/sessions/{sessionId:guid}/attendance", (Guid sessionId, MarkAttendanceRequest req, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        sessionId,
        studentId = req.StudentPersonId,
        status = req.Status.ToString(),
        message = "حضور و غیاب با موفقیت ثبت شد"
    });
});

academic.MapPost("/sessions/{sessionId:guid}/finalize", (Guid sessionId, IClock clock, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        sessionId,
        status = "Finalized",
        finalizedAtUtc = clock.UtcNow,
        message = "جلسه با موفقیت نهایی شد و رویداد کسر جلسه در Outbox ثبت گردید"
    });
});

// Finance Module Endpoints
var finance = app.MapGroup("/api/v1/finance");

finance.MapGet("/invoices", (ITenantContext tenant) =>
{
    var demoInvoice = new
    {
        id = Guid.NewGuid(),
        tenantId = tenant.TenantId,
        invoiceNumber = "INV-1405-0012",
        studentName = "علی محمدی",
        totalAmountRials = 25000000,
        totalAmountTomans = 2500000,
        paidAmountRials = 10000000,
        remainingAmountRials = 15000000,
        status = "PartiallyPaid",
        dueDateJalali = "1405/06/15"
    };

    return Results.Ok(new[] { demoInvoice });
});

finance.MapPost("/payments/initiate", async (InitiatePaymentRequest req, IPaymentGateway paymentGateway, ITenantContext tenant) =>
{
    var money = Money.FromRials(req.AmountRials);
    var returnUrl = $"https://api.acadora.ir/api/v1/finance/payments/callback/{req.InvoiceId}";
    var result = await paymentGateway.InitiatePaymentAsync(tenant.TenantId, money, returnUrl, req.InvoiceId.ToString());

    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    return Results.Ok(new
    {
        invoiceId = req.InvoiceId,
        paymentCode = result.Value.PaymentCode,
        redirectUrl = result.Value.RedirectUrl
    });
});

finance.MapPost("/payments/verify", async (VerifyPaymentRequest req, IPaymentGateway paymentGateway, ITenantContext tenant) =>
{
    var money = Money.FromRials(req.AmountRials);
    var result = await paymentGateway.VerifyPaymentAsync(tenant.TenantId, money, req.RefId);

    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    return Results.Ok(new
    {
        success = result.Value.IsSuccess,
        trackingCode = result.Value.TrackingCode,
        cardNumber = result.Value.CardNumberMasked,
        message = "پرداخت با موفقیت تأیید و فاکتور تسویه شد"
    });
});

app.Run();

// DTO records
public sealed record LoginRequest(string Username, string Password, string? Role);
public sealed record MarkAttendanceRequest(Guid StudentPersonId, AttendanceStatus Status, string? Notes);
public sealed record InitiatePaymentRequest(Guid InvoiceId, long AmountRials, string? Gateway);
public sealed record VerifyPaymentRequest(Guid InvoiceId, long AmountRials, string RefId);
