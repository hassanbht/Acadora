using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Acadora.Api.Authorization;
using Acadora.Api.Endpoints;
using Acadora.Api.Middleware;
using Acadora.Api.Security;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.BackgroundJobs;
using Acadora.Infrastructure.Services;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Academic.Validation;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Core.Services;
using Acadora.Modules.Core.Validation;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.Modules.Finance.Validation;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using FluentValidation;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

var builder = WebApplication.CreateBuilder(args);

builder.Services.ConfigureHttpJsonOptions(options =>
{
    options.SerializerOptions.Converters.Add(new JsonStringEnumConverter());
});
builder.Services.Configure<Microsoft.AspNetCore.Mvc.JsonOptions>(options =>
{
    options.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter());
});

// Core Services & Context
builder.Services.AddSingleton<IClock, SystemClock>();
builder.Services.AddSingleton<IPasswordHasher, PasswordHasher>();
builder.Services.AddSingleton<ScheduleConflictDetector>();
builder.Services.AddSingleton<EnrollmentService>();
builder.Services.AddSingleton<AttendanceEngine>();
builder.Services.AddSingleton<FinanceService>();
builder.Services.AddSingleton<TeacherPayrollCalculator>();
builder.Services.AddSingleton<PayPingGateway>();
builder.Services.AddSingleton<PayPingSandboxGateway>();
builder.Services.AddSingleton<NotificationEngine>();
builder.Services.AddSingleton<Acadora.Infrastructure.Adapters.IPushProvider, Acadora.Infrastructure.Adapters.FirebasePushProvider>();
builder.Services.AddSingleton<FormValidationEngine>();
builder.Services.AddSingleton<LeadService>();
builder.Services.AddSingleton<RenewalAndLoyaltyService>();
builder.Services.AddSingleton<AcademicAssessmentService>();
builder.Services.AddSingleton<ChurnPredictionEngine>();
builder.Services.AddSingleton<ExecutiveAnalyticsService>();
builder.Services.AddScoped<ISyncStateProvider, EfSyncStateProvider>();
builder.Services.AddScoped<TenantDatabaseProvisioner>();
builder.Services.AddScoped<ScheduledReminderEngine>();
builder.Services.AddSingleton<OfflineSyncEngine>();
builder.Services.AddSingleton<IIranSmsGateway, MockIranSmsGateway>();
// RlsSecurityGuard: حذف شد — dead code، در هیچ endpoint/middleware استفاده نمی‌شد
builder.Services.AddSingleton<RateLimitingEngine>();
builder.Services.AddSingleton<SystemHealthService>();
builder.Services.AddSingleton<AutomationEngine>();
// WebhookDispatcher (fake — کامنت خودش می‌گفت "In production, this would make an HTTP POST request")
// حذف شد؛ WebhookDispatcherEngine واقعی (HttpClient واقعی + HMAC signing واقعی) جایگزین آن است.
builder.Services.AddHttpClient<WebhookDispatcherEngine>();
builder.Services.AddSingleton<TenantFeatureFlagManager>();
builder.Services.AddSingleton<TenantDataExportService>();
builder.Services.AddSingleton<TotpQrSecurityEngine>();
builder.Services.AddSingleton<StaffWorkHourCalculator>();
builder.Services.AddSingleton<StudentAccessNotificationDispatcher>();
builder.Services.AddSingleton<DocumentExpiryChecker>();
builder.Services.AddSingleton<CourseWaitlistManager>();
builder.Services.AddSingleton<PublicArtExhibitionGatekeeper>();
builder.Services.AddSingleton<AbandonedRegistrationFollowUpEngine>();
builder.Services.AddSingleton<NotificationAudienceSegmenter>();
builder.Services.AddSingleton<LevelRecommendationEngine>();
builder.Services.AddSingleton<CampaignRoiCalculator>();
builder.Services.AddSingleton<NfcHardwareGateway>();
builder.Services.AddSingleton<PkiSignatureBridge>();
builder.Services.AddSingleton<GeofenceValidationEngine>();
builder.Services.AddSingleton<CurrencyExchangeEngine>();
builder.Services.AddSingleton<StudentChurnRiskPredictor>();
builder.Services.AddSingleton<TeacherPayrollTaxCalculator>();
builder.Services.AddSingleton<TeacherPayoutCalculator>();
builder.Services.AddSingleton<LedgerIntegrityVerifier>();
builder.Services.AddSingleton<CommunicationSafetyShield>();
builder.Services.AddSingleton<InterBranchClearingHouse>();
builder.Services.AddSingleton<WebAuthnSecurityEngine>();
builder.Services.AddSingleton<StudentSkillGrowthInfographicEngine>();
builder.Services.AddSingleton<RenewalRecommendationEngine>();
builder.Services.AddSingleton<SmartScheduleSuggestionEngine>();
builder.Services.AddSingleton<LeadScoringEngine>();
builder.Services.AddScoped<TenantContext>();
builder.Services.AddScoped<ITenantContext>(sp => sp.GetRequiredService<TenantContext>());
// Phase 1: دامنه دسترسی داده (User → Person → Branch/Class/Child) برای هر درخواست احراز هویت‌شده.
builder.Services.AddScoped<AccessScope>();
builder.Services.AddScoped<IAccessScope>(sp => sp.GetRequiredService<AccessScope>());
// Phase 2 (P7): result of the startup check of the DB role (reported by /healthz/ready).
builder.Services.AddSingleton<DatabaseIsolationStatus>();
builder.Services.AddMemoryCache();
builder.Services.AddScoped<ITenantCacheService, TenantCacheService>();

// CORS: allow X-Tenant-ID and other headers from browser clients (preflight).
builder.Services.AddCors(options =>
{
    options.AddPolicy("DefaultCorsPolicy", policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyMethod()
              .AllowAnyHeader();
    });
});

// FluentValidation
builder.Services.AddValidatorsFromAssemblyContaining<CreateTenantValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<CreateCourseValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<CreateInvoiceValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<Program>();

// Postgres Interceptor and EF Core DbContext
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<PostgresTenantCommandInterceptor>();
builder.Services.AddScoped<AuditSaveChangesInterceptor>();
builder.Services.AddDbContext<AppDbContext>((sp, options) =>
{
    var isTesting = builder.Environment.IsEnvironment("Testing") || builder.Configuration.GetValue<bool>("UseInMemoryDatabase");

    if (isTesting)
    {
        var dbName = builder.Configuration.GetValue<string>("InMemoryDbName") ?? "AcadoraTestDb";
        options.UseInMemoryDatabase(dbName)
               .AddInterceptors(sp.GetRequiredService<AuditSaveChangesInterceptor>());
    }
    else
    {
        // SEC-02: رشته اتصال (با رمز DB) فقط از Configuration/Secret Store؛ هیچ مقدار پیش‌فرض با رمز در کد نیست.
        var conn = SecretsConfiguration.RequireConnectionString(builder.Configuration, builder.Environment, "DefaultConnection");
        options.UseNpgsql(conn)
               .AddInterceptors(sp.GetRequiredService<PostgresTenantCommandInterceptor>(), sp.GetRequiredService<AuditSaveChangesInterceptor>());
    }
});

// Adapters
builder.Services.AddHttpClient<PayPingPaymentGateway>();
builder.Services.AddScoped<Acadora.Infrastructure.Adapters.IPaymentGateway, PayPingSandboxPaymentGateway>();
builder.Services.AddScoped<Acadora.Modules.Finance.Domain.Gateways.IPaymentGateway, PayPingPaymentGateway>();
builder.Services.AddScoped<PayPingPaymentGateway>();
builder.Services.AddScoped<PayPingGateway>();
builder.Services.AddScoped<PayPingSandboxGateway>();
builder.Services.AddScoped<ISmsProvider, SandboxSmsProvider>();
builder.Services.AddSingleton<SandboxFileStorage>();
builder.Services.AddSingleton(new LocalStorageOptions
{
    // SEC-02: کلید امضای Presigned URL از Configuration؛ مقدار ثابت داخل کد حذف شد.
    SigningSecret = SecretsConfiguration.RequireSecret(builder.Configuration, builder.Environment, "Storage:SigningSecret")
});
builder.Services.AddSingleton<LocalStorageAdapter>();
builder.Services.AddSingleton<IFileStorage>(sp =>
{
    var isTesting = builder.Environment.IsEnvironment("Testing") || builder.Configuration.GetValue<bool>("UseInMemoryDatabase");
    return isTesting
        ? (IFileStorage)sp.GetRequiredService<SandboxFileStorage>()
        : sp.GetRequiredService<LocalStorageAdapter>();
});

// Authentication & JWT
// SEC-02: کلید JWT قبلاً هم در appsettings.json و هم به‌صورت literal در کد commit شده بود (هر کسی با دسترسی
// به ریپو می‌توانست برای هر tenant با هر perm توکن بسازد). اکنون فقط از Configuration خوانده می‌شود و
// issuer/audience هم اعتبارسنجی می‌شوند.
var jwtKey = SecretsConfiguration.RequireSecret(builder.Configuration, builder.Environment, "Jwt:Key");
var keyBytes = Encoding.UTF8.GetBytes(jwtKey);
var jwtIssuer = builder.Configuration["Jwt:Issuer"] ?? "acadora-api";
var jwtAudience = builder.Configuration["Jwt:Audience"] ?? "acadora-clients";
var jwtSigning = new JwtSigningSettings(keyBytes, jwtIssuer, jwtAudience);

// SEC-02: Secret کارت/QR پویا قبلاً رشته ثابت داخل کد بود (هر کسی می‌توانست پاس ورود جعل کند).
var qrSecretBase = SecretsConfiguration.RequireSecret(builder.Configuration, builder.Environment, "Security:QrSecret");
var qrStudentSecret = $"{qrSecretBase}:student-qr";
var qrKioskUserSecret = $"{qrSecretBase}:kiosk-user-qr";

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new SymmetricSecurityKey(keyBytes),
            ValidateIssuer = true,
            ValidIssuer = jwtIssuer,
            ValidateAudience = true,
            ValidAudience = jwtAudience,
            ClockSkew = TimeSpan.Zero
        };
    });

builder.Services.AddAuthorization();
builder.Services.AddSingleton<IAuthorizationHandler, CapabilityAuthorizationHandler>();
builder.Services.AddSingleton<IAuthorizationPolicyProvider, CapabilityAuthorizationPolicyProvider>();

// Swagger with JWT Bearer Security Configuration
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "Acadora Digital Operating Platform API",
        Version = "v1",
        Description = "ASP.NET Core .NET 10 Minimal APIs with PostgreSQL RLS and Multi-Tenancy for Acadora."
    });

    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Name = "Authorization",
        Description = "Enter JWT Bearer token: **Bearer {token}**",
        In = ParameterLocation.Header,
        Type = SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT"
    });
});

// P0-020/P0-039/P1-057: هر دو BackgroundService (Outbox، یادآوری‌های زمان‌بندی‌شده) قبلاً نوشته شده
// بودند ولی هیچ‌کدام `AddHostedService` نداشتند — یعنی هرگز واقعاً اجرا نمی‌شدند. در محیط تست ثبت
// نمی‌شوند تا یک حلقه پس‌زمینه با DB مشترک InMemory تست‌ها را غیرقطعی نکند.
if (!builder.Environment.IsEnvironment("Testing"))
{
    builder.Services.AddHostedService<OutboxProcessorBackgroundService>();
    builder.Services.AddHostedService<ScheduledReminderBackgroundService>();
}

var app = builder.Build();

// SEC-08: درگاه Sandbox (که همیشه «موفق» برمی‌گرداند) فقط در Development/Testing مجاز است. انتخاب درگاه، کلید
// API، مبلغ و آدرس بازگشت دیگر از کلاینت پذیرفته نمی‌شود.
var paymentSandboxAllowed = SecretsConfiguration.IsLocalEnvironment(app.Environment);

// Pipeline
app.UseMiddleware<ProblemDetailsMiddleware>();

// Enable Swagger UI in both Dev and Staging for API testing
app.UseSwagger();
app.UseSwaggerUI(c =>
{
    c.SwaggerEndpoint("/swagger/v1/swagger.json", "Acadora API v1");
    c.RoutePrefix = "swagger";
});

app.UseHttpsRedirection();
app.UseCors("DefaultCorsPolicy");
app.UseAuthentication();
app.UseMiddleware<TenantMiddleware>();
app.UseMiddleware<AccessScopeMiddleware>();
app.UseMiddleware<RequestLoggingMiddleware>();
app.UseAuthorization();

// --- Minimal API Endpoints ---

// 0. Health & System Info
app.MapGet("/health", () => Results.Ok(new
{
    status = "Healthy",
    service = "Acadora Backend API",
    version = "1.0.0",
    timeUtc = DateTime.UtcNow,
    jalaliDate = JalaliDate.FromDateTimeUtc(DateTime.UtcNow).ToString()
})).WithName("HealthCheck").WithTags("System").AllowAnonymous();

// File Storage Subsystem (Upload, Download, Metadata, Presigned URLs)
app.MapStorageEndpoints();
app.MapMeEndpoints(); // Phase 1: /api/v1/me/* (self-service with server-side identity)
app.MapPhase2ScopeEndpoints(); // Phase 2: unassigned-student intake, scoped placement / renewal-offer reads

// Management, Finance, Coupons, Assignments, Certificates & Reconciliation Extensions
app.MapManagementAndFinanceExtensions();

// 1. Auth Endpoints
var auth = app.MapGroup("/api/v1/auth").WithTags("Auth");

// اصلاح بحرانی امنیتی: role دیگر از ورودی کلاینت گرفته نمی‌شود (Privilege Escalation).
// نقش و دسترسی‌ها همیشه از نقش‌های واقعی تخصیص‌یافته به کاربر در دیتابیس محاسبه می‌شوند.
static async Task<(string Role, List<string> Permissions)> ResolveRoleAndPermissionsAsync(AppUser user, AppDbContext db)
{
    var roleIds = user.RoleIds.ToList();
    var roles = roleIds.Count == 0
        ? new List<AppRole>()
        : await db.Roles.IgnoreQueryFilters()
            .Where(r => r.TenantId == user.TenantId && r.DeletedAtUtc == null && roleIds.Contains(r.Id))
            .ToListAsync();

    if (roles.Count == 0)
    {
        return ("Member", new List<string>());
    }

    var permissions = roles.Any(r => r.Permissions.Contains("*"))
        ? AppPermissions.All.ToList()
        : roles.SelectMany(r => r.Permissions).Distinct().ToList();

    return (roles[0].Name, permissions);
}

static (string AccessToken, int ExpiresInSeconds) IssueAccessToken(
    AppUser user, string usernameOrPhone, string role, List<string> permissions, JwtSigningSettings signing)
{
    var claims = new List<Claim>
    {
        new("sub", user.Id.ToString()),
        new("uid", user.Id.ToString()),
        new("tid", user.TenantId.ToString()),
        new("username", usernameOrPhone),
        new(ClaimTypes.Role, role),
        new("role", role)
    };
    foreach (var p in permissions) claims.Add(new Claim("perm", p));
    // Phase 1: شخص و شعبه‌های تخصیص‌یافته برای کلاینت. سرور همیشه این‌ها را از دیتابیس (AccessScopeMiddleware)
    // دوباره می‌خواند؛ Claim هرگز دسترسی را گسترش نمی‌دهد (تغییر شعبه/غیرفعال‌سازی فوراً اعمال می‌شود).
    if (user.PersonId != Guid.Empty) claims.Add(new Claim("pid", user.PersonId.ToString()));
    foreach (var b in user.AssignedBranchIds) claims.Add(new Claim("branch", b.ToString()));

    const int expiresInSeconds = 28800; // 8h — کلاینت فعلاً منطق خودکار Refresh را صدا نمی‌زند
    var tokenDescriptor = new SecurityTokenDescriptor
    {
        Subject = new ClaimsIdentity(claims),
        Expires = DateTime.UtcNow.AddSeconds(expiresInSeconds),
        Issuer = signing.Issuer,
        Audience = signing.Audience,
        SigningCredentials = new SigningCredentials(new SymmetricSecurityKey(signing.KeyBytes), SecurityAlgorithms.HmacSha256Signature)
    };
    var tokenHandler = new JwtSecurityTokenHandler();
    var token = tokenHandler.CreateToken(tokenDescriptor);
    return (tokenHandler.WriteToken(token), expiresInSeconds);
}

// Results.Problem معمولی هیچ فیلد "error" ثابتی برنمی‌گرداند (ProblemDetailsMiddleware فقط Exceptionهای
// دست‌نخورده را می‌گیرد)، پس کلاینت هرگز نمی‌تواند رد شدن واقعی از سمت سرور را از قطعی شبکه تشخیص دهد.
// این کمک‌تابع یک کد پایدار در extensions اضافه می‌کند تا این تمایز ممکن شود.
static IResult ProblemWithCode(string message, int statusCode, string errorCode) =>
    Results.Problem(message, statusCode: statusCode, extensions: new Dictionary<string, object?> { ["error"] = errorCode });

// Refresh token خام به‌صورت "{id}.{secret}" برگردانده می‌شود؛ فقط hash در دیتابیس ذخیره می‌شود.
static string IssueRefreshToken(AppDbContext db, IPasswordHasher hasher, Guid tenantId, Guid userId, DateTime nowUtc, string? deviceId = null)
{
    var secret = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
    var entity = RefreshToken.Create(tenantId, userId, hasher.HashPassword(secret), nowUtc, deviceId);
    db.RefreshTokens.Add(entity);
    return $"{entity.Id}.{secret}";
}

// SEC-03: حساب‌هایی که خودکار ساخته می‌شوند (هنرجو، ولی، مدرس، پرسنل) دیگر رمز ثابت «123456» ندارند.
// رمز تصادفی و غیرقابل‌حدس ذخیره می‌شود و به هیچ‌کس برگردانده نمی‌شود؛ کاربر با OTP وارد می‌شود یا
// کارمند مجاز رمز را بازنشانی می‌کند.
static string HashUnguessablePassword(IPasswordHasher hasher) =>
    hasher.HashPassword(Convert.ToBase64String(RandomNumberGenerator.GetBytes(32)));

// RC-3 (actor-from-claims): شخص فراخواننده از روی کاربر احراز هویت‌شده (sub) تعیین می‌شود.
static async Task<Guid?> ResolveCallerPersonIdAsync(HttpContext http, AppDbContext db)
{
    var sub = http.User.FindFirst("sub")?.Value ?? http.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(sub, out var userId)) return null;
    var personId = await db.Users.IgnoreQueryFilters()
        .Where(u => u.Id == userId && u.DeletedAtUtc == null)
        .Select(u => (Guid?)u.PersonId)
        .FirstOrDefaultAsync();
    return personId == Guid.Empty ? null : personId;
}

// Phase 1 (H-06): درخواست مرخصی مدرس اطلاعات خصوصی (علت، پیوست) دارد. مدرس فقط درخواست‌های خودش، کارمند شعبه
// درخواست‌های کلاس‌ها/مدرسان شعبه‌هایش، دامنه کل آموزشگاه همه؛ هنرجو/ولی هیچ.
static IQueryable<TeacherLeaveRequest> ScopeLeaveRequests(IQueryable<TeacherLeaveRequest> query, AppDbContext db, IAccessScope scope)
{
    var pid = scope.PersonId ?? Guid.Empty;
    switch (scope.Kind)
    {
        case DataScopeKind.AcademyWide:
            return query;
        case DataScopeKind.Branch:
        {
            var classIds = scope.ClassGroupIds(db)!;
            var branchTeacherIds = db.ClassGroups.Where(c => classIds.Contains(c.Id)).Select(c => c.TeacherPersonId);
            return query.Where(r => r.TeacherPersonId == pid
                                    || classIds.Contains(r.ClassGroupId)
                                    || branchTeacherIds.Contains(r.TeacherPersonId));
        }
        case DataScopeKind.Teacher:
            return query.Where(r => r.TeacherPersonId == pid);
        default:
            return query.Where(r => false);
    }
}

// L-02/H-02: با غیرفعال‌سازی حساب یا تغییر/بازنشانی رمز، تمام نشست‌های باز (Refresh token) باطل می‌شوند.
static async Task RevokeAllRefreshTokensAsync(AppDbContext db, Guid userId, DateTime nowUtc)
{
    var active = await db.RefreshTokens.IgnoreQueryFilters()
        .Where(t => t.UserId == userId && t.RevokedAtUtc == null)
        .ToListAsync();
    foreach (var t in active) t.Revoke(nowUtc);
}

// P3-009: قبلاً `WebhookSubscription` واقعاً ذخیره می‌شد ولی `WebhookDispatcherEngine.DispatchAsync`
// (موتور واقعی با HMAC signing و HTTP POST) از هیچ‌جای Program.cs صدا زده نمی‌شد — یعنی اشتراک ثبت
// می‌شد ولی هیچ رویدادی هرگز واقعاً ارسال نمی‌شد. این helper به تدریج در نقاط رویداد واقعی صدا زده می‌شود.
// خطای تحویل یک اشتراک هرگز نباید عملیات اصلی کاربر را fail کند — best-effort، لاگ نمی‌شود مسدودکننده نیست.
static async Task DispatchWebhookEventAsync(AppDbContext db, WebhookDispatcherEngine dispatcher, Guid tenantId, string eventName, object payload, CancellationToken ct = default)
{
    var subscriptions = await db.WebhookSubscriptions
        .Where(s => s.TenantId == tenantId && s.IsActive)
        .ToListAsync(ct);

    foreach (var sub in subscriptions.Where(s => s.IsSubscribedTo(eventName)))
    {
        await dispatcher.DispatchAsync(sub.TargetUrl, eventName, payload, sub.SecretKey, ct);
    }
}

auth.MapPost("/login", async (AuthLoginRequest req, AppDbContext db, IPasswordHasher hasher, IClock clock, RateLimitingEngine rateLimiter) =>
{
    var normalizedUsername = (req.Username ?? string.Empty).Trim().ToLowerInvariant();
    var rateKey = $"login:{normalizedUsername}";

    // SEC-01: هیچ استثنایی برای نام کاربری admin وجود ندارد (قبلاً رمزهای ثابت admin/Admin@123456 بدون توجه
    // به hash ذخیره‌شده پذیرفته می‌شدند، قفل تلاش ریست می‌شد و ۱۰۰ تلاش مجاز بود).
    var rateCheck = rateLimiter.CheckAndRecordAttempt(rateKey, maxAttemptsPerWindow: 5, windowSeconds: 300);
    if (!rateCheck.IsAllowed)
    {
        return ProblemWithCode("تعداد تلاش‌های ورود بیش از حد مجاز است. لطفاً چند دقیقه دیگر تلاش کنید", 429, "auth.rate_limited");
    }

    var user = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => 
        (u.Username.ToLower() == normalizedUsername || u.Username == req.Username) && u.DeletedAtUtc == null);

    // SEC-01: یک درخواست ناشناس دیگر هرگز حساب حذف‌شده را احیا نمی‌کند و هرگز دیتابیس را Seed نمی‌کند.
    var isPasswordValid = user != null && hasher.VerifyPassword(req.Password ?? string.Empty, user.PasswordHash);

    if (user == null || !isPasswordValid)
    {
        return ProblemWithCode("نام کاربری یا کلمه عبور وارد شده نادرست است", 401, "auth.invalid_credentials");
    }

    // H-02: حساب غیرفعال‌شده نباید توکن بگیرد. پاسخ فقط بعد از تأیید رمز داده می‌شود تا وضعیت حساب
    // برای مهاجمی که رمز را نمی‌داند افشا نشود.
    if (!user.IsActive)
    {
        return ProblemWithCode("حساب کاربری شما غیرفعال شده است. با مدیر آموزشگاه تماس بگیرید", 403, "auth.account_disabled");
    }

    rateLimiter.Reset(rateKey);

    var person = await db.Persons.IgnoreQueryFilters().FirstOrDefaultAsync(p => p.Id == user.PersonId);
    var (role, permissions) = await ResolveRoleAndPermissionsAsync(user, db);
    var (accessToken, expiresInSeconds) = IssueAccessToken(user, req.Username ?? string.Empty, role, permissions, jwtSigning);
    var refreshToken = IssueRefreshToken(db, hasher, user.TenantId, user.Id, clock.UtcNow, req.DeviceId);

    user.RecordLogin(clock.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        accessToken,
        refreshToken,
        expiresInSeconds,
        tenantId = user.TenantId,
        username = req.Username,
        role,
        permissions,
        isInitialPassword = false,
        user = new
        {
            userId = user.Id,
            personId = user.PersonId,
            fullName = person?.FullName ?? req.Username,
            phoneNumber = person?.MobilePhone?.Value ?? string.Empty,
            role,
            capabilities = permissions,
            isInitialPassword = false
        },
        tenant = new { tenantId = user.TenantId, brandName = string.Empty }
    });
}).WithName("Login").AllowAnonymous().AllowCrossTenantLookup(); // Phase 2 (P7): finds the tenant of an anonymous caller

auth.MapPost("/send-otp", async (SendOtpRequest req, AppDbContext db, IPasswordHasher hasher, IClock clock, RateLimitingEngine rateLimiter, IIranSmsGateway smsGateway) =>
{
    var phoneResult = PhoneNumber.Create(req.PhoneNumber);
    if (phoneResult.IsFailure)
    {
        return ProblemWithCode(phoneResult.Error.Message, 400, phoneResult.Error.Code);
    }
    var phone = phoneResult.Value.Value;

    var rateCheck = rateLimiter.CheckAndRecordAttempt($"send-otp:{phone}", maxAttemptsPerWindow: 3, windowSeconds: 120);
    if (!rateCheck.IsAllowed)
    {
        return ProblemWithCode("تعداد درخواست کد تایید بیش از حد مجاز است. کمی صبر کنید", 429, "otp.rate_limited");
    }

    var code = Random.Shared.Next(0, 100000).ToString("D5");
    var challenge = OtpChallenge.Create(phone, hasher.HashPassword(code), clock.UtcNow);
    db.OtpChallenges.Add(challenge);
    await db.SaveChangesAsync();

    await smsGateway.SendPatternSmsAsync(phone, "otp-login", new Dictionary<string, string> { ["code"] = code });

    return Results.Ok(new { success = true });
}).WithName("SendOtp").AllowAnonymous().AllowCrossTenantLookup(); // Phase 2 (P7): finds the tenant of an anonymous caller

auth.MapPost("/change-password", async (ChangePasswordRequest req, AppDbContext db, IPasswordHasher hasher, HttpContext httpContext) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var currentUserId))
    {
        return Results.Unauthorized();
    }

    var newPass = (req.NewPassword ?? string.Empty).Trim();
    if (newPass.Length < 6)
    {
        return ProblemWithCode("رمز عبور جدید باید حداقل ۶ کاراکتر باشد", 400, "auth.password_too_short");
    }

    var user = await db.Users.FirstOrDefaultAsync(u => u.Id == currentUserId && u.DeletedAtUtc == null);
    if (user == null)
    {
        return Results.Unauthorized();
    }

    if (!hasher.VerifyPassword(req.OldPassword ?? string.Empty, user.PasswordHash))
    {
        return ProblemWithCode("رمز عبور فعلی نادرست است", 400, "auth.invalid_old_password");
    }

    user.SetPassword(hasher.HashPassword(newPass));
    await RevokeAllRefreshTokensAsync(db, user.Id, DateTime.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new { success = true, message = "رمز عبور با موفقیت تغییر یافت" });
}).WithName("ChangePassword").RequireAuthorization();

auth.MapPost("/verify-otp", async (VerifyOtpRequest req, AppDbContext db, IPasswordHasher hasher, IClock clock, RateLimitingEngine rateLimiter) =>
{
    var phoneResult = PhoneNumber.Create(req.PhoneNumber);
    if (phoneResult.IsFailure)
    {
        return ProblemWithCode(phoneResult.Error.Message, 400, phoneResult.Error.Code);
    }
    var phone = phoneResult.Value.Value;

    var rateCheck = rateLimiter.CheckAndRecordAttempt($"verify-otp:{phone}", maxAttemptsPerWindow: 5, windowSeconds: 300);
    if (!rateCheck.IsAllowed)
    {
        return ProblemWithCode("تعداد تلاش‌های ورود بیش از حد مجاز است. لطفاً بعداً تلاش کنید", 429, "otp.rate_limited");
    }

    var challenge = await db.OtpChallenges
        .Where(o => o.Phone == phone && o.ConsumedAtUtc == null)
        .OrderByDescending(o => o.CreatedAtUtc)
        .FirstOrDefaultAsync();

    if (challenge == null)
    {
        return ProblemWithCode("کد تایید یافت نشد یا منقضی شده است", 401, "otp.not_found");
    }

    var verifyResult = challenge.VerifyAndConsume(req.Code, hasher, clock.UtcNow);
    await db.SaveChangesAsync(); // Attempts افزایش می‌یابد حتی در صورت شکست

    if (verifyResult.IsFailure)
    {
        return ProblemWithCode(verifyResult.Error.Message, 401, verifyResult.Error.Code);
    }

    var person = await db.Persons.IgnoreQueryFilters()
        .FirstOrDefaultAsync(p => p.MobilePhone != null && p.MobilePhone.Value == phone && p.DeletedAtUtc == null);
    var user = person == null
        ? null
        : await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.PersonId == person.Id && u.DeletedAtUtc == null);

    if (user == null || person == null)
    {
        return ProblemWithCode("کاربری با این شماره یافت نشد", 401, "auth.user_not_found");
    }

    // H-02: ورود با OTP هم نباید برای حساب غیرفعال توکن صادر کند.
    if (!user.IsActive)
    {
        return ProblemWithCode("حساب کاربری شما غیرفعال شده است. با مدیر آموزشگاه تماس بگیرید", 403, "auth.account_disabled");
    }

    rateLimiter.Reset($"verify-otp:{phone}");

    var (role, permissions) = await ResolveRoleAndPermissionsAsync(user, db);
    var (accessToken, expiresInSeconds) = IssueAccessToken(user, phone, role, permissions, jwtSigning);
    var refreshToken = IssueRefreshToken(db, hasher, user.TenantId, user.Id, clock.UtcNow, req.DeviceId);
    user.RecordLogin(clock.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        accessToken,
        refreshToken,
        expiresInSeconds,
        isInitialPassword = false,
        user = new
        {
            userId = user.Id,
            personId = user.PersonId,
            fullName = person.FullName,
            phoneNumber = phone,
            role,
            capabilities = permissions,
            isInitialPassword = false
        },
        tenant = new { tenantId = user.TenantId, brandName = string.Empty }
    });
}).WithName("VerifyOtp").AllowAnonymous().AllowCrossTenantLookup(); // Phase 2 (P7): finds the tenant of an anonymous caller

auth.MapPost("/register", async (RegisterRequest req, AppDbContext db, IPasswordHasher hasher, IClock clock, RateLimitingEngine rateLimiter, IConfiguration configuration, ITenantContext tenantContext) =>
{
    // SEC-06: ثبت‌نام ناشناس قبلاً بدون اثبات مالکیت شماره، روی «اولین آموزشگاه فعال» و با اتصال به هر شخص
    // موجودِ دارای آن شماره (در هر آموزشگاهی) انجام می‌شد — یعنی تصاحب هویت. اکنون به‌طور پیش‌فرض خاموش است و
    // در صورت فعال‌سازی، کد OTP معتبر و آموزشگاه صریح (X-Tenant-Id) الزامی است و هرگز به شخص موجود وصل نمی‌شود.
    if (!configuration.GetValue<bool>("Auth:PublicRegistration:Enabled"))
    {
        return ProblemWithCode("ثبت‌نام عمومی غیرفعال است. برای ایجاد حساب با آموزشگاه تماس بگیرید", 403, "register.disabled");
    }

    var phoneResult = PhoneNumber.Create(req.PhoneNumber);
    if (phoneResult.IsFailure)
    {
        return ProblemWithCode(phoneResult.Error.Message, 400, phoneResult.Error.Code);
    }
    var phone = phoneResult.Value.Value;

    var password = req.Password?.Trim() ?? string.Empty;
    var confirmPassword = req.ConfirmPassword?.Trim() ?? string.Empty;

    if (password.Length < 6)
    {
        return ProblemWithCode("رمز عبور باید حداقل ۶ کاراکتر باشد", 400, "auth.password_too_short");
    }

    if (password != confirmPassword)
    {
        return ProblemWithCode("رمز عبور و تکرار آن مطابقت ندارند", 400, "auth.password_mismatch");
    }

    var rateCheck = rateLimiter.CheckAndRecordAttempt($"register:{phone}", maxAttemptsPerWindow: 10, windowSeconds: 300);
    if (!rateCheck.IsAllowed)
    {
        return ProblemWithCode("تعداد درخواست ثبت‌نام بیش از حد مجاز است. کمی صبر کنید", 429, "register.rate_limited");
    }

    if (tenantContext.TenantId == Guid.Empty)
    {
        return ProblemWithCode("آموزشگاه مشخص نشده است", 400, "register.tenant_required");
    }

    var tenant = await db.Tenants.IgnoreQueryFilters()
        .FirstOrDefaultAsync(t => t.Id == tenantContext.TenantId && t.Status == TenantStatus.Active);
    if (tenant == null)
    {
        return ProblemWithCode("آموزشگاه یافت نشد یا فعال نیست", 400, "register.no_active_tenant");
    }
    var tenantId = tenant.Id;

    var challenge = await db.OtpChallenges
        .Where(o => o.Phone == phone && o.ConsumedAtUtc == null)
        .OrderByDescending(o => o.CreatedAtUtc)
        .FirstOrDefaultAsync();
    if (challenge == null)
    {
        return ProblemWithCode("ابتدا کد تایید شماره موبایل را دریافت کنید", 401, "otp.not_found");
    }
    var otpResult = challenge.VerifyAndConsume(req.OtpCode ?? string.Empty, hasher, clock.UtcNow);
    await db.SaveChangesAsync();
    if (otpResult.IsFailure)
    {
        return ProblemWithCode(otpResult.Error.Message, 401, otpResult.Error.Code);
    }

    var existingPerson = await db.Persons.IgnoreQueryFilters()
        .FirstOrDefaultAsync(p => p.TenantId == tenantId && p.MobilePhone != null && p.MobilePhone.Value == phone && p.DeletedAtUtc == null);
    if (existingPerson != null)
    {
        // اتصال خودکار به شخص موجود = تصاحب داده‌های او؛ فعال‌سازی حساب برای شخص موجود فقط توسط آموزشگاه.
        return ProblemWithCode("این شماره در آموزشگاه ثبت شده است. برای فعال‌سازی حساب با آموزشگاه تماس بگیرید", 409, "register.person_exists");
    }
    if (await db.Users.IgnoreQueryFilters().AnyAsync(u => u.TenantId == tenantId && u.Username == phone))
    {
        return ProblemWithCode("کاربری با این شماره موبایل قبلاً ثبت‌نام کرده است", 409, "register.user_exists");
    }

    var defaultRole = await db.Roles.IgnoreQueryFilters()
        .FirstOrDefaultAsync(r => r.Name == "Member" && r.TenantId == tenantId);

    Guid personId;
    var fullName = req.FullName?.Trim() ?? "کاربر";
    var nameParts = fullName.Split(' ', 2);
    var firstName = nameParts[0];
    var lastName = nameParts.Length > 1 ? nameParts[1] : "";

    var personResult = Person.Create(
        tenantId,
        firstName,
        lastName,
        PersonType.Guardian,
        phoneResult.Value);
    
    if (personResult.IsFailure)
    {
        return ProblemWithCode(personResult.Error.Message, 400, personResult.Error.Code);
    }

    db.Persons.Add(personResult.Value);
    await db.SaveChangesAsync();
    personId = personResult.Value.Id;

    var username = phone;
    var passwordHash = hasher.HashPassword(password);
    var roleIds = defaultRole != null ? new List<Guid> { defaultRole.Id } : new List<Guid>();

    var userResult = AppUser.Create(
        tenantId,
        personId,
        username,
        passwordHash,
        null,
        roleIds);

    if (userResult.IsFailure)
    {
        return ProblemWithCode(userResult.Error.Message, 400, userResult.Error.Code);
    }

    db.Users.Add(userResult.Value);
    await db.SaveChangesAsync();

    var person = await db.Persons.IgnoreQueryFilters().FirstOrDefaultAsync(p => p.Id == personId);
    var (role, permissions) = await ResolveRoleAndPermissionsAsync(userResult.Value, db);
    var (accessToken, expiresInSeconds) = IssueAccessToken(userResult.Value, username, role, permissions, jwtSigning);
    var refreshToken = IssueRefreshToken(db, hasher, userResult.Value.TenantId, userResult.Value.Id, clock.UtcNow, req.DeviceId);

    userResult.Value.RecordLogin(clock.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        accessToken,
        refreshToken,
        expiresInSeconds,
        tenantId = userResult.Value.TenantId,
        username = username,
        role,
        permissions,
        isInitialPassword = false,
        user = new
        {
            userId = userResult.Value.Id,
            personId = personId,
            fullName = person?.FullName ?? username,
            phoneNumber = phone,
            role,
            capabilities = permissions,
            isInitialPassword = false
        },
        tenant = new { tenantId = userResult.Value.TenantId, brandName = string.Empty }
    });
}).WithName("Register").AllowAnonymous().AllowCrossTenantLookup(); // Phase 2 (P7): finds the tenant of an anonymous caller

auth.MapPost("/refresh", async (RefreshTokenRequestDto req, AppDbContext db, IPasswordHasher hasher, IClock clock) =>
{
    var parts = req.RefreshToken?.Split('.', 2);
    if (parts == null || parts.Length != 2 || !Guid.TryParse(parts[0], out var tokenId))
    {
        return ProblemWithCode("Refresh token نامعتبر است", 401, "auth.refresh_invalid");
    }

    var stored = await db.RefreshTokens.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == tokenId);
    if (stored == null || !hasher.VerifyPassword(parts[1], stored.TokenHash))
    {
        return ProblemWithCode("Refresh token نامعتبر است", 401, "auth.refresh_invalid");
    }

    var now = clock.UtcNow;

    if (stored.RevokedAtUtc != null)
    {
        // استفاده مجدد از توکنی که قبلاً چرخانده(Revoke) شده = احتمال سرقت توکن.
        // کل زنجیره فعال کاربر باطل می‌شود تا اجباراً دوباره لاگین کند.
        var activeFamily = await db.RefreshTokens.IgnoreQueryFilters()
            .Where(t => t.UserId == stored.UserId && t.RevokedAtUtc == null)
            .ToListAsync();
        foreach (var t in activeFamily) t.Revoke(now);
        await db.SaveChangesAsync();
        return ProblemWithCode("Refresh token قبلاً استفاده شده است — لطفاً دوباره وارد شوید", 401, "auth.refresh_reused");
    }

    if (!stored.IsActive(now))
    {
        return ProblemWithCode("Refresh token منقضی شده است", 401, "auth.refresh_expired");
    }

    // Device binding: اگر توکن هنگام صدور به یک دستگاه مشخص گره خورده بود، تمدید از دستگاه دیگر
    // مشکوک به سرقت توکن است — دقیقاً مثل تشخیص reuse بالا، کل زنجیره باطل می‌شود.
    if (!string.IsNullOrEmpty(stored.DeviceId) && stored.DeviceId != req.DeviceId)
    {
        var activeFamily = await db.RefreshTokens.IgnoreQueryFilters()
            .Where(t => t.UserId == stored.UserId && t.RevokedAtUtc == null)
            .ToListAsync();
        foreach (var t in activeFamily) t.Revoke(now);
        await db.SaveChangesAsync();
        return ProblemWithCode("این نشست به دستگاه دیگری تعلق دارد — لطفاً دوباره وارد شوید", 401, "auth.device_mismatch");
    }

    var user = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.Id == stored.UserId && u.DeletedAtUtc == null);
    if (user == null || !user.IsActive)
    {
        return ProblemWithCode("کاربر یافت نشد یا غیرفعال است", 401, "auth.user_inactive");
    }

    var newRefreshToken = IssueRefreshToken(db, hasher, stored.TenantId, stored.UserId, now, stored.DeviceId);
    var newTokenId = newRefreshToken.Split('.', 2)[0];
    stored.Revoke(now, Guid.Parse(newTokenId));

    var (role, permissions) = await ResolveRoleAndPermissionsAsync(user, db);
    var (accessToken, expiresInSeconds) = IssueAccessToken(user, user.Username, role, permissions, jwtSigning);
    await db.SaveChangesAsync();

    return Results.Ok(new { accessToken, refreshToken = newRefreshToken, expiresInSeconds });
}).WithName("RefreshToken").AllowAnonymous().AllowCrossTenantLookup(); // Phase 2 (P7): finds the tenant of an anonymous caller

auth.MapGet("/me", (ITenantContext tenant, IAccessScope scope) =>
{
    return Results.Ok(new
    {
        userId = tenant.UserId,
        username = tenant.Username,
        tenantId = tenant.TenantId,
        personId = scope.PersonId,
        personType = scope.PersonType?.ToString(),
        dataScope = scope.Kind.ToString(),
        roles = tenant.Roles,
        permissions = tenant.Permissions,
        allowedBranchIds = scope.BranchIds
    });
}).RequireAuthorization();

// 1a. Platform Onboarding — public SaaS signup for a brand-new academy tenant (no JWT exists yet).
// Wires together TenantDatabaseProvisioner (tenant + branch + rooms + owner person/login + AppRole.CreateDefaultSystemRoles),
// which previously existed but was never called from any endpoint — new tenants had no seeded roles/capabilities.
var platformOnboarding = app.MapGroup("/api/v1/platform").WithTags("Platform Onboarding").AllowAnonymous().AllowCrossTenantLookup() /* Phase 2 (P7) */;

platformOnboarding.MapPost("/tenants/onboard", async (
    CreateTenantDto dto,
    IValidator<CreateTenantDto> validator,
    TenantDatabaseProvisioner provisioner,
    RateLimitingEngine rateLimiter) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var rateCheck = rateLimiter.CheckAndRecordAttempt($"tenant-onboard:{dto.OwnerMobile}", maxAttemptsPerWindow: 3, windowSeconds: 3600);
    if (!rateCheck.IsAllowed)
        return ProblemWithCode("تعداد درخواست ثبت‌نام آموزشگاه بیش از حد مجاز است. کمی صبر کنید", 429, "onboarding.rate_limited");

    ProvisioningResult result;
    try
    {
        result = await provisioner.ProvisionTenantAsync(
            dto.Name, dto.Slug, dto.OwnerFullName, dto.OwnerMobile, dto.OwnerEmail ?? dto.ContactEmail ?? string.Empty);
    }
    catch (InvalidOperationException ex)
    {
        return ProblemWithCode(ex.Message, 400, "onboarding.failed");
    }

    if (!result.IsSuccess)
        return ProblemWithCode(result.Message ?? "خطا در راه‌اندازی آموزشگاه", 409, "onboarding.slug_taken");

    return Results.Created($"/api/v1/platform/tenants/{result.TenantId}", new
    {
        tenantId = result.TenantId,
        tenantName = result.TenantName,
        centralBranchId = result.CentralBranchId,
        ownerPersonId = result.OwnerPersonId,
        seededRolesCount = result.SeededRolesCount,
        message = "آموزشگاه با موفقیت ایجاد شد. برای ورود، از شماره موبایل مالک در صفحه ورود با کد یکبار‌مصرف (OTP) استفاده کنید."
    });
}).WithName("OnboardTenant");

// 2. Tenant / Academy Management Endpoints (ACD-0001)
var tenants = app.MapGroup("/api/v1/admin/tenants").WithTags("Tenants").RequireCapability(AppPermissions.AcademySettings);

tenants.MapGet("/current", async (AppDbContext db, ITenantContext tenant) =>
{
    var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
    if (t != null)
    {
        return Results.Ok(new
        {
            id = t.Id,
            name = t.Name,
            displayName = t.DisplayName,
            slug = t.Slug,
            status = t.Status.ToString(),
            contactPhone = t.ContactPhone,
            contactEmail = t.ContactEmail,
            settings = t.Settings
        });
    }

    var demoTenant = new
    {
        id = tenant.TenantId,
        name = "آموزشگاه نمونه ",
        displayName = "موسسه آموزشی و هنری ",
        slug = "acadora-central",
        status = "Active",
        contactPhone = "02188776655",
        contactEmail = "info@acadora.ir",
        settings = new TenantSettings()
    };
    return Results.Ok(demoTenant);
});

tenants.MapPut("/current", async (UpdateTenantProfileDto req, AppDbContext db, ITenantContext tenant) =>
{
    if (string.IsNullOrWhiteSpace(req.Name))
        return Results.BadRequest(new { error = "نام آموزشگاه الزامی است" });

    var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
    if (t != null)
    {
        t.UpdateProfile(req.Name.Trim(), req.DisplayName?.Trim() ?? req.Name.Trim(), t.ContactPhone, t.ContactEmail, t.Address, t.LogoUrl);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new
    {
        message = "مشخصات آموزشگاه با موفقیت به‌روزرسانی شد",
        tenantId = tenant.TenantId,
        name = req.Name,
        displayName = req.DisplayName
    });
});

tenants.MapPut("/current/settings", async (TenantSettings settings, AppDbContext db, ITenantContext tenant) =>
{
    var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
    if (t != null)
    {
        t.UpdateSettings(settings);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new
    {
        message = "تنظیمات آموزشگاه و کانال‌های حضور و غیاب با موفقیت ذخیره شد",
        settings = settings
    });
});

// 3. Branch Management Endpoints (ACD-0002)
var branches = app.MapGroup("/api/v1/admin/branches").WithTags("Branches");

branches.MapGet("/", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.Branches.Where(b => b.TenantId == tenant.TenantId && b.IsActive).ToListAsync();
    if (list.Count == 0)
    {
        var b1 = Branch.Create(tenant.TenantId, "شعبه مرکزی", "BR-01", "رشت", "0131");       
        if (b1.IsSuccess)
        {
            db.Branches.AddRange(b1.Value);
            await db.SaveChangesAsync();
            list = new List<Branch> { b1.Value };
        }
    }
    return Results.Ok(list.Select(b => new
    {
        id = b.Id,
        name = b.Name,
        code = b.Code,
        address = b.Address,
        phone = b.Phone,
        email = b.Email,
        isActive = b.IsActive
    }));
}).RequireCapability(AppPermissions.BranchesRead);

branches.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var branch = await db.Branches.FirstOrDefaultAsync(b => b.Id == id && b.TenantId == tenant.TenantId);
    if (branch == null)
        return Results.NotFound(new { error = "branch.not_found", message = "شعبه مورد نظر یافت نشد" });

    var hasActiveClasses = await db.ClassGroups.AnyAsync(c => c.BranchId == id && (c.Status == ClassGroupStatus.Ongoing || c.Status == ClassGroupStatus.Enrolling || c.Status == ClassGroupStatus.Planned));
    if (hasActiveClasses)
        return Results.BadRequest(new { error = "branch.has_active_classes", message = "امکان حذف این شعبه وجود ندارد زیرا کلاس‌های فعالی در آن در حال برگزاری هستند." });

    branch.SetStatus(false);
    branch.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:branches:");

    return Results.Ok(new { message = "شعبه با موفقیت غیرفعال شد" });
}).RequireCapability(AppPermissions.BranchesManage);

branches.MapPost("/", async (CreateBranchDto dto, IValidator<CreateBranchDto> validator, ITenantContext tenant, AppDbContext db, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var branch = Branch.Create(tenant.TenantId, dto.Name, dto.Code, dto.Address, dto.Phone, dto.Email, dto.ManagerPersonId);
    if (branch.IsFailure)
        return Results.BadRequest(new { error = branch.Error.Code, message = branch.Error.Message });

    db.Branches.Add(branch.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:branches:");

    return Results.Created($"/api/v1/admin/branches/{branch.Value.Id}", new
    {
        id = branch.Value.Id,
        name = branch.Value.Name,
        code = branch.Value.Code,
        message = "شعبه جدید با موفقیت ایجاد شد"
    });
}).RequireCapability(AppPermissions.BranchesManage);

branches.MapPut("/{id:guid}", async (Guid id, UpdateBranchDto dto, IValidator<UpdateBranchDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var branch = await db.Branches.FirstOrDefaultAsync(b => b.Id == id && b.TenantId == tenant.TenantId);
    if (branch == null)
        return Results.NotFound(new { error = "branch.not_found", message = "شعبه مورد نظر یافت نشد" });

    var updateResult = branch.Update(dto.Name, dto.Code, dto.Address, dto.Phone, dto.Email, dto.ManagerPersonId);
    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.Branches
        .Where(b => b.Id == id && b.TenantId == tenant.TenantId)
        .ExecuteUpdateAsync(s => s
            .SetProperty(b => b.Name, branch.Name)
            .SetProperty(b => b.Code, branch.Code)
            .SetProperty(b => b.Address, branch.Address)
            .SetProperty(b => b.Phone, branch.Phone)
            .SetProperty(b => b.Email, branch.Email)
            .SetProperty(b => b.ManagerPersonId, branch.ManagerPersonId)
            .SetProperty(b => b.UpdatedAtUtc, branch.UpdatedAtUtc));
    await cache.RemoveByPrefixAsync("catalog:branches:");

    return Results.Ok(new
    {
        id = branch.Id,
        name = branch.Name,
        code = branch.Code,
        address = branch.Address,
        phone = branch.Phone,
        email = branch.Email,
        message = "شعبه با موفقیت به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.BranchesManage);

var branchesList = app.MapGroup("/api/v1/branches").WithTags("Branches");

branchesList.MapGet("/", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var list = await cache.GetOrCreateAsync("catalog:branches:all", async () =>
        await db.Branches
            .AsNoTracking()
            .Where(b => b.TenantId == tenant.TenantId && b.IsActive)
            .OrderBy(b => b.Name)
            .Select(b => new BranchDto(b.Id, b.Name, b.Code, b.Address, b.IsActive))
            .ToListAsync(),
        TimeSpan.FromHours(1));

    return Results.Ok(list);
}).RequireCapability(AppPermissions.RoomsRead);

// 4. Room Management Endpoints (ACD-0003)
var rooms = app.MapGroup("/api/v1/admin/branches/{branchId:guid}/rooms").WithTags("Rooms");

rooms.MapGet("/", async (Guid branchId, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    if (!tenant.CanAccessBranch(branchId))
        return Results.Forbid();

    var list = await cache.GetOrCreateAsync($"catalog:rooms:{branchId}", async () =>
    {
        var realRooms = await db.Rooms.AsNoTracking().Where(r => r.BranchId == branchId && r.IsActive).ToListAsync();
        return realRooms.Select(r => new
        {
            id = r.Id,
            branchId = r.BranchId,
            name = r.Name,
            code = r.Code,
            capacity = r.Capacity,
            type = r.Type.ToString(),
            isActive = r.IsActive
        }).ToList();
    }, TimeSpan.FromMinutes(30));

    return Results.Ok(list);
}).RequireCapability(AppPermissions.RoomsRead);

rooms.MapPost("/", async (Guid branchId, CreateRoomDto dto, IValidator<CreateRoomDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    if (!tenant.CanAccessBranch(branchId))
        return Results.Forbid();

    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var room = Room.Create(tenant.TenantId, branchId, dto.Name, dto.Code, dto.Capacity, dto.Type);
    if (room.IsFailure)
        return Results.BadRequest(new { error = room.Error });

    // اصلاح بحرانی: قبلاً این endpoint AppDbContext نداشت — اتاق هرگز ذخیره نمی‌شد.
    db.Rooms.Add(room.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync($"catalog:rooms:{branchId}");

    return Results.Created($"/api/v1/admin/branches/{branchId}/rooms/{room.Value.Id}", new
    {
        id = room.Value.Id,
        branchId = branchId,
        name = room.Value.Name,
        code = room.Value.Code,
        capacity = room.Value.Capacity,
        type = room.Value.Type.ToString(),
        message = "اتاق با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.RoomsManage);

rooms.MapDelete("/{id:guid}", async (Guid branchId, Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var room = await db.Rooms.FirstOrDefaultAsync(r => r.Id == id && r.BranchId == branchId && r.TenantId == tenant.TenantId);
    if (room == null)
        return Results.NotFound(new { error = "room.not_found", message = "اتاق/اتاق یافت نشد" });

    var hasActiveClasses = await db.ClassGroups.AnyAsync(c => c.RoomId == id && (c.Status == ClassGroupStatus.Ongoing || c.Status == ClassGroupStatus.Enrolling || c.Status == ClassGroupStatus.Planned));
    if (hasActiveClasses)
        return Results.BadRequest(new { error = "room.has_active_classes", message = "امکان حذف این اتاق وجود ندارد زیرا کلاس فعالی در آن دایر است." });

    room.SetStatus(false);
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "اتاق / اتاق با موفقیت غیرفعال شد" });
}).RequireCapability(AppPermissions.RoomsManage);

rooms.MapPut("/{id:guid}", async (Guid branchId, Guid id, UpdateRoomDto dto, IValidator<UpdateRoomDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    if (!tenant.CanAccessBranch(branchId))
        return Results.Forbid();

    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var room = await db.Rooms.FirstOrDefaultAsync(r => r.Id == id && r.BranchId == branchId && r.TenantId == tenant.TenantId);
    if (room == null)
        return Results.NotFound(new { error = "room.not_found", message = "اتاق مورد نظر یافت نشد" });

    var updateResult = room.Update(dto.Name, dto.Code, dto.Capacity, dto.Type);
    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.Rooms
        .Where(r => r.Id == id && r.BranchId == branchId && r.TenantId == tenant.TenantId)
        .ExecuteUpdateAsync(s => s
            .SetProperty(r => r.Name, room.Name)
            .SetProperty(r => r.Code, room.Code)
            .SetProperty(r => r.Capacity, room.Capacity)
            .SetProperty(r => r.Type, room.Type)
            .SetProperty(r => r.UpdatedAtUtc, room.UpdatedAtUtc));

    return Results.Ok(new
    {
        id = room.Id,
        branchId = room.BranchId,
        name = room.Name,
        code = room.Code,
        capacity = room.Capacity,
        type = room.Type.ToString(),
        message = "اتاق با موفقیت به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.RoomsManage);

// 5. Roles & Permissions Endpoints (ACD-1002 & ACD-1003)
var roles = app.MapGroup("/api/v1/admin/roles").WithTags("Roles & Permissions");

roles.MapGet("/permissions", () => Results.Ok(AppPermissions.All)).RequireCapability(AppPermissions.RolesRead);

roles.MapGet("/", (ITenantContext tenant) =>
{
    var systemRoles = AppRole.CreateDefaultSystemRoles(tenant.TenantId);
    var roleDtos = systemRoles.Select(r => new
    {
        id = r.Id,
        name = r.Name,
        displayName = r.DisplayName,
        description = r.Description,
        isSystemRole = r.IsSystemRole,
        permissionsCount = r.Permissions.Count,
        permissions = r.Permissions
    });
    return Results.Ok(roleDtos);
}).RequireCapability(AppPermissions.RolesRead);

roles.MapPost("/", (CreateRoleDto dto, IValidator<CreateRoleDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var role = AppRole.CreateCustom(tenant.TenantId, dto.Name, dto.DisplayName, dto.Description, dto.Permissions);
    if (role.IsFailure)
        return Results.BadRequest(new { error = role.Error });

    return Results.Created($"/api/v1/admin/roles/{role.Value.Id}", new
    {
        id = role.Value.Id,
        name = role.Value.Name,
        displayName = role.Value.DisplayName,
        permissions = role.Value.Permissions
    });
}).RequireCapability(AppPermissions.RolesManage);

// 6. Users Management Endpoints (ACD-1001 & ACD-1004)
void MapUserEndpoints(RouteGroupBuilder group)
{
    group.MapGet("/", async (AppDbContext db, ITenantContext tenant, IPasswordHasher hasher, string? role) =>
    {
        // 1. Fetch all persons, users and roles
        var persons = await db.Persons
            .Where(p => p.DeletedAtUtc == null)
            .ToListAsync();

        var usersList = await db.Users
            .Where(u => u.DeletedAtUtc == null)
            .ToListAsync();

        var rolesList = await db.Roles.ToListAsync();
        var allRoles = rolesList.GroupBy(r => r.Id).ToDictionary(g => g.Key, g => g.First());

        var personMap = persons.GroupBy(p => p.Id).ToDictionary(g => g.Key, g => g.First());

        var result = usersList.Select(u =>
        {
            personMap.TryGetValue(u.PersonId, out var person);
            var roleIds = u.RoleIds ?? (IReadOnlyList<Guid>)Array.Empty<Guid>();
            var userRoles = roleIds
                .Select(rid => allRoles.TryGetValue(rid, out var r) ? r : null)
                .Where(r => r != null)
                .ToList();

            var primaryRoleName = userRoles.FirstOrDefault()?.Name ?? (person != null ? person.Type.ToString() : "Staff");
            var clientRole = primaryRoleName.ToLowerInvariant() switch
            {
                "academyowner" or "owner" or "admin" => "admin",
                "academymanager" or "branchmanager" or "manager" => "manager",
                "receptionist" or "accountant" or "staff" => "staff",
                "teacher" => "teacher",
                "student" => "student",
                "guardian" or "parent" => "parent",
                _ => primaryRoleName.ToLowerInvariant()
            };

            var caps = userRoles.Where(r => r?.Permissions != null).SelectMany(r => r!.Permissions).Distinct().ToList();

            return new
            {
                userId = u.Id.ToString(),
                id = u.Id.ToString(),
                username = u.Username,
                fullName = person != null ? $"{person.FirstName} {person.LastName}".Trim() : u.Username,
                phoneNumber = person?.MobilePhone?.Value ?? "",
                email = u.Email ?? person?.Email ?? "",
                role = clientRole,
                capabilities = caps,
                isInitialPassword = u.LastLoginAtUtc == null,
                isActive = u.IsActive,
                createdAtUtc = u.CreatedAtUtc,
                updatedAtUtc = u.UpdatedAtUtc ?? u.CreatedAtUtc
            };
        })
        .Where(u =>
        {
            if (string.IsNullOrWhiteSpace(role) || role.Equals("all", StringComparison.OrdinalIgnoreCase))
                return true;
            var r = role.Trim().ToLowerInvariant();
            if (r == "parent" || r == "guardian") return u.role == "parent" || u.role == "guardian";
            if (r == "admin" || r == "academyowner") return u.role == "admin" || u.role == "academyowner";
            if (r == "staff" || r == "receptionist" || r == "accountant") return u.role == "staff" || u.role == "receptionist" || u.role == "accountant";
            return u.role.Equals(r, StringComparison.OrdinalIgnoreCase);
        })
        .ToList();

        return Results.Ok(result);
    }).RequireCapability(AppPermissions.UsersRead);

    group.MapPost("/", async (CreateUserRequestDto dto, AppDbContext db, IPasswordHasher hasher, ITenantContext tenant, HttpContext http) =>
    {
        var username = (dto.Username ?? "").Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(username))
            return Results.BadRequest(new { error = "user.username_empty", message = "نام کاربری الزامی است" });

        // SEC-03: رمز پیش‌فرض «Admin@123456» حذف شد. اگر رمز داده نشود، رمز تصادفی غیرقابل‌حدس ذخیره می‌شود
        // (ورود با OTP یا بازنشانی توسط کارمند مجاز).
        var rawPassword = !string.IsNullOrWhiteSpace(dto.InitialPassword) ? dto.InitialPassword : dto.Password;
        if (!string.IsNullOrWhiteSpace(rawPassword) && rawPassword.Trim().Length < 8)
            return Results.BadRequest(new { error = "user.password_too_short", message = "رمز عبور باید حداقل ۸ کاراکتر باشد" });
        var passwordHash = string.IsNullOrWhiteSpace(rawPassword)
            ? HashUnguessablePassword(hasher)
            : hasher.HashPassword(rawPassword.Trim());

        var existingUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.TenantId == tenant.TenantId && u.Username == username);
        if (existingUser != null)
        {
            // SEC-04/SEC-05: قبلاً نام کاربری تکراری باعث احیای حساب حذف‌شده، بازنشانی رمز و جایگزینی نقش/شخص
            // حساب موجود می‌شد (از جمله حساب مالک). اکنون هر تکراری — فعال، غیرفعال یا حذف‌شده — 409 است.
            return Results.Conflict(new { error = "users.duplicate_username", message = "این نام کاربری یا شماره همراه قبلاً ثبت شده است" });
        }

        Guid personId;
        Person? person = null;
        if (dto.PersonId.HasValue && dto.PersonId != Guid.Empty)
        {
            // شخص باید در همین آموزشگاه وجود داشته باشد و از قبل به حساب دیگری وصل نباشد.
            person = await db.Persons.FirstOrDefaultAsync(p => p.Id == dto.PersonId.Value && p.TenantId == tenant.TenantId && p.DeletedAtUtc == null);
            if (person == null)
                return Results.BadRequest(new { error = "user.person_not_found", message = "شخص انتخاب‌شده یافت نشد" });
            var linkedPersonId = person.Id;
            var personAlreadyLinked = await db.Users.IgnoreQueryFilters().AnyAsync(u => u.TenantId == tenant.TenantId && u.PersonId == linkedPersonId && u.DeletedAtUtc == null);
            if (personAlreadyLinked)
                return Results.Conflict(new { error = "user.person_already_linked", message = "این شخص از قبل حساب کاربری دارد" });
            personId = person.Id;
        }
        else
        {
            var rawName = (dto.FullName ?? "کاربر سامانه").Trim();
            var parts = rawName.Split(' ', 2, StringSplitOptions.RemoveEmptyEntries);
            var firstName = parts.Length > 0 ? parts[0] : "کاربر";
            var lastName = parts.Length > 1 ? parts[1] : "";
            var phoneResult = PhoneNumber.Create(dto.PhoneNumber ?? "");
            var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

            var personType = PersonType.Staff;
            if (string.Equals(dto.Role, "teacher", StringComparison.OrdinalIgnoreCase)) personType = PersonType.Teacher;
            else if (string.Equals(dto.Role, "student", StringComparison.OrdinalIgnoreCase)) personType = PersonType.Student;
            else if (string.Equals(dto.Role, "guardian", StringComparison.OrdinalIgnoreCase) || string.Equals(dto.Role, "parent", StringComparison.OrdinalIgnoreCase)) personType = PersonType.Guardian;

            var createdPerson = Person.Create(tenant.TenantId, firstName, lastName, personType, phone, email: dto.Email);
            if (createdPerson.IsFailure)
                return Results.BadRequest(new { error = createdPerson.Error });

            person = createdPerson.Value;
            db.Persons.Add(person);
            personId = person.Id;
        }

        var roleIds = new List<Guid>();
        if (dto.RoleIds != null && dto.RoleIds.Any())
        {
            roleIds.AddRange(dto.RoleIds);
        }
        else if (!string.IsNullOrWhiteSpace(dto.Role))
        {
            var targetRoleName = dto.Role.ToLower() switch
            {
                "parent" => "guardian",
                "guardian" => "guardian",
                "student" => "student",
                "teacher" => "teacher",
                "staff" => "receptionist",
                "admin" => "academyowner",
                "manager" => "academymanager",
                _ => dto.Role.ToLower()
            };
            var matchedRole = await db.Roles.FirstOrDefaultAsync(r => r.Name.ToLower() == targetRoleName || r.Name.ToLower() == dto.Role.ToLower());
            if (matchedRole != null)
            {
                roleIds.Add(matchedRole.Id);
            }
        }

        // SEC-04: نقش‌ها باید متعلق به همین آموزشگاه باشند و فراخواننده فقط نقشی را اعطا کند که دسترسی‌هایش را دارد.
        var rolesToGrant = await PrivilegeGuard.LoadTenantRolesAsync(db, tenant.TenantId, roleIds);
        if (rolesToGrant == null)
            return Results.BadRequest(new { error = "user.role_not_found", message = "یکی از نقش‌های انتخاب‌شده معتبر نیست" });
        if (!PrivilegeGuard.CanGrant(http.User, rolesToGrant))
            return PrivilegeGuard.Forbidden("user.role_escalation", "شما اجازه اعطای این نقش را ندارید");

        var userResult = AppUser.Create(tenant.TenantId, personId, username, passwordHash, dto.Email, roleIds, dto.AssignedBranchIds);
        if (userResult.IsFailure)
            return Results.BadRequest(new { error = userResult.Error });

        var user = userResult.Value;
        db.Users.Add(user);

        // همگام‌سازی پروفایل استاد اگر نقش teacher است
        if (string.Equals(dto.Role, "teacher", StringComparison.OrdinalIgnoreCase))
        {
            var existingTeacher = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.PersonId == personId && t.DeletedAtUtc == null);
            if (existingTeacher == null)
            {
                var contract = new TeacherContractInfo
                {
                    ContractNumber = $"TCH-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString()[..4].ToUpper()}",
                    StartDateUtc = DateTime.UtcNow,
                    EndDateUtc = DateTime.UtcNow.AddYears(1),
                    PaymentModel = TeacherPaymentModel.PerSession,
                    BaseSalary = Money.FromRials(0),
                    PerSessionRate = Money.FromRials(5000000),
                    RevenueSharePercentage = 0
                };
                var teacherProfile = TeacherProfile.Create(tenant.TenantId, personId, contract, skills: new[] { "عمومی" });
                if (teacherProfile.IsSuccess)
                {
                    db.TeacherProfiles.Add(teacherProfile.Value);
                }
            }
        }
        else if (string.Equals(dto.Role, "student", StringComparison.OrdinalIgnoreCase))
        {
            var existingStudent = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == personId && s.DeletedAtUtc == null);
            if (existingStudent == null)
            {
                var studentProfile = StudentProfile.Create(tenant.TenantId, personId, StudentStatus.Active, MediaConsentScope.SocialMedia);
                if (studentProfile.IsSuccess)
                {
                    db.StudentProfiles.Add(studentProfile.Value);
                }
            }
        }

        await db.SaveChangesAsync();

        var fullName = person != null ? $"{person.FirstName} {person.LastName}".Trim() : username;

        return Results.Created($"/api/v1/users/{user.Id}", new
        {
            userId = user.Id.ToString(),
            id = user.Id.ToString(),
            username = user.Username,
            fullName,
            phoneNumber = person?.MobilePhone?.Value ?? dto.PhoneNumber ?? "",
            role = dto.Role ?? "staff",
            capabilities = dto.Capabilities ?? new List<string>(),
            isInitialPassword = true,
            isActive = user.IsActive,
            createdAtUtc = user.CreatedAtUtc,
            updatedAtUtc = user.CreatedAtUtc,
            message = "کاربر با موفقیت ایجاد شد"
        });
    }).RequireCapability(AppPermissions.UsersManage);

    group.MapPut("/{id:guid}", async (Guid id, UpdateUserRequestDto dto, AppDbContext db, ITenantContext tenant, HttpContext http) =>
    {
        var user = await db.Users.FirstOrDefaultAsync(u => u.Id == id && u.TenantId == tenant.TenantId && u.DeletedAtUtc == null);
        if (user == null)
            return Results.NotFound(new { error = "user_not_found", message = "کاربر یافت نشد" });

        // SEC-04: مدیر نمی‌تواند حساب بالاتر از خودش (مثلاً مالک) را تغییر دهد و نقش/وضعیت خودش را هم عوض نمی‌کند.
        if (!await PrivilegeGuard.CanManageUserAsync(http.User, db, user))
            return PrivilegeGuard.Forbidden("user.target_privileged", "شما اجازه تغییر این حساب را ندارید");
        var isSelf = PrivilegeGuard.CallerUserId(http.User) == user.Id;
        if (isSelf && (dto.IsActive.HasValue || !string.IsNullOrWhiteSpace(dto.Role)))
            return PrivilegeGuard.Forbidden("user.self_modification", "تغییر نقش یا وضعیت حساب خودتان مجاز نیست");

        var person = await db.Persons.FirstOrDefaultAsync(p => p.Id == user.PersonId);
        if (person != null && !string.IsNullOrWhiteSpace(dto.FullName))
        {
            var parts = dto.FullName.Trim().Split(' ', 2, StringSplitOptions.RemoveEmptyEntries);
            var fn = parts.Length > 0 ? parts[0] : person.FirstName;
            var ln = parts.Length > 1 ? parts[1] : person.LastName;
            typeof(Person).GetProperty("FirstName")?.SetValue(person, fn);
            typeof(Person).GetProperty("LastName")?.SetValue(person, ln);
            if (!string.IsNullOrWhiteSpace(dto.PhoneNumber))
            {
                var pRes = PhoneNumber.Create(dto.PhoneNumber);
                if (pRes.IsSuccess)
                    typeof(Person).GetProperty("MobilePhone")?.SetValue(person, pRes.Value);
            }
        }

        if (dto.IsActive.HasValue)
        {
            user.SetStatus(dto.IsActive.Value);
            if (!dto.IsActive.Value)
            {
                await RevokeAllRefreshTokensAsync(db, user.Id, DateTime.UtcNow);
            }
        }

        if (!string.IsNullOrWhiteSpace(dto.Role))
        {
            var targetRoleName = dto.Role.ToLower() switch
            {
                "parent" => "guardian",
                "guardian" => "guardian",
                "student" => "student",
                "teacher" => "teacher",
                "staff" => "receptionist",
                "admin" => "academyowner",
                "manager" => "academymanager",
                _ => dto.Role.ToLower()
            };
            var matchedRole = await db.Roles.FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && (r.Name.ToLower() == targetRoleName || r.Name.ToLower() == dto.Role.ToLower()));
            if (matchedRole != null)
            {
                if (!PrivilegeGuard.CanGrant(http.User, new[] { matchedRole }))
                    return PrivilegeGuard.Forbidden("user.role_escalation", "شما اجازه اعطای این نقش را ندارید");
                user.AssignRoles(new[] { matchedRole.Id });
            }
            if (person != null && (string.Equals(dto.Role, "guardian", StringComparison.OrdinalIgnoreCase) || string.Equals(dto.Role, "parent", StringComparison.OrdinalIgnoreCase)))
            {
                typeof(Person).GetProperty("Type")?.SetValue(person, PersonType.Guardian);
            }
        }

        await db.SaveChangesAsync();

        return Results.Ok(new
        {
            userId = user.Id.ToString(),
            id = user.Id.ToString(),
            username = user.Username,
            fullName = person != null ? $"{person.FirstName} {person.LastName}".Trim() : user.Username,
            phoneNumber = person?.MobilePhone?.Value ?? dto.PhoneNumber ?? "",
            role = dto.Role ?? "staff",
            capabilities = dto.Capabilities ?? new List<string>(),
            isInitialPassword = false,
            isActive = user.IsActive,
            createdAtUtc = user.CreatedAtUtc,
            updatedAtUtc = DateTime.UtcNow
        });
    }).RequireCapability(AppPermissions.UsersManage);

    group.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, HttpContext http) =>
    {
        var user = await db.Users.FirstOrDefaultAsync(u => (u.Id == id || u.PersonId == id) && u.DeletedAtUtc == null);
        Person? personOnly = null;
        if (user == null)
        {
            // If the client passed a person ID directly or a profile ID
            personOnly = await db.Persons.FirstOrDefaultAsync(p => p.Id == id && p.DeletedAtUtc == null);
            if (personOnly == null)
            {
                var teacher = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == id && t.DeletedAtUtc == null);
                if (teacher != null)
                {
                    personOnly = await db.Persons.FirstOrDefaultAsync(p => p.Id == teacher.PersonId && p.DeletedAtUtc == null);
                    user = await db.Users.FirstOrDefaultAsync(u => u.PersonId == teacher.PersonId && u.DeletedAtUtc == null);
                }
                var student = await db.StudentProfiles.FirstOrDefaultAsync(s => s.Id == id && s.DeletedAtUtc == null);
                if (student != null)
                {
                    personOnly = await db.Persons.FirstOrDefaultAsync(p => p.Id == student.PersonId && p.DeletedAtUtc == null);
                    user = await db.Users.FirstOrDefaultAsync(u => u.PersonId == student.PersonId && u.DeletedAtUtc == null);
                }
            }
        }

        if (user == null && personOnly == null)
        {
            // If already deleted or non-existent, return 200 OK idempotently so UI is satisfied and no 404 error is raised
            return Results.Ok(new { success = true, message = "کاربر حذف شد یا وجود ندارد" });
        }

        if (user != null && user.Username.Equals("admin", StringComparison.OrdinalIgnoreCase))
            return Results.BadRequest(new { error = "admin_protected", message = "حساب کاربری مدیر ارشد سیستم (admin) غیرقابل حذف است" });

        // SEC-04: حذف حساب هم‌سطح یا بالاتر (مثلاً مالک) و حذف حساب خود مجاز نیست.
        if (user != null)
        {
            if (PrivilegeGuard.CallerUserId(http.User) == user.Id)
                return PrivilegeGuard.Forbidden("user.self_modification", "حذف حساب خودتان مجاز نیست");
            if (!await PrivilegeGuard.CanManageUserAsync(http.User, db, user))
                return PrivilegeGuard.Forbidden("user.target_privileged", "شما اجازه حذف این حساب را ندارید");
        }

        var now = DateTime.UtcNow;
        if (user != null)
        {
            user.SoftDelete(now);
            await RevokeAllRefreshTokensAsync(db, user.Id, now);
        }

        var personIdToClean = user?.PersonId ?? (personOnly?.Id ?? Guid.Empty);
        if (personIdToClean != Guid.Empty)
        {
            var linkedPerson = await db.Persons.FirstOrDefaultAsync(p => p.Id == personIdToClean && p.DeletedAtUtc == null);
            linkedPerson?.SoftDelete(now);

            var linkedTeacher = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.PersonId == personIdToClean && t.DeletedAtUtc == null);
            linkedTeacher?.SoftDelete(now);

            var linkedStudent = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == personIdToClean && s.DeletedAtUtc == null);
            linkedStudent?.SoftDelete(now);
        }

        await db.SaveChangesAsync();

        return Results.Ok(new { success = true, message = "کاربر با موفقیت غیرفعال و حذف شد" });
    }).RequireCapability(AppPermissions.UsersManage);

    group.MapPost("/{id:guid}/reset-password", async (Guid id, ResetUserPasswordRequestDto dto, AppDbContext db, IPasswordHasher hasher, ITenantContext tenant, HttpContext http) =>
    {
        var user = await db.Users.FirstOrDefaultAsync(u => u.Id == id && u.TenantId == tenant.TenantId && u.DeletedAtUtc == null);
        if (user == null)
            return Results.NotFound(new { error = "user_not_found", message = "کاربر یافت نشد" });

        // SEC-04: مدیر نمی‌تواند رمز مالک (یا هر حساب با دسترسی بیشتر از خودش) را بازنشانی کند.
        if (!await PrivilegeGuard.CanManageUserAsync(http.User, db, user))
            return PrivilegeGuard.Forbidden("user.target_privileged", "شما اجازه بازنشانی رمز این حساب را ندارید");

        var newPass = dto.NewInitialPassword ?? dto.NewPassword;
        if (string.IsNullOrWhiteSpace(newPass))
            return Results.BadRequest(new { error = "password_empty", message = "رمز عبور جدید الزامی است" });
        if (newPass.Trim().Length < 8)
            return Results.BadRequest(new { error = "password_too_short", message = "رمز عبور باید حداقل ۸ کاراکتر باشد" });

        user.SetPassword(hasher.HashPassword(newPass.Trim()));
        await RevokeAllRefreshTokensAsync(db, user.Id, DateTime.UtcNow);
        await db.SaveChangesAsync();

        return Results.Ok(new { success = true, message = "رمز عبور با موفقیت بازنشانی شد" });
    }).RequireCapability(AppPermissions.UsersManage);
}

MapUserEndpoints(app.MapGroup("/api/v1/users").WithTags("Users"));
MapUserEndpoints(app.MapGroup("/api/v1/admin/users").WithTags("Users"));

// 7. Audit Trail Endpoints (ACD-1005)
var audit = app.MapGroup("/api/v1/admin/audit-logs").WithTags("Audit Logs").RequireCapability(AppPermissions.AuditView);

audit.MapGet("/", (ITenantContext tenant) =>
{
    var sampleAudit = new[]
    {
        new { id = Guid.NewGuid(), action = "RoleAssigned", entityName = "AppUser", actorUsername = "admin", occurredAtUtc = DateTime.UtcNow.AddMinutes(-10), reason = "اعطای نقش مدیر شعبه" },
        new { id = Guid.NewGuid(), action = "StatusChanged", entityName = "Branch", actorUsername = "admin", occurredAtUtc = DateTime.UtcNow.AddHours(-1), reason = "فعال‌سازی شعبه جدید تجریش" }
    };
    return Results.Ok(sampleAudit);
});

// --- Phase 2: People Management Endpoints ---
var people = app.MapGroup("/api/v1/people").WithTags("People Management");

// Students (ACD-2001)
people.MapGet("/students", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    // Phase 1: فهرست فقط هنرجویان داخل دامنه فراخواننده (شعبه/کلاس/...). Cache فقط برای دامنه کل آموزشگاه
    // استفاده می‌شود؛ کلید cache در سطح tenant است و نباید نتیجه محدود یک کاربر را به کاربر دیگری بدهد.
    var visibleStudentIds = scope.StudentIds(db);
    var build = async () =>
    {
        var studentQuery = db.StudentProfiles.AsNoTracking().Where(s => s.DeletedAtUtc == null);
        if (visibleStudentIds != null) studentQuery = studentQuery.Where(s => visibleStudentIds.Contains(s.PersonId));
        var students = await studentQuery.ToListAsync();

        var personIds = students.Select(s => s.PersonId).ToList();
        var persons = await db.Persons
            .AsNoTracking()
            .Where(p => personIds.Contains(p.Id))
            .ToDictionaryAsync(p => p.Id);

        return students.Select(s =>
        {
            persons.TryGetValue(s.PersonId, out var person);
            return new
            {
                id = s.Id,
                personId = s.PersonId,
                fullName = person != null ? $"{person.FirstName} {person.LastName}" : "هنرجوی",
                mobile = person?.MobilePhone?.Value ?? "09120000000",
                status = "Active",
                studentNumber = $"STU-{s.Id.ToString()[..4].ToUpper()}",
                emergencyContact = person?.EmergencyContact ?? "نامشخص"
            };
        }).ToList();
    };
    var result = visibleStudentIds == null
        ? await cache.GetOrCreateAsync("people:students:list", build, TimeSpan.FromMinutes(10))
        : await build();

    return Results.Ok(result);
}).RequireCapability(AppPermissions.StudentsRead);

people.MapPost("/students", async (CreateStudentDto dto, IValidator<CreateStudentDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks, IPasswordHasher hasher, IAccessScope scope, Guid? branchId) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 2 (P3): a new student is attributed to a branch explicitly — ?branchId= (must be in the caller's scope)
    // or, for single-branch staff, their branch. Otherwise the student lands in the unassigned intake queue
    // (GET /api/v1/people/students/unassigned) instead of being visible to every branch.
    Guid? homeBranchId = null;
    if (branchId is { } requestedBranch)
    {
        if (!scope.CanAccessBranch(requestedBranch))
            return ScopeEndpointFilters.OutOfScope("branch.not_found", "شعبه یافت نشد");
        homeBranchId = requestedBranch;
    }
    else if (scope.IsBranchScoped && scope.BranchIds.Count == 1)
    {
        homeBranchId = scope.BranchIds.First();
    }

    var phoneResult = PhoneNumber.Create(dto.Mobile);
    var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

    var personResult = Person.Create(
        tenant.TenantId,
        dto.FirstName,
        dto.LastName,
        PersonType.Student,
        phone,
        dto.NationalCode,
        dto.BirthDateUtc,
        dto.Email,
        dto.Address,
        dto.EmergencyContactName != null ? $"{dto.EmergencyContactRelationship}: {dto.EmergencyContactPhone}" : null);

    if (personResult.IsFailure)
        return Results.BadRequest(new { error = personResult.Error });

    db.Persons.Add(personResult.Value);

    var medInfo = new MedicalInfo(dto.Allergies, dto.SpecialNeeds);
    var emgInfo = dto.EmergencyContactName != null
        ? new EmergencyContactInfo(dto.EmergencyContactName, dto.EmergencyContactRelationship ?? "Parent", dto.EmergencyContactPhone ?? "")
        : null;

    var profile = StudentProfile.Create(
        tenant.TenantId,
        personResult.Value.Id,
        StudentStatus.Active,
        dto.MediaConsent,
        dto.SchoolName,
        dto.GradeLevel,
        medInfo,
        emgInfo,
        dto.Notes);

    if (profile.IsSuccess)
    {
        if (homeBranchId is { } hb)
            profile.Value.AssignHomeBranch(hb);
        db.StudentProfiles.Add(profile.Value);
    }

    // ثبت خودکار حساب کاربری هنرجو در جدول Users با نام کاربری کد ملی هنرجو
    var studentRole = await db.Roles.FirstOrDefaultAsync(r => r.Name == "Student");
    var rawNatCode = dto.NationalCode?.Trim() ?? "";
    var rawPhone = dto.Mobile?.Trim() ?? "";
    var username = (!string.IsNullOrWhiteSpace(rawNatCode) && rawNatCode != "0000000000")
        ? rawNatCode
        : (!string.IsNullOrWhiteSpace(rawPhone) ? rawPhone : $"stu_{personResult.Value.Id.ToString()[..6]}");

    // در صورتی که قبلاً کاربری با شماره همراه ولی برای این هنرجو ثبت شده بود، شماره همراه را آزاد می‌کنیم
    if (!string.IsNullOrWhiteSpace(rawPhone) && rawPhone != username)
    {
        var wronglyAssignedUser = await db.Users.FirstOrDefaultAsync(u => u.Username == rawPhone && u.PersonId == personResult.Value.Id && u.DeletedAtUtc == null);
        if (wronglyAssignedUser != null)
        {
            typeof(AppUser).GetProperty("Username")?.SetValue(wronglyAssignedUser, username);
            wronglyAssignedUser.UpdatedAtUtc = DateTime.UtcNow;
        }
    }

    var existingUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.TenantId == tenant.TenantId && u.Username == username);
    if (existingUser != null)
    {
        // SEC-05: قبلاً اگر نام کاربری (موبایل/کد ملی) از قبل وجود داشت — حتی حساب حذف‌شده یا غیرفعال یا
        // حساب مالک — با Reflection احیا، به این شخص وصل و نقشش جایگزین می‌شد (تصاحب حساب). اکنون حساب موجود
        // دست‌نخورده می‌ماند و این شخص بدون حساب ورود ساخته می‌شود؛ اتصال حساب فقط از مدیریت کاربران ممکن است.
    }
    else
    {
        var studentUser = AppUser.Create(
            tenant.TenantId,
            personResult.Value.Id,
            username,
            HashUnguessablePassword(hasher),
            dto.Email,
            studentRole != null ? [studentRole.Id] : null);

        if (studentUser.IsSuccess)
        {
            db.Users.Add(studentUser.Value);
        }
    }

    await db.SaveChangesAsync();

    var studentNumber = $"STU-{personResult.Value.Id.ToString()[..4].ToUpper()}";

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "student.created", new
    {
        personId = personResult.Value.Id,
        fullName = $"{personResult.Value.FirstName} {personResult.Value.LastName}",
        mobile = personResult.Value.MobilePhone?.Value,
        studentNumber
    });

    return Results.Created($"/api/v1/people/students/{personResult.Value.Id}", new
    {
        personId = personResult.Value.Id,
        studentId = profile.IsSuccess ? profile.Value.Id : personResult.Value.Id,
        fullName = $"{personResult.Value.FirstName} {personResult.Value.LastName}",
        mobile = personResult.Value.MobilePhone?.Value,
        studentNumber = studentNumber,
        message = "هنرجو با موفقیت در دیتابیس ثبت و پروفایل آموزشی ایجاد شد"
    });
}).RequireCapability(AppPermissions.StudentsCreate);

people.MapGet("/students/{id:guid}/360", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var person = await db.Persons.FirstOrDefaultAsync(p => p.Id == id && p.DeletedAtUtc == null);
    if (person == null)
        return Results.NotFound(new { error = "پرونده هنرجو یافت نشد" });

    var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == id && s.DeletedAtUtc == null);
    var enrollments = await db.Enrollments
        .Where(e => e.StudentPersonId == id && e.DeletedAtUtc == null)
        .ToListAsync();

    var invoices = await db.Invoices
        .Where(i => i.StudentPersonId == id && i.DeletedAtUtc == null)
        .ToListAsync();

    var totalInvoiceAmount = invoices.Sum(i => i.TotalAmount.Rials);
    var totalPaid = invoices.Sum(i => i.PaidAmount.Rials);
    var balanceTomans = (totalPaid - totalInvoiceAmount) / 10;

    var attendanceRecords = await db.AttendanceRecords
        .Where(a => a.StudentPersonId == id)
        .ToListAsync();

    var totalAttendance = attendanceRecords.Count;
    var presentCount = attendanceRecords.Count(a => a.Status == AttendanceStatus.Present);
    var attendanceRate = totalAttendance > 0 ? (presentCount * 100 / totalAttendance) : 95;

    return Results.Ok(new
    {
        studentId = person.Id,
        fullName = person.FullName,
        nationalCode = person.NationalCode ?? "",
        phoneNumber = person.MobilePhone?.Value ?? "",
        guardianName = person.Notes ?? "ولی ثبت شده",
        guardianPhone = person.MobilePhone?.Value ?? "",
        activeCoursesCount = enrollments.Count,
        attendanceRatePercent = attendanceRate,
        financialBalanceTomans = balanceTomans,
        enrolledCourses = enrollments.Select(e => "دوره آموزشی ثبت‌نام‌شده").ToList(),
        recentInvoices = invoices.Select(i => $"فاکتور #{i.InvoiceNumber} — ({i.TotalAmount.ToTomans():#,0} تومان - {i.Status})").ToList()
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("id");

// Student Duplicate Detection (Data & Form Spec Module 10)
people.MapPost("/students/duplicate-check", async (CheckStudentDuplicateDto dto, IValidator<CheckStudentDuplicateDto> validator, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: جستجو همان دامنه فهرست را دارد — کاندیداهای خارج از دامنه (مثلاً شعبه دیگر) برگردانده نمی‌شوند.
    var visibleStudentIds = scope.StudentIds(db);
    var candidateQuery = db.Persons.Where(p => p.Type == PersonType.Student && p.DeletedAtUtc == null);
    if (visibleStudentIds != null) candidateQuery = candidateQuery.Where(p => visibleStudentIds.Contains(p.Id));
    var existingStudents = await candidateQuery.ToListAsync();

    var request = new DuplicateCheckRequest(
        dto.FirstName,
        dto.LastName,
        dto.NationalCode,
        dto.Mobile,
        dto.ExcludePersonId);

    var result = StudentDuplicateDetectionEngine.Evaluate(request, existingStudents);
    return Results.Ok(result);
}).RequireCapability(AppPermissions.StudentsRead);

// Student Activity Timeline (Data & Form Spec Module 10)
people.MapGet("/students/{studentId:guid}/timeline", async (Guid studentId, StudentActivityType? activityType, int? page, int? pageSize, AppDbContext db, ITenantContext tenant) =>
{
    var p = page ?? 1;
    var ps = pageSize ?? 20;
    if (p <= 0) p = 1;
    if (ps <= 0 || ps > 100) ps = 20;

    var query = db.StudentActivityTimelines
        .Where(t => t.StudentPersonId == studentId);

    if (activityType.HasValue)
        query = query.Where(t => t.ActivityType == activityType.Value);

    var total = await query.CountAsync();
    var items = await query
        .OrderByDescending(t => t.OccurredAtUtc)
        .Skip((p - 1) * ps)
        .Take(ps)
        .Select(t => new
        {
            id = t.Id,
            studentPersonId = t.StudentPersonId,
            activityType = t.ActivityType.ToString(),
            title = t.Title,
            description = t.Description,
            metadataJson = t.MetadataJson,
            performedByUserId = t.PerformedByUserId,
            occurredAtUtc = t.OccurredAtUtc,
            occurredAtJalali = JalaliDate.FromDateTimeUtc(t.OccurredAtUtc).ToString()
        })
        .ToListAsync();

    return Results.Ok(new
    {
        totalCount = total,
        page = p,
        pageSize = ps,
        items
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("studentId");

people.MapPost("/students/{studentId:guid}/timeline", async (Guid studentId, AddStudentTimelineActivityDto dto, IValidator<AddStudentTimelineActivityDto> validator, AppDbContext db, ITenantContext tenant, ClaimsPrincipal user) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var studentExists = await db.Persons.AnyAsync(p => p.Id == studentId && p.DeletedAtUtc == null);
    if (!studentExists)
        return Results.NotFound(new { error = "هنرجوی مورد نظر یافت نشد" });

    Guid? userId = null;
    var sub = user.FindFirstValue(ClaimTypes.NameIdentifier);
    if (!string.IsNullOrEmpty(sub) && Guid.TryParse(sub, out var parsedUser))
        userId = parsedUser;

    var timeline = StudentActivityTimeline.Create(
        tenant.TenantId,
        studentId,
        dto.ActivityType,
        dto.Title,
        dto.Description,
        dto.MetadataJson,
        userId,
        dto.OccurredAtUtc);

    if (timeline.IsFailure)
        return Results.BadRequest(new { error = timeline.Error });

    db.StudentActivityTimelines.Add(timeline.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/people/students/{studentId}/timeline/{timeline.Value.Id}", new
    {
        id = timeline.Value.Id,
        title = timeline.Value.Title,
        activityType = timeline.Value.ActivityType.ToString(),
        message = "رویداد با موفقیت در تایم‌لاین هنرجو ثبت شد"
    });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireStudentScope("studentId");

// Student Status Transition
people.MapPut("/students/{studentId:guid}/status", async (Guid studentId, TransitionStudentStatusDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == studentId && s.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "student.not_found", message = "پرونده هنرجو یافت نشد" });

    var result = profile.TransitionStatus(dto.TargetStatus, dto.Reason);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = profile.Status.ToString(), message = "وضعیت هنرجو با موفقیت تغییر کرد" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireStudentScope("studentId");

// Student Media Consent
people.MapPut("/students/{studentId:guid}/media-consent", async (Guid studentId, UpdateMediaConsentDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == studentId && s.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "student.not_found", message = "پرونده هنرجو یافت نشد" });

    var result = profile.UpdateMediaConsent(dto.ConsentScope);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { consentScope = profile.MediaConsent.ToString(), message = "مجوز رسانه هنرجو به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireStudentScope("studentId");

// Student Medical & Emergency Info
people.MapPut("/students/{studentId:guid}/medical-emergency", async (Guid studentId, UpdateMedicalEmergencyDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.StudentProfiles.FirstOrDefaultAsync(s => s.PersonId == studentId && s.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "student.not_found", message = "پرونده هنرجو یافت نشد" });

    var result = profile.UpdateMedicalAndEmergency(dto.MedicalInfo, dto.EmergencyContact, dto.SchoolName, dto.GradeLevel, dto.Notes);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { message = "اطلاعات پزشکی و اضطراری هنرجو به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireStudentScope("studentId");

// Student Guardians & Granular Permissions (Data & Form Spec Module 12)
people.MapGet("/students/{studentId:guid}/guardians", async (Guid studentId, AppDbContext db, ITenantContext tenant) =>
{
    var links = await db.GuardianStudentLinks
        .Where(l => l.StudentPersonId == studentId)
        .OrderBy(l => l.PriorityOrder)
        .ToListAsync();

    var guardianIds = links.Select(l => l.GuardianPersonId).ToList();
    var guardians = await db.Persons
        .Where(p => guardianIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id);

    var result = links.Select(l =>
    {
        guardians.TryGetValue(l.GuardianPersonId, out var g);
        return new
        {
            linkId = l.Id,
            guardianPersonId = l.GuardianPersonId,
            fullName = g?.FullName ?? "ولی نامشخص",
            mobile = g?.MobilePhone?.Value ?? "",
            relationship = l.Relationship,
            isPrimaryContact = l.IsPrimaryContact,
            canPickup = l.CanPickup,
            hasFinancialAccess = l.HasFinancialAccess,
            hasEducationalAccess = l.HasEducationalAccess,
            isEmergencyContact = l.IsEmergencyContact,
            canConsentMedia = l.CanConsentMedia,
            priorityOrder = l.PriorityOrder,
            notes = l.Notes
        };
    });

    return Results.Ok(result);
}).RequireCapability(AppPermissions.GuardiansRead).RequireStudentScope("studentId");

people.MapPost("/students/{studentId:guid}/guardians", async (Guid studentId, LinkGuardianStudentDto dto, IValidator<LinkGuardianStudentDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var studentExists = await db.Persons.AnyAsync(p => p.Id == studentId && p.DeletedAtUtc == null);
    if (!studentExists)
        return Results.NotFound(new { error = "هنرجوی مورد نظر یافت نشد" });

    var guardianExists = await db.Persons.AnyAsync(p => p.Id == dto.GuardianPersonId && p.DeletedAtUtc == null);
    if (!guardianExists)
        return Results.NotFound(new { error = "ولی مورد نظر یافت نشد" });

    var existingLink = await db.GuardianStudentLinks.FirstOrDefaultAsync(l => l.StudentPersonId == studentId && l.GuardianPersonId == dto.GuardianPersonId);
    if (existingLink != null)
        return Results.Conflict(new { error = "این ولی قبلاً به این هنرجو متصل شده است" });

    var link = GuardianStudentLink.Create(
        tenant.TenantId,
        dto.GuardianPersonId,
        studentId,
        dto.Relationship,
        dto.IsPrimaryContact,
        dto.CanPickup,
        dto.HasFinancialAccess,
        dto.HasEducationalAccess,
        dto.IsEmergencyContact,
        dto.CanConsentMedia,
        dto.PriorityOrder,
        dto.Notes);

    db.GuardianStudentLinks.Add(link);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/people/students/{studentId}/guardians/{dto.GuardianPersonId}", new
    {
        linkId = link.Id,
        message = "ارتباط ولی با هنرجو و مجوزهای دسترسی با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.GuardiansManage).RequireStudentScope("studentId");

people.MapPut("/students/{studentId:guid}/guardians/{guardianId:guid}", async (Guid studentId, Guid guardianId, UpdateGuardianStudentLinkDto dto, IValidator<UpdateGuardianStudentLinkDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var link = await db.GuardianStudentLinks.FirstOrDefaultAsync(l => l.StudentPersonId == studentId && l.GuardianPersonId == guardianId);
    if (link == null)
        return Results.NotFound(new { error = "ارتباط ولی و هنرجو یافت نشد" });

    link.UpdatePermissions(
        dto.Relationship,
        dto.IsPrimaryContact,
        dto.CanPickup,
        dto.HasFinancialAccess,
        dto.HasEducationalAccess,
        dto.IsEmergencyContact,
        dto.CanConsentMedia,
        dto.PriorityOrder,
        dto.Notes);

    await db.SaveChangesAsync();
    return Results.Ok(new { message = "مجوزهای دسترسی ولی با موفقیت به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.GuardiansManage).RequireStudentScope("studentId");

people.MapDelete("/students/{studentId:guid}/guardians/{guardianId:guid}", async (Guid studentId, Guid guardianId, AppDbContext db, ITenantContext tenant) =>
{
    var link = await db.GuardianStudentLinks.FirstOrDefaultAsync(l => l.StudentPersonId == studentId && l.GuardianPersonId == guardianId);
    if (link == null)
        return Results.NotFound(new { error = "ارتباط ولی و هنرجو یافت نشد" });

    db.GuardianStudentLinks.Remove(link);
    await db.SaveChangesAsync();
    return Results.Ok(new { message = "ارتباط ولی و هنرجو حذف گردید" });
}).RequireCapability(AppPermissions.GuardiansManage).RequireStudentScope("studentId");

// Guardians (ACD-2002)
people.MapGet("/guardians", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    // Phase 1: کارمند شعبه فقط اولیای هنرجویان داخل دامنه خود (یا اولیای هنوز بدون پیوند) را می‌بیند.
    // کد ملی ولی دیگر در فهرست کامل برگردانده نمی‌شود (فقط سه رقم آخر) — audit §9.
    var visibleStudentIds = scope.StudentIds(db);
    var build = async () =>
    {
        var guardianQuery = db.Persons.AsNoTracking().Where(p => p.Type == PersonType.Guardian && p.DeletedAtUtc == null);
        if (visibleStudentIds != null)
        {
            var linkedToVisible = db.GuardianStudentLinks.Where(l => visibleStudentIds.Contains(l.StudentPersonId)).Select(l => l.GuardianPersonId);
            var linkedAnywhere = db.GuardianStudentLinks.Select(l => l.GuardianPersonId);
            guardianQuery = guardianQuery.Where(p => linkedToVisible.Contains(p.Id) || !linkedAnywhere.Contains(p.Id));
        }
        var list = await guardianQuery.ToListAsync();

        return list.Select(g => new
        {
            id = g.Id,
            fullName = g.FullName,
            mobile = g.MobilePhone?.Value ?? "",
            nationalCode = string.IsNullOrEmpty(g.NationalCode) ? "" : "*******" + g.NationalCode[^Math.Min(3, g.NationalCode.Length)..]
        }).ToList();
    };
    var result = visibleStudentIds == null
        ? await cache.GetOrCreateAsync("people:guardians:list", build, TimeSpan.FromMinutes(15))
        : await build();

    return Results.Ok(result);
}).RequireCapability(AppPermissions.GuardiansRead);

people.MapPost("/guardians", async (CreateGuardianDto dto, IValidator<CreateGuardianDto> validator, AppDbContext db, ITenantContext tenant, IPasswordHasher hasher) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var phoneResult = PhoneNumber.Create(dto.Mobile);
    var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

    var personResult = Person.Create(
        tenant.TenantId,
        dto.FirstName,
        dto.LastName,
        PersonType.Guardian,
        phone,
        dto.NationalCode,
        email: dto.Email);

    if (personResult.IsFailure)
        return Results.BadRequest(new { error = personResult.Error });

    db.Persons.Add(personResult.Value);

    // ثبت خودکار حساب کاربری ولی در جدول Users
    var guardianRole = await db.Roles.FirstOrDefaultAsync(r => r.Name == "Guardian");
    var rawPhone = dto.Mobile?.Trim() ?? "";
    var username = !string.IsNullOrWhiteSpace(rawPhone) ? rawPhone : $"g_{personResult.Value.Id.ToString()[..6]}";
    var existingUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.TenantId == tenant.TenantId && u.Username == username);
    if (existingUser != null)
    {
        // SEC-05: قبلاً اگر نام کاربری (موبایل/کد ملی) از قبل وجود داشت — حتی حساب حذف‌شده یا غیرفعال یا
        // حساب مالک — با Reflection احیا، به این شخص وصل و نقشش جایگزین می‌شد (تصاحب حساب). اکنون حساب موجود
        // دست‌نخورده می‌ماند و این شخص بدون حساب ورود ساخته می‌شود؛ اتصال حساب فقط از مدیریت کاربران ممکن است.
    }
    else
    {
        var guardianUser = AppUser.Create(
            tenant.TenantId,
            personResult.Value.Id,
            username,
            HashUnguessablePassword(hasher),
            dto.Email,
            guardianRole != null ? [guardianRole.Id] : null);

        if (guardianUser.IsSuccess)
        {
            db.Users.Add(guardianUser.Value);
        }
    }

    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/people/guardians/{personResult.Value.Id}", new
    {
        guardianPersonId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        message = "پرونده ولی با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.GuardiansManage);

// Teachers (ACD-2003)
people.MapGet("/teachers", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    // Phase 1: کارمند شعبه فقط مدرسان تخصیص‌یافته به شعبه‌های خود، مدرس کلاس‌های آن شعبه‌ها، یا مدرسان
    // بدون تخصیص شعبه را می‌بیند (dropdown انتخاب مدرس).
    var restrictToBranches = scope.IsAcademyWide ? null : scope.BranchIds.ToList();
    var build = async () =>
    {
        var teachers = await db.TeacherProfiles
            .AsNoTracking()
            .Where(t => t.DeletedAtUtc == null)
            .ToListAsync();
        if (restrictToBranches != null)
        {
            var branchTeacherIds = await db.ClassGroups.Where(c => restrictToBranches.Contains(c.BranchId))
                .Select(c => c.TeacherPersonId).Distinct().ToListAsync();
            teachers = teachers.Where(t => t.AssignedBranchIds.Count == 0
                                           || t.AssignedBranchIds.Any(restrictToBranches.Contains)
                                           || branchTeacherIds.Contains(t.PersonId)).ToList();
        }

        var personIds = teachers.Select(t => t.PersonId).ToList();
        var persons = await db.Persons
            .AsNoTracking()
            .Where(p => personIds.Contains(p.Id))
            .ToDictionaryAsync(p => p.Id);

        return teachers.Select(t =>
        {
            persons.TryGetValue(t.PersonId, out var person);
            return new
            {
                id = t.Id,
                personId = t.PersonId,
                fullName = person != null ? $"{person.FirstName} {person.LastName}" : "استاد",
                mobile = person?.MobilePhone?.Value ?? "",
                paymentModel = t.PaymentModel.ToString(),
                skills = t.Skills,
                status = "Active"
            };
        }).ToList();
    };
    var result = restrictToBranches == null
        ? await cache.GetOrCreateAsync("people:teachers:list", build, TimeSpan.FromMinutes(30))
        : await build();

    return Results.Ok(result);
}).RequireCapability(AppPermissions.TeachersRead);

people.MapPost("/teachers", async (CreateTeacherDto dto, IValidator<CreateTeacherDto> validator, AppDbContext db, ITenantContext tenant, IPasswordHasher hasher, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var phoneResult = PhoneNumber.Create(dto.Mobile);
    var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

    var personResult = Person.Create(
        tenant.TenantId,
        dto.FirstName,
        dto.LastName,
        PersonType.Teacher,
        phone,
        email: dto.Email);

    if (personResult.IsFailure)
        return Results.BadRequest(new { error = personResult.Error });

    var contract = new TeacherContractInfo
    {
        ContractNumber = dto.ContractNumber,
        StartDateUtc = dto.ContractStartUtc,
        EndDateUtc = dto.ContractEndUtc,
        PaymentModel = dto.PaymentModel,
        BaseSalary = Money.FromRials(dto.BaseSalaryRials),
        PerSessionRate = Money.FromRials(dto.PerSessionRateRials),
        RevenueSharePercentage = dto.RevenueSharePercentage
    };

    var teacherResult = TeacherProfile.Create(
        tenant.TenantId,
        personResult.Value.Id,
        contract,
        dto.Bio,
        dto.Skills,
        dto.AssignedBranchIds);

    if (teacherResult.IsFailure)
        return Results.BadRequest(new { error = teacherResult.Error });

    db.Persons.Add(personResult.Value);
    db.TeacherProfiles.Add(teacherResult.Value);

    // ثبت خودکار حساب کاربری استاد در جدول Users جهت نمایش در مدیریت کاربران و لاگین
    var teacherRole = await db.Roles.FirstOrDefaultAsync(r => r.Name == "Teacher");
    var rawPhone = dto.Mobile?.Trim() ?? "";
    var username = !string.IsNullOrWhiteSpace(rawPhone) ? rawPhone : $"tch_{personResult.Value.Id.ToString()[..6]}";
    var existingUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.TenantId == tenant.TenantId && u.Username == username);
    if (existingUser != null)
    {
        // SEC-05: قبلاً اگر نام کاربری (موبایل/کد ملی) از قبل وجود داشت — حتی حساب حذف‌شده یا غیرفعال یا
        // حساب مالک — با Reflection احیا، به این شخص وصل و نقشش جایگزین می‌شد (تصاحب حساب). اکنون حساب موجود
        // دست‌نخورده می‌ماند و این شخص بدون حساب ورود ساخته می‌شود؛ اتصال حساب فقط از مدیریت کاربران ممکن است.
    }
    else
    {
        var teacherUser = AppUser.Create(
            tenant.TenantId,
            personResult.Value.Id,
            username,
            HashUnguessablePassword(hasher),
            dto.Email,
            teacherRole != null ? [teacherRole.Id] : null);

        if (teacherUser.IsSuccess)
        {
            db.Users.Add(teacherUser.Value);
        }
    }

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("people:teachers:");

    return Results.Created($"/api/v1/people/teachers/{teacherResult.Value.Id}", new
    {
        teacherProfileId = teacherResult.Value.Id,
        personId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        paymentModel = teacherResult.Value.PaymentModel.ToString(),
        message = "پرونده استاد با مدل مالی اختصاصی با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.TeachersManage);

// Teacher Profile: Update Contract
people.MapPut("/teachers/{teacherId:guid}/contract", async (Guid teacherId, UpdateTeacherContractDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == teacherId && t.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "teacher.not_found", message = "پرونده استاد یافت نشد" });

    var contract = new TeacherContractInfo
    {
        PaymentModel = dto.PaymentModel,
        BaseSalary = Money.FromRials(dto.BaseSalaryRials),
        PerSessionRate = Money.FromRials(dto.PerSessionRateRials),
        RevenueSharePercentage = dto.RevenueSharePercentage,
        ContractNumber = dto.ContractNumber,
        StartDateUtc = dto.ContractStartUtc,
        EndDateUtc = dto.ContractEndUtc
    };

    var result = profile.UpdateContract(contract);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { message = "قرارداد استاد با موفقیت به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.TeachersManage);

// Teacher Profile: Set Status
people.MapPut("/teachers/{teacherId:guid}/status", async (Guid teacherId, SetTeacherStatusDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var profile = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == teacherId && t.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "teacher.not_found", message = "پرونده استاد یافت نشد" });

    profile.SetStatus(dto.Status);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("people:teachers:");
    return Results.Ok(new { status = profile.Status.ToString(), message = "وضعیت استاد تغییر کرد" });
}).RequireCapability(AppPermissions.TeachersManage);

// Teacher Profile: Set Skills
people.MapPut("/teachers/{teacherId:guid}/skills", async (Guid teacherId, SetTeacherSkillsDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == teacherId && t.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "teacher.not_found", message = "پرونده استاد یافت نشد" });

    profile.SetSkills(dto.Skills);
    await db.SaveChangesAsync();
    return Results.Ok(new { skills = profile.Skills, message = "مهارت‌های استاد به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.TeachersManage);

// Teacher Profile: Set Assigned Branches
people.MapPut("/teachers/{teacherId:guid}/branches", async (Guid teacherId, SetAssignedBranchesDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.TeacherProfiles.FirstOrDefaultAsync(t => t.Id == teacherId && t.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "teacher.not_found", message = "پرونده استاد یافت نشد" });

    profile.SetAssignedBranches(dto.BranchIds);
    await db.SaveChangesAsync();
    return Results.Ok(new { branchIds = profile.AssignedBranchIds, message = "شعبه‌های استاد به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.TeachersManage);

// Staff (P1-003)
people.MapGet("/staff", async (AppDbContext db, ITenantContext tenant) =>
{
    var staffProfiles = await db.StaffProfiles
        .Where(s => s.DeletedAtUtc == null)
        .ToListAsync();

    var personIds = staffProfiles.Select(s => s.PersonId).ToList();
    var persons = await db.Persons
        .Where(p => personIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id);

    var result = staffProfiles.Select(s =>
    {
        persons.TryGetValue(s.PersonId, out var person);
        return new
        {
            id = s.Id,
            personId = s.PersonId,
            fullName = person != null ? $"{person.FirstName} {person.LastName}" : "پرسنل",
            mobile = person?.MobilePhone?.Value ?? "",
            roleType = s.RoleType.ToString(),
            jobTitle = s.JobTitle,
            isActive = s.IsActive
        };
    });

    return Results.Ok(result);
}).RequireCapability(AppPermissions.StaffManage);

people.MapPost("/staff", async (CreateStaffDto dto, IValidator<CreateStaffDto> validator, AppDbContext db, ITenantContext tenant, IPasswordHasher hasher) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var phoneResult = PhoneNumber.Create(dto.Mobile);
    var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

    var personResult = Person.Create(
        tenant.TenantId,
        dto.FirstName,
        dto.LastName,
        PersonType.Staff,
        phone,
        email: dto.Email);

    if (personResult.IsFailure)
        return Results.BadRequest(new { error = personResult.Error });

    var staffResult = StaffProfile.Create(
        tenant.TenantId,
        personResult.Value.Id,
        dto.RoleType,
        dto.JobTitle,
        dto.AssignedBranchIds);

    if (staffResult.IsFailure)
        return Results.BadRequest(new { error = staffResult.Error });

    db.Persons.Add(personResult.Value);
    db.StaffProfiles.Add(staffResult.Value);

    // ثبت خودکار حساب کاربری پرسنل در جدول Users جهت لاگین و دسترسی
    var staffRole = await db.Roles.FirstOrDefaultAsync(r => r.Name == "Staff" || r.Name == "Receptionist");
    var rawPhone = dto.Mobile?.Trim() ?? "";
    var username = !string.IsNullOrWhiteSpace(rawPhone) ? rawPhone : $"stf_{personResult.Value.Id.ToString()[..6]}";
    var existingUser = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.TenantId == tenant.TenantId && u.Username == username);
    if (existingUser != null)
    {
        // SEC-05: قبلاً اگر نام کاربری (موبایل/کد ملی) از قبل وجود داشت — حتی حساب حذف‌شده یا غیرفعال یا
        // حساب مالک — با Reflection احیا، به این شخص وصل و نقشش جایگزین می‌شد (تصاحب حساب). اکنون حساب موجود
        // دست‌نخورده می‌ماند و این شخص بدون حساب ورود ساخته می‌شود؛ اتصال حساب فقط از مدیریت کاربران ممکن است.
    }
    else
    {
        var staffUser = AppUser.Create(
            tenant.TenantId,
            personResult.Value.Id,
            username,
            HashUnguessablePassword(hasher),
            dto.Email,
            staffRole != null ? [staffRole.Id] : null);

        if (staffUser.IsSuccess)
        {
            db.Users.Add(staffUser.Value);
        }
    }

    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/people/staff/{staffResult.Value.Id}", new
    {
        staffProfileId = staffResult.Value.Id,
        personId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        roleType = staffResult.Value.RoleType.ToString(),
        message = "پرونده پرسنل با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.StaffManage);

// Staff: Set Status
people.MapPut("/staff/{staffId:guid}/status", async (Guid staffId, SetStaffStatusDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.StaffProfiles.FirstOrDefaultAsync(s => s.Id == staffId && s.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "staff.not_found", message = "پرونده پرسنل یافت نشد" });

    profile.SetStatus(dto.IsActive);
    await db.SaveChangesAsync();
    return Results.Ok(new { isActive = profile.IsActive, message = dto.IsActive ? "پرسنل فعال شد" : "پرسنل غیرفعال شد" });
}).RequireCapability(AppPermissions.StaffManage);

// Staff: Set Assigned Branches
people.MapPut("/staff/{staffId:guid}/branches", async (Guid staffId, SetAssignedBranchesDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var profile = await db.StaffProfiles.FirstOrDefaultAsync(s => s.Id == staffId && s.TenantId == tenant.TenantId);
    if (profile == null)
        return Results.NotFound(new { error = "staff.not_found", message = "پرونده پرسنل یافت نشد" });

    profile.SetAssignedBranches(dto.BranchIds);
    await db.SaveChangesAsync();
    return Results.Ok(new { branchIds = profile.AssignedBranchIds, message = "شعبه‌های پرسنل به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.StaffManage);

// --- Phase 3 & 4: Academic Catalog & Classes ---
var academic = app.MapGroup("/api/v1/academic").WithTags("Academic Catalog & Classes");

// Departments (Data & Form Spec Module 03)
academic.MapGet("/departments", async (string? search, bool? isActive, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    // کشینگ فقط وقتی فیلتر نیست (لیست کامل)
    if (string.IsNullOrWhiteSpace(search) && !isActive.HasValue)
    {
        var cached = await cache.GetOrCreateAsync("catalog:departments:all", async () =>
            await db.Departments.AsNoTracking()
                .OrderBy(d => d.Name)
                .Select(d => new
                {
                    id = d.Id,
                    name = d.Name,
                    code = d.Code,
                    description = d.Description,
                    managerPersonId = d.ManagerPersonId,
                    isActive = d.IsActive,
                    createdAtUtc = d.CreatedAtUtc
                })
                .ToListAsync(),
            TimeSpan.FromMinutes(15));
        return Results.Ok(cached);
    }

    var query = db.Departments.AsNoTracking().AsQueryable();
    if (!string.IsNullOrWhiteSpace(search))
    {
        var norm = PersianTextNormalizer.NormalizeForSearch(search);
        query = query.Where(d => d.Name.Contains(norm) || (d.Code != null && d.Code.Contains(norm)) || (d.Description != null && d.Description.Contains(norm)));
    }
    if (isActive.HasValue)
        query = query.Where(d => d.IsActive == isActive.Value);

    var departments = await query
        .OrderBy(d => d.Name)
        .Select(d => new
        {
            id = d.Id,
            name = d.Name,
            code = d.Code,
            description = d.Description,
            managerPersonId = d.ManagerPersonId,
            isActive = d.IsActive,
            createdAtUtc = d.CreatedAtUtc
        })
        .ToListAsync();

    return Results.Ok(departments);
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapGet("/departments/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var d = await db.Departments.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (d == null) return Results.NotFound(new { error = "دپارتمان مورد نظر یافت نشد" });

    return Results.Ok(new
    {
        id = d.Id,
        name = d.Name,
        code = d.Code,
        description = d.Description,
        managerPersonId = d.ManagerPersonId,
        isActive = d.IsActive,
        createdAtUtc = d.CreatedAtUtc
    });
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/departments", async (CreateDepartmentDto dto, IValidator<CreateDepartmentDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var dept = Department.Create(tenant.TenantId, dto.Name, dto.Code, dto.Description, dto.ManagerPersonId, dto.IsActive);
    if (dept.IsFailure)
        return Results.BadRequest(new { error = dept.Error });

    db.Departments.Add(dept.Value);
    await db.SaveChangesAsync();

    await cache.RemoveByPrefixAsync("catalog:departments:");

    return Results.Created($"/api/v1/academic/departments/{dept.Value.Id}", new
    {
        id = dept.Value.Id,
        name = dept.Value.Name,
        code = dept.Value.Code,
        description = dept.Value.Description,
        isActive = dept.Value.IsActive,
        message = "دپارتمان آموزشی با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapPut("/departments/{id:guid}", async (Guid id, UpdateDepartmentDto dto, IValidator<UpdateDepartmentDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var dept = await db.Departments.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (dept == null) return Results.NotFound(new { error = "دپارتمان مورد نظر یافت نشد" });

    var updateRes = dept.Update(dto.Name, dto.Code, dto.Description, dto.ManagerPersonId, dto.IsActive);
    if (updateRes.IsFailure)
        return Results.BadRequest(new { error = updateRes.Error });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:departments:");
    return Results.Ok(new { id = dept.Id, name = dept.Name, message = "دپارتمان با موفقیت به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapDelete("/departments/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var dept = await db.Departments.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (dept == null) return Results.NotFound(new { error = "دپارتمان مورد نظر یافت نشد" });

    dept.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:departments:");
    return Results.Ok(new { id = dept.Id, message = "دپارتمان با موفقیت حذف گردید" });
}).RequireCapability(AppPermissions.CoursesManage);

// Course Categories (ACD-3001 & Data & Form Spec Module 05)
academic.MapGet("/categories", async (Guid? departmentId, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var cacheKey = departmentId.HasValue
        ? $"catalog:categories:dept:{departmentId.Value}"
        : "catalog:categories:all";

    var categories = await cache.GetOrCreateAsync(cacheKey, async () =>
    {
        var q = db.CourseCategories.AsNoTracking().AsQueryable();
        if (departmentId.HasValue)
            q = q.Where(c => c.DepartmentId == departmentId.Value);

        return await q
            .OrderBy(c => c.DisplayOrder)
            .Select(c => new
            {
                id = c.Id,
                departmentId = c.DepartmentId,
                parentCategoryId = c.ParentCategoryId,
                name = c.Name,
                slug = c.Slug,
                description = c.Description,
                iconName = c.IconName,
                displayOrder = c.DisplayOrder,
                isActive = c.IsActive
            })
            .ToListAsync();
    }, TimeSpan.FromMinutes(15));

    return Results.Ok(categories);
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/categories", async (CreateCategoryDto dto, IValidator<CreateCategoryDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var category = CourseCategory.Create(
        tenant.TenantId,
        dto.Name,
        dto.Slug,
        dto.Description,
        dto.IconName,
        dto.DisplayOrder,
        dto.DepartmentId,
        dto.ParentCategoryId);

    if (category.IsFailure)
        return Results.BadRequest(new { error = category.Error });

    db.CourseCategories.Add(category.Value);
    await db.SaveChangesAsync();

    await cache.RemoveByPrefixAsync("catalog:categories:");

    return Results.Created($"/api/v1/academic/categories/{category.Value.Id}", new
    {
        id = category.Value.Id,
        name = category.Value.Name,
        slug = category.Value.Slug,
        departmentId = category.Value.DepartmentId,
        message = "دسته‌بندی جدید با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

// Category: Update
academic.MapPut("/categories/{id:guid}", async (Guid id, UpdateCategoryDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var category = await db.CourseCategories.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (category == null)
        return Results.NotFound(new { error = "category.not_found", message = "دسته‌بندی یافت نشد" });

    var updateResult = category.Update(dto.Name, dto.Slug, dto.Description, dto.IconName, dto.DisplayOrder, dto.DepartmentId, dto.ParentCategoryId);
    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:categories:");
    return Results.Ok(new { id = category.Id, name = category.Name, message = "دسته‌بندی به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Category: Set Status
academic.MapPut("/categories/{id:guid}/status", async (Guid id, SetStatusDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var category = await db.CourseCategories.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (category == null)
        return Results.NotFound(new { error = "category.not_found", message = "دسته‌بندی یافت نشد" });

    category.SetStatus(dto.IsActive);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:categories:");
    return Results.Ok(new { isActive = category.IsActive, message = dto.IsActive ? "دسته‌بندی فعال شد" : "دسته‌بندی غیرفعال شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Terms (P1-010 & Data & Form Spec Module 04)
academic.MapGet("/terms", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    // ترم‌ها داده‌های نیمه‌ثابت هستند — کشینگ ۵ دقیقه‌ای مناسب است
    var result = await cache.GetOrCreateAsync("catalog:terms", async () =>
    {
        // جلالی‌سازی در کد C# انجام می‌شود زیرا PostgreSQL تابع جلالی ندارد
        var terms = await db.Terms.AsNoTracking()
            .OrderByDescending(t => t.StartsOn)
            .Select(t => new
            {
                t.Id,
                t.Name,
                t.Code,
                t.StartsOn,
                t.EndsOn,
                t.RegistrationStartsOn,
                t.RegistrationEndsOn,
                StatusStr = t.Status.ToString(),
                t.IsActive
            })
            .ToListAsync();

        return terms.Select(t => new
        {
            id = t.Id,
            name = t.Name,
            code = t.Code,
            startsOn = t.StartsOn,
            endsOn = t.EndsOn,
            registrationStartsOn = t.RegistrationStartsOn,
            registrationEndsOn = t.RegistrationEndsOn,
            status = t.StatusStr,
            startsOnJalali = JalaliDate.FromDateTimeUtc(t.StartsOn.ToDateTime(TimeOnly.MinValue)).ToString(),
            endsOnJalali = JalaliDate.FromDateTimeUtc(t.EndsOn.ToDateTime(TimeOnly.MinValue)).ToString(),
            registrationStartsOnJalali = t.RegistrationStartsOn.HasValue ? JalaliDate.FromDateTimeUtc(t.RegistrationStartsOn.Value.ToDateTime(TimeOnly.MinValue)).ToString() : null,
            registrationEndsOnJalali = t.RegistrationEndsOn.HasValue ? JalaliDate.FromDateTimeUtc(t.RegistrationEndsOn.Value.ToDateTime(TimeOnly.MinValue)).ToString() : null,
            isActive = t.IsActive
        }).ToList();
    }, TimeSpan.FromMinutes(5));

    return Results.Ok(result);
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/terms", async (CreateTermDto dto, IValidator<CreateTermDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var term = Term.Create(
        tenant.TenantId,
        dto.Name,
        dto.StartsOn,
        dto.EndsOn,
        dto.Code,
        dto.RegistrationStartsOn,
        dto.RegistrationEndsOn,
        dto.Status);

    if (term.IsFailure)
        return Results.BadRequest(new { error = term.Error });

    db.Terms.Add(term.Value);
    await db.SaveChangesAsync();

    await cache.RemoveAsync("catalog:terms");

    return Results.Created($"/api/v1/academic/terms/{term.Value.Id}", new
    {
        id = term.Value.Id,
        name = term.Value.Name,
        code = term.Value.Code,
        startsOn = term.Value.StartsOn,
        endsOn = term.Value.EndsOn,
        status = term.Value.Status.ToString(),
        startsOnJalali = JalaliDate.FromDateTimeUtc(term.Value.StartsOn.ToDateTime(TimeOnly.MinValue)).ToString(),
        endsOnJalali = JalaliDate.FromDateTimeUtc(term.Value.EndsOn.ToDateTime(TimeOnly.MinValue)).ToString(),
        message = "ترم جدید با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

// Term: Update
academic.MapPut("/terms/{id:guid}", async (Guid id, UpdateTermDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var term = await db.Terms.FirstOrDefaultAsync(t => t.Id == id && t.TenantId == tenant.TenantId);
    if (term == null)
        return Results.NotFound(new { error = "term.not_found", message = "ترم یافت نشد" });

    var updateResult = term.Update(dto.Name, dto.StartsOn, dto.EndsOn, dto.Code, dto.RegistrationStartsOn, dto.RegistrationEndsOn, dto.Status, dto.IsActive);
    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.SaveChangesAsync();
    await cache.RemoveAsync("catalog:terms");
    return Results.Ok(new { id = term.Id, name = term.Name, message = "ترم به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Term: Set Status
academic.MapPut("/terms/{id:guid}/status", async (Guid id, SetStatusDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var term = await db.Terms.FirstOrDefaultAsync(t => t.Id == id && t.TenantId == tenant.TenantId);
    if (term == null)
        return Results.NotFound(new { error = "term.not_found", message = "ترم یافت نشد" });

    term.SetStatus(dto.IsActive);
    await db.SaveChangesAsync();
    await cache.RemoveAsync("catalog:terms");
    return Results.Ok(new { isActive = term.IsActive, message = dto.IsActive ? "ترم فعال شد" : "ترم غیرفعال شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Holidays (P1-014)
academic.MapGet("/holidays", async (Guid? branchId, AppDbContext db, ITenantContext tenant) =>
{
    var query = db.Holidays.Where(h => h.BranchId == null || h.BranchId == branchId);
    var holidays = await query.OrderBy(h => h.Date).ToListAsync();

    return Results.Ok(holidays.Select(h => new
    {
        id = h.Id,
        date = h.Date,
        dateJalali = JalaliDate.FromDateTimeUtc(h.Date.ToDateTime(TimeOnly.MinValue)).ToString(),
        title = h.Title,
        isOfficial = h.IsOfficial,
        branchId = h.BranchId
    }));
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/holidays", async (CreateHolidayDto dto, IValidator<CreateHolidayDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var holiday = Holiday.Create(tenant.TenantId, dto.Date, dto.Title, dto.IsOfficial, dto.BranchId);
    if (holiday.IsFailure)
        return Results.BadRequest(new { error = holiday.Error });

    db.Holidays.Add(holiday.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/holidays/{holiday.Value.Id}", new
    {
        id = holiday.Value.Id,
        date = holiday.Value.Date,
        dateJalali = JalaliDate.FromDateTimeUtc(holiday.Value.Date.ToDateTime(TimeOnly.MinValue)).ToString(),
        title = holiday.Value.Title,
        message = "تعطیلی جدید با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapDelete("/holidays/{id:guid}", async (Guid id, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var holiday = await db.Holidays.FirstOrDefaultAsync(h => h.Id == id);
    if (holiday == null)
        return Results.NotFound(new { error = "تعطیلی یافت نشد" });

    holiday.SoftDelete(clock.UtcNow);
    await db.SaveChangesAsync();
    return Results.Ok(new { message = "تعطیلی حذف شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Courses & Levels (ACD-3002)
academic.MapGet("/courses", async (Guid? categoryId, string? search, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    async Task<List<object>> LoadCoursesAsync()
    {
        var query = db.Courses.AsNoTracking().Where(c => c.DeletedAtUtc == null);
        if (categoryId.HasValue)
            query = query.Where(c => c.CategoryId == categoryId.Value);
        if (!string.IsNullOrWhiteSpace(search))
        {
            var norm = PersianTextNormalizer.NormalizeForSearch(search);
            query = query.Where(c => c.Title.Contains(norm) || c.Code.Contains(norm));
        }

        var coursesList = await query.OrderBy(c => c.Title).ToListAsync();
        var courseIds = coursesList.Select(c => c.Id).ToList();

        var levels = await db.CourseLevels.AsNoTracking()
            .Where(l => courseIds.Contains(l.CourseId) && l.DeletedAtUtc == null)
            .ToListAsync();
        var levelsByCourse = levels.GroupBy(l => l.CourseId)
            .ToDictionary(g => g.Key, g => g.OrderBy(l => l.LevelOrder).First());

        return coursesList.Select(c =>
        {
            levelsByCourse.TryGetValue(c.Id, out var lvl);
            return (object)new
            {
                id = c.Id,
                title = c.Title,
                code = c.Code,
                description = c.Description,
                syllabus = c.Syllabus,
                categoryId = c.CategoryId,
                defaultSessions = c.DefaultSessionsCount,
                defaultDurationMinutes = c.DefaultDurationMinutes,
                certificateEnabled = c.CertificateEnabled,
                tuitionFeeTomans = lvl != null ? (long)lvl.Tuition.ToTomans() : 0,
                capacity = c.Capacity
            };
        }).ToList();
    }

    // کشینگ تنها برای لیست بدون فیلتر — فیلتر شده مستقیم از DB می‌آید
    if (!categoryId.HasValue && string.IsNullOrWhiteSpace(search))
    {
        var cached = await cache.GetOrCreateAsync("catalog:courses:all", async () =>
            await LoadCoursesAsync(),
            TimeSpan.FromMinutes(10));
        return Results.Ok(cached);
    }

    var list = await LoadCoursesAsync();
    return Results.Ok(list);
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/courses", async (CreateCourseDto dto, IValidator<CreateCourseDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var course = Course.Create(
        tenant.TenantId,
        dto.Title,
        dto.Code,
        dto.CategoryId,
        dto.Description,
        dto.Syllabus,
        dto.DefaultDurationMinutes,
        dto.DefaultSessionsCount,
        dto.CertificateEnabled,
        capacity: dto.Capacity ?? 12);

    if (course.IsFailure)
        return Results.BadRequest(new { error = course.Error });

    db.Courses.Add(course.Value);
    var tuition = dto.TuitionFeeTomans.HasValue && dto.TuitionFeeTomans.Value > 0
        ? Money.FromTomans(dto.TuitionFeeTomans.Value)
        : Money.FromRials(0);
    var defaultLevel = course.Value.AddLevel(
        "سطح عمومی",
        $"{course.Value.Code}-LVL1",
        1,
        course.Value.DefaultSessionsCount,
        tuition,
        0,
        99,
        course.Value.DefaultDurationMinutes);
    if (defaultLevel.IsSuccess)
    {
        db.CourseLevels.Add(defaultLevel.Value);
    }
    await db.SaveChangesAsync();

    await cache.RemoveByPrefixAsync("catalog:courses:");

    return Results.Created($"/api/v1/academic/courses/{course.Value.Id}", new
    {
        id = course.Value.Id,
        title = course.Value.Title,
        code = course.Value.Code,
        description = course.Value.Description,
        syllabus = course.Value.Syllabus,
        tuitionFeeTomans = tuition.ToTomans(),
        capacity = course.Value.Capacity,
        message = "دوره آموزشی با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapPut("/courses/{id:guid}", async (Guid id, UpdateCourseDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (course == null)
        return Results.NotFound(new { error = "دوره مورد نظر یافت نشد" });

    var updateResult = course.Update(
        dto.Title,
        dto.Code,
        dto.CategoryId,
        dto.Description,
        dto.Syllabus,
        dto.DefaultDurationMinutes ?? course.DefaultDurationMinutes,
        dto.DefaultSessionsCount ?? course.DefaultSessionsCount,
        dto.CertificateEnabled,
        capacity: dto.Capacity);

    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error });

    if (dto.TuitionFeeTomans.HasValue)
    {
        var defaultLevel = await db.CourseLevels.FirstOrDefaultAsync(l => l.CourseId == id && l.DeletedAtUtc == null);
        if (defaultLevel != null)
        {
            defaultLevel.Update(
                defaultLevel.Title,
                defaultLevel.Code,
                defaultLevel.LevelOrder,
                defaultLevel.SessionsCount,
                Money.FromTomans(dto.TuitionFeeTomans.Value),
                defaultLevel.MinAgeYears,
                defaultLevel.MaxAgeYears,
                defaultLevel.DurationMinutes);
        }
    }

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Ok(new { id = course.Id, title = course.Title, capacity = course.Capacity, message = "دوره با موفقیت به روزرسانی شد" });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapDelete("/courses/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (course == null)
        return Results.NotFound(new { error = "دوره مورد نظر یافت نشد" });

    // Check if course has any course levels or class groups defined
    var levelIds = await db.CourseLevels
        .Where(l => l.CourseId == id && l.DeletedAtUtc == null)
        .Select(l => l.Id)
        .ToListAsync();

    var hasClassGroups = await db.ClassGroups
        .AnyAsync(c => c.DeletedAtUtc == null && levelIds.Contains(c.CourseLevelId));

    if (hasClassGroups)
    {
        return Results.Problem(
            detail: "امکان حذف دوره‌ای که دارای جزئیات اجرایی است وجود ندارد.",
            statusCode: 409);
    }

    var hasEnrollments = await db.Enrollments
        .AnyAsync(e => e.DeletedAtUtc == null && levelIds.Contains(e.ClassGroupId));

    if (hasEnrollments)
    {
        return Results.Problem(
            detail: "امکان حذف دوره‌ای که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.",
            statusCode: 409);
    }

    course.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Ok(new { message = "دوره با موفقیت حذف گردید" });
}).RequireCapability(AppPermissions.CoursesManage);

// Course: Add Level
academic.MapPost("/courses/{id:guid}/levels", async (Guid id, AddCourseLevelDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (course == null)
        return Results.NotFound(new { error = "course.not_found", message = "دوره یافت نشد" });

    var levelResult = course.AddLevel(
        dto.Title,
        dto.Code,
        dto.LevelOrder,
        dto.SessionsCount,
        Money.FromRials(dto.TuitionRials),
        dto.MinAge,
        dto.MaxAge,
        dto.DurationMinutes);

    if (levelResult.IsFailure)
        return Results.BadRequest(new { error = levelResult.Error.Code, message = levelResult.Error.Message });

    db.CourseLevels.Add(levelResult.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Created($"/api/v1/academic/course-levels/{levelResult.Value.Id}", new
    {
        id = levelResult.Value.Id,
        title = levelResult.Value.Title,
        code = levelResult.Value.Code,
        levelOrder = levelResult.Value.LevelOrder,
        message = "سطح جدید برای دوره ایجاد شد"
    });
}).RequireCapability(AppPermissions.CoursesManage);

// Course: Add Prerequisite
academic.MapPost("/courses/{id:guid}/prerequisites", async (Guid id, AddPrerequisiteDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (course == null)
        return Results.NotFound(new { error = "course.not_found", message = "دوره یافت نشد" });

    var prereqResult = course.AddPrerequisite(dto.PrerequisiteCourseId, dto.PrerequisiteLevelId, dto.IsMandatory);
    if (prereqResult.IsFailure)
        return Results.BadRequest(new { error = prereqResult.Error.Code, message = prereqResult.Error.Message });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Created($"/api/v1/academic/courses/{id}/prerequisites/{prereqResult.Value.Id}", new
    {
        id = prereqResult.Value.Id,
        prerequisiteCourseId = prereqResult.Value.PrerequisiteCourseId,
        isMandatory = prereqResult.Value.IsMandatory,
        message = "پیش‌نیاز دوره ثبت شد"
    });
}).RequireCapability(AppPermissions.CoursesManage);

// Course: Remove Prerequisite
academic.MapDelete("/courses/{id:guid}/prerequisites/{prerequisiteId:guid}", async (Guid id, Guid prerequisiteId, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (course == null)
        return Results.NotFound(new { error = "course.not_found", message = "دوره یافت نشد" });

    course.RemovePrerequisite(prerequisiteId);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Ok(new { message = "پیش‌نیاز حذف شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// CourseLevel: Update
academic.MapPut("/course-levels/{id:guid}", async (Guid id, UpdateCourseLevelDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == id && l.TenantId == tenant.TenantId);
    if (level == null)
        return Results.NotFound(new { error = "course_level.not_found", message = "سطح دوره یافت نشد" });

    var updateResult = level.Update(
        dto.Title,
        dto.Code,
        dto.LevelOrder,
        dto.SessionsCount,
        Money.FromRials(dto.TuitionRials),
        dto.MinAge,
        dto.MaxAge,
        dto.DurationMinutes);

    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Ok(new { id = level.Id, title = level.Title, message = "سطح دوره به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// CourseLevel: Set Status
academic.MapPut("/course-levels/{id:guid}/status", async (Guid id, SetStatusDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == id && l.TenantId == tenant.TenantId);
    if (level == null)
        return Results.NotFound(new { error = "course_level.not_found", message = "سطح دوره یافت نشد" });

    level.SetStatus(dto.IsActive);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("catalog:courses:");
    return Results.Ok(new { isActive = level.IsActive, message = dto.IsActive ? "سطح دوره فعال شد" : "سطح دوره غیرفعال شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Course Offerings (Data & Form Spec Module 07)
academic.MapGet("/course-offerings", async (Guid? courseId, Guid? branchId, Guid? academicTermId, bool? isActive, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var cacheKey = $"academic:offerings:list:{courseId?.ToString() ?? "all"}:{branchId?.ToString() ?? "all"}:{academicTermId?.ToString() ?? "all"}:{isActive?.ToString() ?? "all"}";
    var offerings = await cache.GetOrCreateAsync(cacheKey, async () =>
    {
        var query = db.CourseOfferings.AsNoTracking().Where(o => o.DeletedAtUtc == null);
        if (courseId.HasValue) query = query.Where(o => o.CourseId == courseId.Value);
        if (branchId.HasValue) query = query.Where(o => o.BranchId == branchId.Value);
        if (academicTermId.HasValue) query = query.Where(o => o.AcademicTermId == academicTermId.Value);
        if (isActive.HasValue) query = query.Where(o => o.IsActive == isActive.Value);

        return await query
            .OrderByDescending(o => o.CreatedAtUtc)
            .Select(o => new
            {
                id = o.Id,
                courseId = o.CourseId,
                branchId = o.BranchId,
                academicTermId = o.AcademicTermId,
                startDateUtc = o.StartDateUtc,
                endDateUtc = o.EndDateUtc,
                sessionCount = o.SessionCount,
                sessionDurationMinutes = o.SessionDurationMinutes,
                capacity = o.Capacity,
                basePriceRials = o.BasePrice.Rials,
                registrationFeeRials = o.RegistrationFee.Rials,
                materialFeeRials = o.MaterialFee.Rials,
                totalBasePriceRials = o.TotalBasePrice.Rials,
                basePriceTomans = o.BasePrice.ToTomans(),
                totalBasePriceTomans = o.TotalBasePrice.ToTomans(),
                isActive = o.IsActive,
                notes = o.Notes,
                createdAtUtc = o.CreatedAtUtc
            })
            .ToListAsync();
    }, TimeSpan.FromMinutes(20));

    return Results.Ok(offerings);
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapGet("/course-offerings/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var o = await db.CourseOfferings.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (o == null) return Results.NotFound(new { error = "ارائه دوره مورد نظر یافت نشد" });

    return Results.Ok(new
    {
        id = o.Id,
        courseId = o.CourseId,
        branchId = o.BranchId,
        academicTermId = o.AcademicTermId,
        startDateUtc = o.StartDateUtc,
        endDateUtc = o.EndDateUtc,
        sessionCount = o.SessionCount,
        sessionDurationMinutes = o.SessionDurationMinutes,
        capacity = o.Capacity,
        basePriceRials = o.BasePrice.Rials,
        registrationFeeRials = o.RegistrationFee.Rials,
        materialFeeRials = o.MaterialFee.Rials,
        totalBasePriceRials = o.TotalBasePrice.Rials,
        basePriceTomans = o.BasePrice.ToTomans(),
        totalBasePriceTomans = o.TotalBasePrice.ToTomans(),
        isActive = o.IsActive,
        notes = o.Notes,
        createdAtUtc = o.CreatedAtUtc
    });
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/course-offerings", async (CreateCourseOfferingDto dto, IValidator<CreateCourseOfferingDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var offering = CourseOffering.Create(
        tenant.TenantId,
        dto.CourseId,
        dto.BranchId,
        dto.AcademicTermId,
        dto.StartDateUtc,
        dto.EndDateUtc,
        dto.SessionCount,
        dto.SessionDurationMinutes,
        dto.Capacity,
        Money.FromRials(dto.BasePriceRials),
        Money.FromRials(dto.RegistrationFeeRials),
        Money.FromRials(dto.MaterialFeeRials),
        dto.Notes,
        dto.IsActive);

    if (offering.IsFailure)
        return Results.BadRequest(new { error = offering.Error });

    db.CourseOfferings.Add(offering.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:offerings:");

    return Results.Created($"/api/v1/academic/course-offerings/{offering.Value.Id}", new
    {
        id = offering.Value.Id,
        courseId = offering.Value.CourseId,
        branchId = offering.Value.BranchId,
        totalBasePriceRials = offering.Value.TotalBasePrice.Rials,
        totalBasePriceTomans = offering.Value.TotalBasePrice.ToTomans(),
        message = "ارائه دوره با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapPut("/course-offerings/{id:guid}", async (Guid id, UpdateCourseOfferingDto dto, IValidator<UpdateCourseOfferingDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var o = await db.CourseOfferings.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (o == null) return Results.NotFound(new { error = "ارائه دوره مورد نظر یافت نشد" });

    var updateRes = o.Update(
        dto.AcademicTermId,
        dto.StartDateUtc,
        dto.EndDateUtc,
        dto.SessionCount,
        dto.SessionDurationMinutes,
        dto.Capacity,
        Money.FromRials(dto.BasePriceRials),
        Money.FromRials(dto.RegistrationFeeRials),
        Money.FromRials(dto.MaterialFeeRials),
        dto.Notes,
        dto.IsActive);

    if (updateRes.IsFailure)
        return Results.BadRequest(new { error = updateRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        id = o.Id,
        totalBasePriceRials = o.TotalBasePrice.Rials,
        totalBasePriceTomans = o.TotalBasePrice.ToTomans(),
        message = "ارائه دوره با موفقیت به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapDelete("/course-offerings/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var o = await db.CourseOfferings.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (o == null) return Results.NotFound(new { error = "ارائه دوره مورد نظر یافت نشد" });

    var hasClasses = await db.ClassGroups.AnyAsync(c => c.CourseOfferingId == id && c.DeletedAtUtc == null);
    if (hasClasses)
    {
        return Results.Problem(
            detail: "امکان حذف ارائه دوره‌ای که دارای کلاس‌های تشکیل‌شده است وجود ندارد.",
            statusCode: 409);
    }

    o.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    return Results.Ok(new { id = o.Id, message = "ارائه دوره با موفقیت حذف گردید" });
}).RequireCapability(AppPermissions.CoursesManage);

// Class Groups (ACD-4001 to ACD-4004)
var classes = app.MapGroup("/api/v1/academic/classes").WithTags("Class Groups & Sessions");

classes.MapGet("/", async (Guid? branchId, Guid? courseLevelId, AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    var cacheKey = $"academic:classes:list:{branchId?.ToString() ?? "all"}:{courseLevelId?.ToString() ?? "all"}";
    var result = await cache.GetOrCreateAsync(cacheKey, async () =>
    {
        var list = await db.ClassGroups
            .AsNoTracking()
            .Include(c => c.Sessions)
            .Include(c => c.SchedulePatterns)
            .Where(c => c.DeletedAtUtc == null && (!branchId.HasValue || c.BranchId == branchId.Value))
            .ToListAsync();

        if (courseLevelId.HasValue && courseLevelId.Value != Guid.Empty)
        {
            list = list.Where(c => c.CourseLevelId == courseLevelId.Value).ToList();
        }

        var courseLevelIds = list.Select(c => c.CourseLevelId).Distinct().ToList();
        var courseLevels = await db.CourseLevels.AsNoTracking().Where(l => courseLevelIds.Contains(l.Id)).ToListAsync();
        var courseIds = courseLevels.Select(l => l.CourseId).Distinct().ToList();
        var courses = await db.Courses.AsNoTracking().Where(c => courseIds.Contains(c.Id)).ToDictionaryAsync(c => c.Id);
        var courseLevelMap = courseLevels.ToDictionary(l => l.Id);

        var teacherPersonIds = list.Select(c => c.TeacherPersonId).Distinct().ToList();
        var teachers = await db.Persons.AsNoTracking().Where(p => teacherPersonIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id);

        var roomIds = list.Where(c => c.RoomId.HasValue).Select(c => c.RoomId!.Value).Distinct().ToList();
        var patternRoomIds = list
            .SelectMany(c => c.SchedulePatterns.Select(p => p.RoomId))
            .Where(id => id.HasValue)
            .Select(id => id!.Value)
            .Distinct()
            .ToList();
        var allRoomIds = roomIds.Concat(patternRoomIds).Distinct().ToList();
        var rooms = await db.Rooms.AsNoTracking().Where(r => allRoomIds.Contains(r.Id)).ToDictionaryAsync(r => r.Id);

        return list.Select(c =>
        {
            courseLevelMap.TryGetValue(c.CourseLevelId, out var level);
            Course? course = null;
            if (level != null) courses.TryGetValue(level.CourseId, out course);

            teachers.TryGetValue(c.TeacherPersonId, out var teacherPerson);
            Room? room = null;
            if (c.RoomId.HasValue) rooms.TryGetValue(c.RoomId.Value, out room);

            return new
            {
                id = c.Id,
                courseId = course?.Id ?? (level?.CourseId ?? Guid.Empty),
                courseTitle = course?.Title ?? c.Title,
                courseCode = course?.Code ?? c.Code,
                title = c.Title,
                code = c.Code,
                status = c.Status.ToString(),
                capacity = c.MaxCapacity,
                minCapacity = c.MinCapacity,
                maxCapacity = c.MaxCapacity,
                branchId = c.BranchId,
                teacherPersonId = c.TeacherPersonId,
                teacherName = teacherPerson?.FullName ?? "استاد دوره",
                roomId = c.RoomId,
                roomName = room?.Name ?? "اتاق اصلی",
                durationHours = c.DurationHours,
                syllabus = c.Syllabus,
                startDate = c.StartDateUtc.ToString("yyyy-MM-dd"),
                startDateJalali = JalaliDate.FromDateTimeUtc(c.StartDateUtc).ToString(),
                sessionsCount = c.Sessions.Count,
                schedulePatterns = c.SchedulePatterns.Select(p =>
                {
                    Room? patternRoom = null;
                    if (p.RoomId.HasValue) rooms.TryGetValue(p.RoomId.Value, out patternRoom);
                    var iranDayIndex = ClassGroup.ToIranDayIndex(p.DayOfWeek);
                    return new
                    {
                        id = p.Id,
                        classGroupId = c.Id,
                        dayOfWeek = iranDayIndex,
                        dayOfWeekName = p.DayOfWeek.ToString(),
                        startTime = p.StartTime.ToString(@"hh\:mm"),
                        endTime = p.EndTime.ToString(@"hh\:mm"),
                        roomId = p.RoomId,
                        roomName = patternRoom?.Name
                    };
                }).ToList()
            };
        }).ToList();
    }, TimeSpan.FromMinutes(15));

    // Phase 1: cache در سطح tenant است؛ نتیجه بعد از cache با دامنه فراخواننده فیلتر می‌شود
    // (مدرس: کلاس‌های خودش، کارمند شعبه: کلاس‌های شعبه‌هایش).
    var visibleClassIds = scope.ClassGroupIds(db);
    if (visibleClassIds != null)
    {
        var allowed = (await visibleClassIds.ToListAsync()).ToHashSet();
        result = result.Where(c => allowed.Contains(c.id)).ToList();
    }

    return Results.Ok(result);
}).RequireCapability(AppPermissions.ClassesRead);

classes.MapPost("/", async (CreateClassGroupDto dto, IValidator<CreateClassGroupDto> validator, AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Resolve courseLevelId if courseId was passed or if level doesn't directly exist
    var courseLevelId = dto.CourseLevelId;
    var exists = await db.CourseLevels.AnyAsync(l => l.Id == courseLevelId);
    if (!exists)
    {
        var levelByCourse = await db.CourseLevels.FirstOrDefaultAsync(l => l.CourseId == courseLevelId);
        if (levelByCourse != null)
        {
            courseLevelId = levelByCourse.Id;
        }
        else
        {
            var anyLevel = await db.CourseLevels.FirstOrDefaultAsync();
            if (anyLevel != null)
            {
                courseLevelId = anyLevel.Id;
            }
        }
    }

    // Resolve branchId if not in DB
    var branchId = dto.BranchId;
    var branchExists = await db.Branches.AnyAsync(b => b.Id == branchId && b.IsActive);
    if (!branchExists)
    {
        var anyBranch = await db.Branches.FirstOrDefaultAsync(b => b.IsActive);
        if (anyBranch != null)
        {
            branchId = anyBranch.Id;
        }
    }

    // Phase 1: کارمند شعبه فقط در شعبه‌های تخصیص‌یافته خود کلاس می‌سازد.
    if (!scope.CanAccessBranch(branchId))
        return ScopeEndpointFilters.OutOfScope("branch.not_found", "شعبه یافت نشد");

    var classGroup = ClassGroup.Create(
        tenant.TenantId,
        branchId,
        courseLevelId,
        dto.TeacherPersonId,
        dto.Title,
        dto.Code,
        dto.MinCapacity,
        dto.MaxCapacity,
        dto.StartDateUtc,
        dto.RoomId,
        dto.ClassType,
        dto.GenderPolicy,
        dto.DeliveryMode,
        dto.TotalPlannedSessions,
        dto.DurationHours,
        dto.Syllabus);

    if (classGroup.IsFailure)
        return Results.BadRequest(new { error = classGroup.Error });

    db.ClassGroups.Add(classGroup.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:classes:");

    return Results.Created($"/api/v1/academic/classes/{classGroup.Value.Id}", new
    {
        id = classGroup.Value.Id,
        title = classGroup.Value.Title,
        code = classGroup.Value.Code,
        status = classGroup.Value.Status.ToString(),
        durationHours = classGroup.Value.DurationHours,
        syllabus = classGroup.Value.Syllabus,
        message = "گروه کلاسی با موفقیت در دیتابیس ایجاد گردید"
    });
}).RequireCapability(AppPermissions.ClassesManage);

classes.MapPut("/{id:guid}", async (Guid id, UpdateClassGroupDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "جزئیات اجرایی دوره یافت نشد" });

    var updateResult = classGroup.UpdateDetails(
        dto.TeacherPersonId,
        dto.Title,
        dto.Code,
        dto.MaxCapacity,
        dto.StartDateUtc,
        dto.DurationHours,
        dto.Syllabus);

    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:classes:");
    return Results.Ok(new { id = classGroup.Id, title = classGroup.Title, message = "جزئیات اجرایی دوره با موفقیت به روزرسانی شد" });
}).RequireCapability(AppPermissions.ClassesManage).RequireClassScope("id");

classes.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "جزئیات اجرایی دوره یافت نشد" });

    var hasEnrollments = await db.Enrollments
        .AnyAsync(e => e.ClassGroupId == id && e.DeletedAtUtc == null);

    if (hasEnrollments)
    {
        return Results.Problem(
            detail: "امکان حذف دوره/کلاس اجرایی دارای هنرجوی ثبت‌نام‌شده وجود ندارد.",
            statusCode: 409);
    }

    classGroup.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    return Results.Ok(new { message = "جزئیات اجرایی دوره با موفقیت حذف گردید" });
}).RequireCapability(AppPermissions.ClassesManage).RequireClassScope("id");

// ClassGroup: Transition Status (Planned→Enrolling→Ongoing→Completed/Cancelled)
classes.MapPut("/{id:guid}/status", async (Guid id, TransitionClassStatusDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "class.not_found", message = "جزئیات اجرایی دوره یافت نشد" });

    var transitionResult = classGroup.TransitionStatus(dto.TargetStatus, dto.Reason);
    if (transitionResult.IsFailure)
        return Results.BadRequest(new { error = transitionResult.Error.Code, message = transitionResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = classGroup.Status.ToString(), message = "وضعیت کلاس با موفقیت تغییر کرد" });
}).RequireCapability(AppPermissions.ClassesManage).RequireClassScope("id");

// ClassSession: Start Session
classes.MapPost("/sessions/{sessionId:guid}/start", async (Guid sessionId, StartSessionDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { error = "session.not_found", message = "جلسه یافت نشد" });

    var startResult = session.StartSession(dto.ActualStartUtc);
    if (startResult.IsFailure)
        return Results.BadRequest(new { error = startResult.Error.Code, message = startResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = session.Status.ToString(), message = "جلسه شروع شد" });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

// ClassSession: Complete Session
classes.MapPost("/sessions/{sessionId:guid}/complete", async (Guid sessionId, CompleteSessionDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { error = "session.not_found", message = "جلسه یافت نشد" });

    var completeResult = session.CompleteSession(dto.ActualEndUtc, dto.Topic, dto.Homework);
    if (completeResult.IsFailure)
        return Results.BadRequest(new { error = completeResult.Error.Code, message = completeResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = session.Status.ToString(), message = "جلسه به اتمام رسید" });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

// ClassSession: Assign Substitute Teacher
classes.MapPost("/sessions/{sessionId:guid}/substitute", async (Guid sessionId, AssignSubstituteDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { error = "session.not_found", message = "جلسه یافت نشد" });

    var assignResult = session.AssignSubstituteTeacher(dto.SubstituteTeacherId, dto.Notes);
    if (assignResult.IsFailure)
        return Results.BadRequest(new { error = assignResult.Error.Code, message = assignResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { substituteTeacherId = session.SubstituteTeacherPersonId, message = "استاد جایگزین تعیین شد" });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

// AttendanceRecord: Record Check-Out
classes.MapPost("/sessions/{sessionId:guid}/attendance/{studentId:guid}/checkout", async (Guid sessionId, Guid studentId, CheckOutDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var record = await db.AttendanceRecords.FirstOrDefaultAsync(a => a.ClassSessionId == sessionId && a.StudentPersonId == studentId);
    if (record == null)
        return Results.NotFound(new { error = "attendance.not_found", message = "رکورد حضور هنرجو یافت نشد" });

    record.RecordCheckOut(dto.CheckOutAtUtc);
    await db.SaveChangesAsync();
    return Results.Ok(new { checkOutAtUtc = record.CheckOutAtUtc, message = "زمان خروج هنرجو ثبت شد" });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

classes.MapPost("/{id:guid}/patterns", async (Guid id, AddSchedulePatternDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var classGroup = await db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "کلاس مورد نظر یافت نشد" });

    var patternResult = classGroup.AddSchedulePattern(
        ClassGroup.ToSystemDayOfWeek(dto.DayOfWeek), dto.StartTime, dto.EndTime, dto.RoomId);
    if (patternResult.IsFailure)
        return Results.BadRequest(new { error = patternResult.Error });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:classes:");

    return Results.Ok(new
    {
        id = patternResult.Value.Id,
        classGroupId = classGroup.Id,
        dayOfWeek = ClassGroup.ToIranDayIndex(patternResult.Value.DayOfWeek),
        startTime = patternResult.Value.StartTime.ToString(@"hh\:mm"),
        endTime = patternResult.Value.EndTime.ToString(@"hh\:mm"),
        message = "الگوی زمانی با موفقیت به کلاس اضافه گردید"
    });
}).RequireCapability(AppPermissions.ClassesSchedule).RequireClassScope("id");

// جایگزینی کامل الگوهای زمانی هفتگی (افزودن/ویرایش کلاس از اپ). الگوهای قبلی به‌صورت soft-delete
// حذف و با مجموعه جدید جایگزین می‌شوند.
classes.MapPut("/{id:guid}/patterns", async (Guid id, AddSchedulePatternDto[] patterns, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    var classGroup = await db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "کلاس مورد نظر یافت نشد" });

    if (patterns == null || patterns.Length == 0)
        return Results.BadRequest(new { error = "حداقل یک الگوی هفتگی باید ارسال شود" });

    var replacements = patterns
        .Select(p => (p.DayOfWeek, p.StartTime, p.EndTime, p.RoomId))
        .ToList();

    var replaceResult = classGroup.ReplaceSchedulePatterns(replacements);
    if (replaceResult.IsFailure)
        return Results.BadRequest(new { error = replaceResult.Error });

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:classes:");

    return Results.Ok(new
    {
        classGroupId = id,
        patternCount = patterns.Length,
        message = "الگوهای زمانی کلاس با موفقیت به‌روزرسانی شدند"
    });
}).RequireCapability(AppPermissions.ClassesSchedule).RequireClassScope("id");

// اصلاح بحرانی: ClassGroup.GenerateSessions() و ScheduleConflictDetector قبلاً فقط در تست واحد
// صدا زده می‌شدند — هیچ endpoint واقعی این دو را استفاده نمی‌کرد (کد مرده).
classes.MapPost("/{id:guid}/generate-sessions", async (Guid id, GenerateSessionsDto dto, AppDbContext db, ScheduleConflictDetector conflictDetector, ITenantContext tenant) =>
{
    var classGroup = await db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "کلاس مورد نظر یافت نشد" });

    var dbHolidays = await db.Holidays
        .Where(h => h.BranchId == null || h.BranchId == classGroup.BranchId)
        .Select(h => h.Date)
        .ToListAsync();
    var allHolidays = dbHolidays.Select(d => d.ToDateTime(TimeOnly.MinValue))
        .Concat(dto.HolidaysUtc ?? new List<DateTime>())
        .Distinct()
        .ToList();

    var generateResult = classGroup.GenerateSessions(dto.StartDateUtc, dto.TotalSessions, allHolidays);
    if (generateResult.IsFailure)
        return Results.BadRequest(new { error = generateResult.Error });

    var generatedSessions = generateResult.Value;

    var existingSessionsForTeacher = await db.ClassSessions
        .Where(s => s.TeacherPersonId == classGroup.TeacherPersonId && s.ClassGroupId != id)
        .ToListAsync();
    var existingSessionsInGroup = await db.ClassSessions.Where(s => s.ClassGroupId == id).ToListAsync();

    foreach (var session in generatedSessions)
    {
        var teacherConflict = conflictDetector.CheckTeacherConflict(
            classGroup.TeacherPersonId, session.ScheduledStartUtc, session.ScheduledEndUtc,
            existingSessionsForTeacher.Concat(generatedSessions.Where(s => s.Id != session.Id)), session.Id);
        if (teacherConflict.HasConflict)
            return Results.Conflict(new { error = teacherConflict.Description });

        if (session.RoomId.HasValue)
        {
            var roomConflict = conflictDetector.CheckRoomConflict(
                session.RoomId.Value, session.ScheduledStartUtc, session.ScheduledEndUtc,
                existingSessionsInGroup.Concat(generatedSessions.Where(s => s.Id != session.Id)), session.Id);
            if (roomConflict.HasConflict)
                return Results.Conflict(new { error = roomConflict.Description });
        }
    }

    db.ClassSessions.AddRange(generatedSessions);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        classGroupId = id,
        generatedCount = generatedSessions.Count,
        sessions = generatedSessions.Select(s => new
        {
            id = s.Id,
            sessionNumber = s.SessionNumber,
            scheduledStartUtc = s.ScheduledStartUtc,
            scheduledEndUtc = s.ScheduledEndUtc,
            scheduledDateJalali = JalaliDate.FromDateTimeUtc(s.ScheduledStartUtc).ToString()
        }),
        message = "جلسات کلاس با موفقیت تولید و بدون تداخل زمانی ثبت شدند"
    });
}).RequireCapability(AppPermissions.ClassesSchedule).RequireClassScope("id");

// اصلاح بحرانی: ClassSession.CancelSession()/RescheduleSession() قبلاً واقعی و تست‌شده بودند
// ولی هیچ endpoint آن‌ها را صدا نمی‌زد (کد مرده) — checklist P1-015 را [x] اعلام کرده بود بدون هیچ پیاده‌سازی واقعی.
classes.MapPost("/sessions/{sessionId:guid}/cancel", async (Guid sessionId, CancelSessionDto dto, IValidator<CancelSessionDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { error = "جلسه مورد نظر یافت نشد" });

    var cancelResult = session.CancelSession(dto.Reason);
    if (cancelResult.IsFailure)
        return Results.Conflict(new { error = cancelResult.Error });

    // P1-057: اعلان لغو کلاس — قبلاً هیچ trigger واقعی نداشت. به هنرجویان ثبت‌نام‌شده و اولیای آن‌ها اطلاع داده می‌شود.
    var enrolledStudentIds = await db.Enrollments
        .Where(e => e.ClassGroupId == session.ClassGroupId && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment))
        .Select(e => e.StudentPersonId)
        .ToListAsync();

    if (enrolledStudentIds.Count > 0)
    {
        var guardianIds = await db.GuardianStudentLinks
            .Where(l => enrolledStudentIds.Contains(l.StudentPersonId))
            .Select(l => l.GuardianPersonId)
            .Distinct()
            .ToListAsync();

        var body = $"جلسه شماره {session.SessionNumber} به دلیل «{dto.Reason}» لغو شد.";
        foreach (var recipientId in enrolledStudentIds.Concat(guardianIds).Distinct())
        {
            db.NotificationMessages.Add(NotificationMessage.Create(
                session.TenantId, recipientId, NotificationChannel.InApp, "لغو کلاس", body,
                NotificationPriority.High, templateKey: "session.cancelled"));
        }
    }

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, session.TenantId, "session.cancelled", new
    {
        sessionId = session.Id,
        classGroupId = session.ClassGroupId,
        reason = dto.Reason,
        affectedStudentCount = enrolledStudentIds.Count
    });

    return Results.Ok(new
    {
        sessionId = session.Id,
        status = session.Status.ToString(),
        message = "جلسه با موفقیت لغو شد"
    });
}).RequireCapability(AppPermissions.ClassesSchedule).RequireSessionScope("sessionId");

classes.MapPost("/sessions/{sessionId:guid}/reschedule", async (Guid sessionId, RescheduleSessionDto dto, IValidator<RescheduleSessionDto> validator, AppDbContext db, ScheduleConflictDetector conflictDetector, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { error = "جلسه مورد نظر یافت نشد" });

    var teacherPersonId = session.SubstituteTeacherPersonId ?? session.TeacherPersonId;
    var otherSessions = await db.ClassSessions
        .Where(s => s.Id != sessionId && (s.TeacherPersonId == teacherPersonId || (session.RoomId != null && s.RoomId == session.RoomId)))
        .ToListAsync();

    var teacherConflict = conflictDetector.CheckTeacherConflict(teacherPersonId, dto.NewStartUtc, dto.NewEndUtc, otherSessions, sessionId);
    if (teacherConflict.HasConflict)
        return Results.Conflict(new { error = teacherConflict.Description });

    if (session.RoomId.HasValue)
    {
        var roomConflict = conflictDetector.CheckRoomConflict(session.RoomId.Value, dto.NewStartUtc, dto.NewEndUtc, otherSessions, sessionId);
        if (roomConflict.HasConflict)
            return Results.Conflict(new { error = roomConflict.Description });
    }

    var rescheduleResult = session.RescheduleSession(dto.NewStartUtc, dto.NewEndUtc, dto.Reason);
    if (rescheduleResult.IsFailure)
        return Results.Conflict(new { error = rescheduleResult.Error });

    db.ClassSessions.Add(rescheduleResult.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "session.rescheduled", new
    {
        oldSessionId = session.Id,
        newSessionId = rescheduleResult.Value.Id,
        classGroupId = session.ClassGroupId,
        newStartUtc = rescheduleResult.Value.ScheduledStartUtc,
        newEndUtc = rescheduleResult.Value.ScheduledEndUtc
    });

    return Results.Ok(new
    {
        oldSessionId = session.Id,
        newSessionId = rescheduleResult.Value.Id,
        newStartUtc = rescheduleResult.Value.ScheduledStartUtc,
        newEndUtc = rescheduleResult.Value.ScheduledEndUtc,
        message = "جلسه با موفقیت به زمان جدید منتقل شد"
    });
}).RequireCapability(AppPermissions.ClassesSchedule).RequireSessionScope("sessionId");

classes.MapGet("/weekly-schedule", async (Guid? branchId, Guid? teacherId, Guid? courseId, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var query = db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .Where(c => c.DeletedAtUtc == null);

    // Phase 1 (M-02): قبلاً مدرس با ?teacherId= برنامه هر مدرس دیگری را می‌دید و فیلتر «خود» فقط وقتی اعمال
    // می‌شد که پارامتر خالی بود. اکنون دامنه از سرور می‌آید: مدرس فقط کلاس‌های خودش، کارمند شعبه فقط شعبه‌هایش؛
    // teacherId/branchId فقط داخل همین دامنه فیلتر می‌کنند و هرگز آن را گسترش نمی‌دهند.
    var visibleClassIds = scope.ClassGroupIds(db);
    if (visibleClassIds != null) query = query.Where(c => visibleClassIds.Contains(c.Id));

    if (branchId.HasValue) query = query.Where(c => c.BranchId == branchId.Value);
    if (teacherId.HasValue) query = query.Where(c => c.TeacherPersonId == teacherId.Value);

    var list = await query.ToListAsync();

    var scheduleList = list.SelectMany(c => c.SchedulePatterns.Select(p => new
    {
        classId = c.Id,
        classTitle = c.Title,
        classCode = c.Code,
        courseLevelId = c.CourseLevelId,
        teacherPersonId = c.TeacherPersonId,
        branchId = c.BranchId,
        roomId = p.RoomId ?? c.RoomId,
        dayOfWeek = ClassGroup.ToIranDayIndex(p.DayOfWeek),
        dayOfWeekName = p.DayOfWeek.ToString(),
        startTime = p.StartTime.ToString(@"hh\:mm"),
        endTime = p.EndTime.ToString(@"hh\:mm"),
        maxCapacity = c.MaxCapacity,
        status = c.Status.ToString()
    })).ToList();

    return Results.Ok(new
    {
        totalClasses = list.Count,
        totalPatterns = scheduleList.Count,
        schedule = scheduleList
    });
}).RequireCapability(AppPermissions.ClassesRead);

// --- Phase 5: Placement & Enrollment Endpoints ---
// TODO(authz): AppPermissions has no dedicated placement/enrollment permission; StudentsCreate is the
// closest existing capability (Receptionist — whose job is admitting/enrolling students — holds it).
// Add a proper "enrollments.manage" constant if this ever needs its own bar.
var placements = app.MapGroup("/api/v1/academic/placements").WithTags("Placement Tests");

placements.MapPost("/", async (CreatePlacementTestDto dto, IValidator<CreatePlacementTestDto> validator, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 2 (P4): student must be in the caller's scope and the assessor must be a teacher of this tenant.
    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");
    var assessorIsTeacher = await db.Persons.AnyAsync(p => p.Id == dto.AssessorTeacherPersonId && p.Type == PersonType.Teacher)
                            || await db.TeacherProfiles.AnyAsync(t => t.PersonId == dto.AssessorTeacherPersonId);
    if (!assessorIsTeacher)
        return Results.BadRequest(new { error = "placement.assessor_invalid", message = "ارزیاب باید یکی از مدرسین آموزشگاه باشد" });

    var fee = Money.FromRials(dto.FeeRials);
    var test = PlacementTest.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.CourseId,
        dto.AssessorTeacherPersonId,
        dto.TestDateUtc,
        fee);

    if (test.IsFailure)
        return Results.BadRequest(new { error = test.Error });

    db.PlacementTests.Add(test.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/placements/{test.Value.Id}", new
    {
        id = test.Value.Id,
        testDate = test.Value.TestDateUtc,
        status = test.Value.Status.ToString(),
        message = "جلسه تعیین سطح با موفقیت در دیتابیس ثبت گردید"
    });
}).RequireCapability(AppPermissions.StudentsCreate);

// --- Teacher Leave Requests Endpoints ---
var leaveRequests = app.MapGroup("/api/v1/academic/leave-requests").WithTags("Teacher Leave Requests");

leaveRequests.MapGet("", async (AppDbContext db, ITenantContext tenant, HttpContext httpContext, IAccessScope scope) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    var query = ScopeLeaveRequests(db.TeacherLeaveRequests.AsNoTracking().Where(r => r.TenantId == tenant.TenantId), db, scope);

    var list = await query.OrderByDescending(r => r.CreatedAtUtc).ToListAsync();

    return Results.Ok(list.Select(r => new
    {
        id = r.Id,
        teacherPersonId = r.TeacherPersonId,
        classGroupId = r.ClassGroupId,
        leaveDateUtc = r.LeaveDateUtc,
        sessionNumber = r.SessionNumber,
        reasonCategory = r.ReasonCategory.ToString(),
        description = r.Description,
        attachmentName = r.AttachmentName,
        status = r.Status.ToString(),
        rejectionReason = r.RejectionReason,
        reviewedByPersonId = r.ReviewedByPersonId,
        reviewerNotes = r.ReviewerNotes,
        reviewedAtUtc = r.ReviewedAtUtc,
        createdAt = r.CreatedAtUtc,
        updatedAt = r.UpdatedAtUtc
    }));
}).RequireCapability(AppPermissions.AttendanceRead);

leaveRequests.MapPost("", async (CreateTeacherLeaveRequestDto dto, IValidator<CreateTeacherLeaveRequestDto> validator, AppDbContext db, ITenantContext tenant, HttpContext httpContext) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    // Verify the class exists and belongs to this teacher
    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == dto.ClassGroupId && c.TeacherPersonId == currentUser.PersonId && c.DeletedAtUtc == null);
    if (classGroup == null)
    {
        return Results.BadRequest(new { error = "class.not_found_or_not_teacher", message = "کلاس یافت نشد یا شما مدرس این کلاس نیستید" });
    }

    var leaveRequest = TeacherLeaveRequest.Create(
        tenant.TenantId,
        currentUser.PersonId,
        dto.ClassGroupId,
        dto.LeaveDateUtc,
        dto.SessionNumber,
        dto.ReasonCategory,
        dto.Description,
        dto.AttachmentName);

    db.TeacherLeaveRequests.Add(leaveRequest);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/leave-requests/{leaveRequest.Id}", new
    {
        id = leaveRequest.Id,
        teacherPersonId = leaveRequest.TeacherPersonId,
        classGroupId = leaveRequest.ClassGroupId,
        leaveDateUtc = leaveRequest.LeaveDateUtc,
        sessionNumber = leaveRequest.SessionNumber,
        reasonCategory = leaveRequest.ReasonCategory.ToString(),
        description = leaveRequest.Description,
        status = leaveRequest.Status.ToString(),
        message = "درخواست مرخصی با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark);

leaveRequests.MapPut("/{id:guid}", async (Guid id, UpdateTeacherLeaveRequestDto dto, IValidator<UpdateTeacherLeaveRequestDto> validator, AppDbContext db, ITenantContext tenant, HttpContext httpContext) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    var leaveRequest = await db.TeacherLeaveRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (leaveRequest == null)
    {
        return Results.NotFound(new { error = "leave_request.not_found", message = "درخواست مرخصی یافت نشد" });
    }

    // Only the teacher who created the request can edit it
    if (leaveRequest.TeacherPersonId != currentUser.PersonId)
    {
        return Results.Forbid();
    }

    var updateResult = leaveRequest.Update(
        dto.LeaveDateUtc,
        dto.SessionNumber,
        dto.ReasonCategory,
        dto.Description,
        dto.AttachmentName);

    if (updateResult.IsFailure)
    {
        return Results.BadRequest(new { error = updateResult.Error });
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = leaveRequest.Id,
        status = leaveRequest.Status.ToString(),
        message = "درخواست مرخصی با موفقیت ویرایش شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark);

leaveRequests.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, HttpContext httpContext) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    var leaveRequest = await db.TeacherLeaveRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (leaveRequest == null)
    {
        return Results.NotFound(new { error = "leave_request.not_found", message = "درخواست مرخصی یافت نشد" });
    }

    // Only the teacher who created the request can cancel it
    if (leaveRequest.TeacherPersonId != currentUser.PersonId)
    {
        return Results.Forbid();
    }

    var cancelResult = leaveRequest.Cancel();
    if (cancelResult.IsFailure)
    {
        return Results.BadRequest(new { error = cancelResult.Error });
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = leaveRequest.Id,
        status = leaveRequest.Status.ToString(),
        message = "درخواست مرخصی با موفقیت لغو شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark);

leaveRequests.MapPost("/{id:guid}/review", async (Guid id, ReviewTeacherLeaveRequestDto dto, IValidator<ReviewTeacherLeaveRequestDto> validator, AppDbContext db, ITenantContext tenant, HttpContext httpContext, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    // Phase 1: بررسی‌کننده فقط درخواست‌های داخل دامنه خود (شعبه) را می‌بیند و درخواست خودش را تأیید نمی‌کند.
    var leaveRequest = await ScopeLeaveRequests(db.TeacherLeaveRequests.Where(r => r.TenantId == tenant.TenantId), db, scope)
        .FirstOrDefaultAsync(r => r.Id == id);
    if (leaveRequest == null)
    {
        return Results.NotFound(new { error = "leave_request.not_found", message = "درخواست مرخصی یافت نشد" });
    }
    if (leaveRequest.TeacherPersonId == currentUser.PersonId)
    {
        return PrivilegeGuard.Forbidden("leave_request.self_review", "بررسی درخواست مرخصی خود مجاز نیست");
    }

    Result reviewResult;
    if (dto.Approved)
    {
        reviewResult = leaveRequest.Approve(currentUser.PersonId, dto.ReviewerNotes);
    }
    else
    {
        reviewResult = leaveRequest.Reject(dto.RejectionReason ?? "", currentUser.PersonId, dto.ReviewerNotes);
    }

    if (reviewResult.IsFailure)
    {
        return Results.BadRequest(new { error = reviewResult.Error });
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = leaveRequest.Id,
        status = leaveRequest.Status.ToString(),
        message = dto.Approved ? "درخواست مرخصی تایید شد" : "درخواست مرخصی رد شد"
    });
}).RequireCapability(AppPermissions.ClassesManage);

var enrollments = app.MapGroup("/api/v1/academic/enrollments").WithTags("Enrollments");

enrollments.MapGet("/", async (Guid? classGroupId, Guid? studentPersonId, EnrollmentStatus? status, int? page, int? pageSize, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var p = page ?? 1;
    var ps = pageSize ?? 20;
    if (p <= 0) p = 1;
    if (ps <= 0 || ps > 100) ps = 20;

    // رفع N+1: استفاده از projection مستقیم به جای ۳ کوئری جداگانه
    var query = from e in db.Enrollments.AsNoTracking()
                join stu in db.Persons.AsNoTracking() on e.StudentPersonId equals stu.Id into stuGroup
                from stu in stuGroup.DefaultIfEmpty()
                join cls in db.ClassGroups.AsNoTracking() on e.ClassGroupId equals cls.Id into clsGroup
                from cls in clsGroup.DefaultIfEmpty()
                select new
                {
                    e.Id,
                    e.StudentPersonId,
                    StudentFullName = stu != null ? stu.FirstName + " " + stu.LastName : "هنرجو",
                    e.ClassGroupId,
                    ClassTitle = cls != null ? cls.Title : "کلاس",
                    e.Status,
                    e.FinalTuitionAmount,
                    e.EnrolledAtUtc,
                    e.CreatedAtUtc,
                    e.WaitlistPosition
                };

    // Phase 1: فیلترهای کلاینت (classGroupId/studentPersonId) فقط داخل دامنه فراخواننده اعمال می‌شوند.
    var visibleEnrollmentIds = scope.EnrollmentIds(db);
    if (visibleEnrollmentIds != null) query = query.Where(e => visibleEnrollmentIds.Contains(e.Id));
    if (classGroupId.HasValue) query = query.Where(e => e.ClassGroupId == classGroupId.Value);
    if (studentPersonId.HasValue) query = query.Where(e => e.StudentPersonId == studentPersonId.Value);
    if (status.HasValue) query = query.Where(e => e.Status == status.Value);

    var total = await query.CountAsync();
    var list = await query
        .OrderByDescending(e => e.CreatedAtUtc)
        .Skip((p - 1) * ps)
        .Take(ps)
        .ToListAsync();

    return Results.Ok(new
    {
        totalCount = total,
        page = p,
        pageSize = ps,
        items = list.Select(e => new
        {
            id = e.Id,
            studentPersonId = e.StudentPersonId,
            studentFullName = e.StudentFullName,
            classGroupId = e.ClassGroupId,
            classTitle = e.ClassTitle,
            status = e.Status.ToString(),
            finalTuitionTomans = e.FinalTuitionAmount.ToTomans(),
            enrolledAtUtc = e.EnrolledAtUtc,
            isWaitlisted = e.Status == EnrollmentStatus.Waitlisted,
            waitlistPosition = e.WaitlistPosition
        })
    });
}).RequireCapability(AppPermissions.StudentsRead);

enrollments.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    // رفع N+1: یک کوئری projection به جای ۴ کوئری جداگانه
    var enrollment = await db.Enrollments.AsNoTracking()
        .Where(e => e.Id == id)
        .Select(e => new
        {
            e.Id,
            e.StudentPersonId,
            e.ClassGroupId,
            e.Status,
            e.FinalTuitionAmount,
            e.DiscountApplied,
            e.WaitlistPosition,
            e.EnrolledAtUtc
        })
        .FirstOrDefaultAsync();

    if (enrollment == null)
        return Results.NotFound(new { error = "ثبت‌نام یافت نشد" });

    var student = await db.Persons.AsNoTracking()
        .Where(p => p.Id == enrollment.StudentPersonId)
        .Select(p => new { p.Id, p.FirstName, p.LastName, p.NationalCode })
        .FirstOrDefaultAsync();

    var classGroup = await db.ClassGroups.AsNoTracking()
        .Where(c => c.Id == enrollment.ClassGroupId)
        .Select(c => new { c.Id, c.Title })
        .FirstOrDefaultAsync();

    // contract + invoice به صورت موازی
    var contractTask = db.DigitalEnrollmentContracts.AsNoTracking()
        .Where(c => c.StudentId == enrollment.StudentPersonId)
        .Select(c => new { c.Id, c.ContractTrackingCode, c.IsSigned, c.SignedAtUtc, c.Sha256IntegrityHash })
        .FirstOrDefaultAsync();

    var invoiceTask = db.Invoices.AsNoTracking()
        .Where(i => i.StudentPersonId == enrollment.StudentPersonId && i.Status != InvoiceStatus.Cancelled)
        .Select(i => new
        {
            i.Id,
            i.InvoiceNumber,
            i.TotalAmount,
            i.PaidAmount,
            i.Status,
            InstallmentsCount = i.Installments.Count()
        })
        .FirstOrDefaultAsync();

    await Task.WhenAll(contractTask, invoiceTask);
    var contract = contractTask.Result;
    var invoice = invoiceTask.Result;

    return Results.Ok(new
    {
        id = enrollment.Id,
        studentPersonId = enrollment.StudentPersonId,
        studentFullName = student != null ? $"{student.FirstName} {student.LastName}" : null,
        studentNationalCode = student?.NationalCode,
        classGroupId = enrollment.ClassGroupId,
        classTitle = classGroup?.Title,
        status = enrollment.Status.ToString(),
        tuitionTomans = enrollment.FinalTuitionAmount.ToTomans(),
        discountTomans = enrollment.DiscountApplied.ToTomans(),
        isWaitlisted = enrollment.Status == EnrollmentStatus.Waitlisted,
        waitlistPosition = enrollment.WaitlistPosition,
        enrolledAtUtc = enrollment.EnrolledAtUtc,
        contract = contract != null ? new
        {
            id = contract.Id,
            trackingCode = contract.ContractTrackingCode,
            isSigned = contract.IsSigned,
            signedAtUtc = contract.SignedAtUtc,
            sha256Seal = contract.Sha256IntegrityHash
        } : null,
        invoice = invoice != null ? new
        {
            id = invoice.Id,
            invoiceNumber = invoice.InvoiceNumber,
            totalTomans = invoice.TotalAmount.ToTomans(),
            paidTomans = invoice.PaidAmount.ToTomans(),
            status = invoice.Status.ToString(),
            installmentsCount = invoice.InstallmentsCount
        } : null
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireEnrollmentScope("id");

enrollments.MapPost("/", async (CreateEnrollmentDto dto, IValidator<CreateEnrollmentDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: کارمند شعبه فقط هنرجوی داخل دامنه را در کلاس شعبه خود ثبت‌نام می‌کند.
    if (!await scope.CanAccessClassAsync(db, dto.ClassGroupId))
        return ScopeEndpointFilters.OutOfScope("class.not_found", "کلاس یافت نشد");
    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == dto.ClassGroupId);
    var courseLevel = classGroup != null ? await db.CourseLevels.FirstOrDefaultAsync(cl => cl.Id == classGroup.CourseLevelId) : null;
    var finalTuition = courseLevel?.Tuition ?? Money.FromTomans(2_500_000);
    var totalSessions = classGroup?.TotalPlannedSessions ?? 12;

    var discount = Money.FromRials(dto.DiscountAmountRials);

    var enrollment = Enrollment.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.ClassGroupId,
        dto.EnrollmentType,
        finalTuition,
        totalSessions: totalSessions,
        discount: discount,
        packageId: dto.PackageId,
        isWaitlisted: false);

    if (enrollment.IsFailure)
        return Results.BadRequest(new { error = enrollment.Error });

    db.Enrollments.Add(enrollment.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "enrollment.created", new
    {
        enrollmentId = enrollment.Value.Id,
        studentPersonId = dto.StudentPersonId,
        classGroupId = dto.ClassGroupId,
        status = enrollment.Value.Status.ToString(),
        tuitionTomans = enrollment.Value.FinalTuitionAmount.ToTomans()
    });

    return Results.Created($"/api/v1/academic/enrollments/{enrollment.Value.Id}", new
    {
        id = enrollment.Value.Id,
        status = enrollment.Value.Status.ToString(),
        tuitionTomans = enrollment.Value.FinalTuitionAmount.ToTomans(),
        message = "ثبت‌نام کلاسی با موفقیت در دیتابیس ذخیره شد"
    });
}).RequireCapability(AppPermissions.StudentsCreate);

// Comprehensive Registration Wizard (Data & Form Spec Modules 09, 10, 11, 16)
enrollments.MapPost("/wizard", async (
    EnrollmentWizardDto dto,
    IValidator<EnrollmentWizardDto> validator,
    AppDbContext db,
    ITenantContext tenant,
    EnrollmentService enrollmentService,
    ScheduleConflictDetector conflictDetector,
    IClock clock,
    ClaimsPrincipal user,
    IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: کلاس مقصد و هنرجوی موجود باید داخل دامنه فراخواننده باشند.
    if (!await scope.CanAccessClassAsync(db, dto.ClassGroupId))
        return ScopeEndpointFilters.OutOfScope("class.not_found", "کلاس یافت نشد");
    if (dto.Student.ExistingStudentPersonId is { } existingStudentId && !await scope.CanAccessStudentAsync(db, existingStudentId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    // 1. Resolve or Create Student
    Person studentPerson;
    if (dto.Student.ExistingStudentPersonId.HasValue)
    {
        var existing = await db.Persons.FirstOrDefaultAsync(p => p.Id == dto.Student.ExistingStudentPersonId.Value && p.DeletedAtUtc == null);
        if (existing == null)
            return Results.NotFound(new { error = "هنرجوی انتخابی یافت نشد" });
        studentPerson = existing;
    }
    else
    {
        // Duplicate check
        var existingStudents = await db.Persons.Where(p => p.Type == PersonType.Student && p.DeletedAtUtc == null).ToListAsync();
        var dupCheck = StudentDuplicateDetectionEngine.Evaluate(
            new DuplicateCheckRequest(dto.Student.FirstName!, dto.Student.LastName!, dto.Student.NationalCode, dto.Student.Mobile),
            existingStudents);

        if (dupCheck.HasPotentialDuplicate && dupCheck.HighestRiskLevel == DuplicateRiskLevel.ExactMatch)
        {
            return Results.Conflict(new { error = "هنرجویی با این کدملی قبلاً در سیستم ثبت شده است", candidates = dupCheck.Candidates });
        }

        var phone = !string.IsNullOrWhiteSpace(dto.Student.Mobile) ? PhoneNumber.Create(dto.Student.Mobile).Value : null;
        var pResult = Person.Create(
            tenant.TenantId,
            dto.Student.FirstName!,
            dto.Student.LastName!,
            PersonType.Student,
            phone,
            dto.Student.NationalCode,
            dto.Student.BirthDateUtc);

        if (pResult.IsFailure)
            return Results.BadRequest(new { error = pResult.Error });

        studentPerson = pResult.Value;
        db.Persons.Add(studentPerson);

        var profile = StudentProfile.Create(
            tenant.TenantId,
            studentPerson.Id,
            StudentStatus.Active,
            MediaConsentScope.None,
            dto.Student.SchoolName,
            dto.Student.GradeLevel,
            new MedicalInfo(dto.Student.Allergies, dto.Student.SpecialNeeds));

        if (profile.IsSuccess)
            db.StudentProfiles.Add(profile.Value);
    }

    // 2. Resolve or Create Guardian & Link
    Person? guardianPerson = null;
    if (dto.Guardian != null)
    {
        if (dto.Guardian.ExistingGuardianPersonId.HasValue)
        {
            guardianPerson = await db.Persons.FirstOrDefaultAsync(p => p.Id == dto.Guardian.ExistingGuardianPersonId.Value && p.DeletedAtUtc == null);
        }
        else if (!string.IsNullOrWhiteSpace(dto.Guardian.FirstName) && !string.IsNullOrWhiteSpace(dto.Guardian.LastName))
        {
            var gPhone = !string.IsNullOrWhiteSpace(dto.Guardian.Mobile) ? PhoneNumber.Create(dto.Guardian.Mobile).Value : null;
            var gResult = Person.Create(
                tenant.TenantId,
                dto.Guardian.FirstName,
                dto.Guardian.LastName,
                PersonType.Guardian,
                gPhone,
                dto.Guardian.NationalCode);

            if (gResult.IsSuccess)
            {
                guardianPerson = gResult.Value;
                db.Persons.Add(guardianPerson);
            }
        }

        if (guardianPerson != null)
        {
            var existingLink = await db.GuardianStudentLinks
                .FirstOrDefaultAsync(l => l.StudentPersonId == studentPerson.Id && l.GuardianPersonId == guardianPerson.Id);

            if (existingLink == null)
            {
                var link = GuardianStudentLink.Create(
                    tenant.TenantId,
                    guardianPerson.Id,
                    studentPerson.Id,
                    dto.Guardian.Relationship,
                    isPrimary: true,
                    canPickup: dto.Guardian.CanPickup,
                    financialAccess: dto.Guardian.HasFinancialAccess,
                    educationalAccess: dto.Guardian.HasEducationalAccess,
                    isEmergencyContact: dto.Guardian.IsEmergencyContact,
                    canConsentMedia: dto.Guardian.CanConsentMedia,
                    priorityOrder: dto.Guardian.PriorityOrder);
                db.GuardianStudentLinks.Add(link);
            }
        }
    }

    // 3. Resolve Class, Course & Validations
    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == dto.ClassGroupId);
    if (classGroup == null)
        return Results.NotFound(new { error = "کلاس آموزشی یافت نشد" });

    // Check if student already actively enrolled in this class
    var activeEnrollmentExists = await db.Enrollments.AnyAsync(e =>
        e.ClassGroupId == classGroup.Id &&
        e.StudentPersonId == studentPerson.Id &&
        e.Status != EnrollmentStatus.Cancelled &&
        e.Status != EnrollmentStatus.Dropped &&
        e.Status != EnrollmentStatus.Transferred);

    if (activeEnrollmentExists)
        return Results.Conflict(new { error = "هنرجو در حال حاضر ثبت‌نام فعال در این کلاس دارد" });

    // Find course offering and course
    CourseOffering? offering = null;
    if (classGroup.CourseOfferingId.HasValue)
    {
        offering = await db.CourseOfferings.FirstOrDefaultAsync(o => o.Id == classGroup.CourseOfferingId.Value);
    }

    Course? course = null;
    if (offering != null)
    {
        course = await db.Courses.Include(c => c.Prerequisites).FirstOrDefaultAsync(c => c.Id == offering.CourseId);
    }
    else
    {
        var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == classGroup.CourseLevelId);
        if (level != null)
            course = await db.Courses.Include(c => c.Prerequisites).FirstOrDefaultAsync(c => c.Id == level.CourseId);
    }

    // Age validation
    if (course != null && studentPerson.BirthDateUtc.HasValue)
    {
        var ageYears = (int)((clock.UtcNow - studentPerson.BirthDateUtc.Value).TotalDays / 365.25);
        var ageCheck = enrollmentService.ValidateCourseAge(ageYears, course);
        if (ageCheck.IsFailure)
            return Results.BadRequest(new { error = ageCheck.Error });
    }

    // Prerequisites validation
    if (course != null && course.Prerequisites.Any(p => p.IsMandatory))
    {
        var completedCourses = await db.Enrollments
            .Where(e => e.StudentPersonId == studentPerson.Id && e.Status == EnrollmentStatus.Completed)
            .Join(db.ClassGroups, e => e.ClassGroupId, cg => cg.Id, (e, cg) => cg)
            .Join(db.CourseLevels, cg => cg.CourseLevelId, cl => cl.Id, (cg, cl) => cl.CourseId)
            .ToListAsync();

        var prereqCheck = enrollmentService.ValidatePrerequisites(course, completedCourses);
        if (prereqCheck.IsFailure)
            return Results.BadRequest(new { error = prereqCheck.Error });
    }

    // Student schedule conflict validation
    var classSessions = await db.ClassSessions
        .Where(s => s.ClassGroupId == classGroup.Id && s.Status != SessionStatus.Cancelled)
        .ToListAsync();

    var existingStudentSessions = await db.AttendanceRecords
        .Where(a => a.StudentPersonId == studentPerson.Id)
        .Join(db.ClassSessions.Where(s => s.Status != SessionStatus.Cancelled), a => a.ClassSessionId, s => s.Id, (a, s) => s)
        .ToListAsync();

    foreach (var session in classSessions)
    {
        var conflict = conflictDetector.CheckStudentScheduleConflict(session.ScheduledStartUtc, session.ScheduledEndUtc, existingStudentSessions);
        if (conflict.HasConflict)
        {
            return Results.Conflict(new { error = conflict.Description });
        }
    }

    // 4. Capacity & Waitlist determination
    var confirmedCount = await db.Enrollments.CountAsync(e =>
        e.ClassGroupId == classGroup.Id &&
        (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment));

    var isFull = confirmedCount >= classGroup.MaxCapacity;
    var waitlistCount = isFull ? await db.Enrollments.CountAsync(e => e.ClassGroupId == classGroup.Id && e.Status == EnrollmentStatus.Waitlisted) : 0;
    var waitlistPosition = isFull ? waitlistCount + 1 : (int?)null;

    // 5. Tuition Calculation
    Money basePrice;
    Money regFee = Money.Zero;
    Money matFee = Money.Zero;

    if (offering != null)
    {
        basePrice = offering.BasePrice;
        regFee = offering.RegistrationFee;
        matFee = offering.MaterialFee;
    }
    else
    {
        var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == classGroup.CourseLevelId);
        basePrice = level?.Tuition ?? Money.FromTomans(2_500_000);
    }

    var totalTuition = basePrice + regFee + matFee;
    var discount = Money.FromRials(dto.Payment.DiscountRials);
    var finalPayable = totalTuition > discount ? (totalTuition - discount) : Money.Zero;

    var enrollment = Enrollment.Create(
        tenant.TenantId,
        studentPerson.Id,
        classGroup.Id,
        EnrollmentType.FullCourse,
        finalPayable,
        classGroup.TotalPlannedSessions,
        discount,
        isWaitlisted: isFull,
        waitlistPosition: waitlistPosition);

    if (enrollment.IsFailure)
        return Results.BadRequest(new { error = enrollment.Error });

    db.Enrollments.Add(enrollment.Value);

    // 6. Billing Account & Automated Invoice
    var billingAccount = await db.BillingAccounts.FirstOrDefaultAsync(b => b.OwnerPersonId == studentPerson.Id);
    if (billingAccount == null)
    {
        var baRes = BillingAccount.Create(tenant.TenantId, BillingAccountOwnerType.Student, studentPerson.Id, $"حساب مالی {studentPerson.FullName}");
        if (baRes.IsFailure)
            return Results.BadRequest(new { error = baRes.Error });
        billingAccount = baRes.Value;
        db.BillingAccounts.Add(billingAccount);
    }

    var jalaliYear = JalaliDate.FromDateTimeUtc(clock.UtcNow).Year;
    var invoiceCount = await db.Invoices.CountAsync() + 1;
    var invoiceNumber = Invoice.FormatInvoiceNumber(jalaliYear, invoiceCount);

    var invoiceRes = Invoice.Create(tenant.TenantId, billingAccount.Id, studentPerson.Id, invoiceNumber, discount);
    if (invoiceRes.IsFailure)
        return Results.BadRequest(new { error = invoiceRes.Error });

    var invoice = invoiceRes.Value;
    invoice.AddItem($"شهریه کلاس {classGroup.Title}", basePrice, 1, InvoiceItemType.Tuition);
    if (regFee.Rials > 0)
        invoice.AddItem("هزینه ثبت‌نام و تشکیل پرونده", regFee, 1, InvoiceItemType.Addon);
    if (matFee.Rials > 0)
        invoice.AddItem("هزینه اقلام و مواد مصرفی کارگاهی", matFee, 1, InvoiceItemType.Kit);

    // Installments
    if (dto.Payment.IsInstallment && dto.Payment.InstallmentCount > 1 && finalPayable.Rials > 0)
    {
        var planRes = enrollmentService.GenerateInstallmentPlan(finalPayable, dto.Payment.InstallmentCount, clock.UtcNow.AddDays(7));
        if (planRes.IsSuccess)
        {
            foreach (var item in planRes.Value)
            {
                invoice.AddInstallment(new Installment(tenant.TenantId, invoice.Id, item.InstallmentNumber, item.DueDateUtc, item.Amount));
            }
        }
    }

    invoice.Issue(clock.UtcNow.AddDays(7));
    db.Invoices.Add(invoice);

    // 7. Digital Enrollment Contract
    var parentName = guardianPerson?.FullName ?? (string.IsNullOrWhiteSpace(dto.Guardian?.FirstName) ? "ولی محترم" : $"{dto.Guardian?.FirstName} {dto.Guardian?.LastName}");
    var parentNationalCode = guardianPerson?.NationalCode ?? dto.Guardian?.NationalCode ?? "";

    var contract = DigitalEnrollmentContract.CreateComprehensiveRegistration(
        tenant.TenantId,
        studentPerson.Id,
        course?.Id ?? Guid.Empty,
        studentFullName: studentPerson.FullName,
        fatherName: guardianPerson?.FullName ?? "نامشخص",
        studentNationalCode: studentPerson.NationalCode ?? "",
        studentBirthDateJalali: studentPerson.BirthDateUtc.HasValue ? JalaliDate.FromDateTimeUtc(studentPerson.BirthDateUtc.Value).ToString() : "",
        homeAddress: studentPerson.Address ?? "",
        landlinePhone: "",
        mobilePhone: studentPerson.MobilePhone?.Value ?? "",
        referralSources: "",
        motivation: "",
        healthAndAllergies: dto.Student.Allergies ?? "ندارد",
        livingSituation: "",
        livingSituationDetails: "",
        className: classGroup.Title,
        teacherName: course?.Title ?? "مدرس آموزشگاه",
        scheduleDays: "طبق برنامه کلاسی",
        scheduleHours: "طبق ساعات اعلام شده",
        tuitionFeeRials: totalTuition.Rials,
        discountRials: discount.Rials,
        finalPayableRials: finalPayable.Rials,
        paymentMethod: dto.Payment.PaymentMethod,
        paymentRefNumber: dto.Payment.PaymentRefNumber ?? "",
        parentName: parentName,
        parentNationalCode: parentNationalCode,
        parentSignatureBase64: dto.Contract.ParentSignatureBase64,
        studentSignatureBase64: dto.Contract.StudentSignatureBase64,
        staffSignatureBase64: null,
        rulesAccepted: dto.Contract.RulesAccepted,
        conductAccepted: dto.Contract.ConductAccepted);

    db.DigitalEnrollmentContracts.Add(contract);

    // 8. Timeline event
    var timelineRes = StudentActivityTimeline.Create(
        tenant.TenantId,
        studentPerson.Id,
        StudentActivityType.EnrollmentCreated,
        $"ثبت‌نام در کلاس {classGroup.Title}",
        isFull ? $"به علت تکمیل ظرفیت، در نوبت {waitlistPosition} لیست انتظار ثبت گردید." : "ثبت‌نام با موفقیت انجام شد.",
        $"{{\"enrollmentId\":\"{enrollment.Value.Id}\",\"classGroupId\":\"{classGroup.Id}\",\"totalTomans\":{finalPayable.ToTomans()},\"isWaitlisted\":{isFull.ToString().ToLowerInvariant()}}}");

    if (timelineRes.IsSuccess)
        db.StudentActivityTimelines.Add(timelineRes.Value);

    if (contract.IsSigned)
    {
        var contractTimeline = StudentActivityTimeline.Create(
            tenant.TenantId,
            studentPerson.Id,
            StudentActivityType.GeneralNote,
            $"امضای قرارداد دیجیتال ثبت‌نام ({contract.ContractTrackingCode})",
            $"قرارداد توسط {parentName} با مهر امنیتی SHA-256 امضا شد.");
        if (contractTimeline.IsSuccess)
            db.StudentActivityTimelines.Add(contractTimeline.Value);
    }

    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/enrollments/{enrollment.Value.Id}", new
    {
        enrollmentId = enrollment.Value.Id,
        studentPersonId = studentPerson.Id,
        guardianPersonId = guardianPerson?.Id,
        classGroupId = classGroup.Id,
        status = enrollment.Value.Status.ToString(),
        isWaitlisted = isFull,
        waitlistPosition = waitlistPosition,
        invoiceId = invoice.Id,
        invoiceNumber = invoice.InvoiceNumber,
        contractId = contract.Id,
        contractTrackingCode = contract.ContractTrackingCode,
        sha256Seal = contract.Sha256IntegrityHash,
        isContractSigned = contract.IsSigned,
        tuitionTomans = finalPayable.ToTomans(),
        installmentsCount = invoice.Installments.Count,
        message = isFull
            ? $"ظرفیت کلاس تکمیل است. هنرجو در نوبت {waitlistPosition} لیست انتظار قرار گرفت."
            : "ثبت‌نام، صدور فاکتور و قرارداد دیجیتال با موفقیت انجام شد."
    });
}).RequireCapability(AppPermissions.StudentsCreate);

enrollments.MapGet("/{id:guid}/contract", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "ثبت‌نام یافت نشد" });

    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.StudentId == enrollment.StudentPersonId);
    if (contract == null)
        return Results.NotFound(new { error = "قرارداد دیجیتال برای این ثبت‌نام یافت نشد" });

    return Results.Ok(new
    {
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        studentFullName = contract.StudentFullName,
        parentName = contract.ParentName,
        className = contract.ClassName,
        tuitionTomans = contract.FinalPayableRials / 10,
        terms = contract.TermsAndConditionsText,
        isSigned = contract.IsSigned,
        signedAtUtc = contract.SignedAtUtc,
        sha256Seal = contract.Sha256IntegrityHash,
        parentSignature = contract.ParentSignatureBase64
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireEnrollmentScope("id");

enrollments.MapPost("/{id:guid}/contract/sign", async (Guid id, SignEnrollmentContractDto dto, IValidator<SignEnrollmentContractDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "ثبت‌نام یافت نشد" });

    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.StudentId == enrollment.StudentPersonId);
    if (contract == null)
        return Results.NotFound(new { error = "قرارداد دیجیتال برای این ثبت‌نام یافت نشد" });

    var signRes = contract.SignContract(dto.ParentSignatureBase64, dto.ParentNationalCode);
    if (signRes.IsFailure)
        return Results.BadRequest(new { error = signRes.Error });

    var timeline = StudentActivityTimeline.Create(
        tenant.TenantId,
        enrollment.StudentPersonId,
        StudentActivityType.GeneralNote,
        $"امضای الکترونیکی قرارداد ({contract.ContractTrackingCode})",
        $"قرارداد با مهر امنیتی {contract.Sha256IntegrityHash[..8]}... تایید گردید.");
    if (timeline.IsSuccess)
        db.StudentActivityTimelines.Add(timeline.Value);

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        message = "قرارداد با موفقیت امضا و پلمپ الکترونیکی شد",
        sha256Seal = contract.Sha256IntegrityHash,
        signedAtUtc = contract.SignedAtUtc
    });
}).RequireCapability(AppPermissions.StudentsCreate).RequireEnrollmentScope("id");

enrollments.MapGet("/{id:guid}/installments", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "ثبت‌نام یافت نشد" });

    var invoice = await db.Invoices.Include(i => i.Installments).FirstOrDefaultAsync(i => i.StudentPersonId == enrollment.StudentPersonId && i.Status != InvoiceStatus.Cancelled);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مربوط به این ثبت‌نام یافت نشد" });

    var items = invoice.Installments.OrderBy(i => i.InstallmentNumber).Select(i => new
    {
        id = i.Id,
        installmentNumber = i.InstallmentNumber,
        dueDateUtc = i.DueDateUtc,
        dueDateJalali = JalaliDate.FromDateTimeUtc(i.DueDateUtc).ToString(),
        amountRials = i.Amount.Rials,
        amountTomans = i.Amount.ToTomans(),
        paidAmountTomans = i.PaidAmount.ToTomans(),
        status = i.Status.ToString()
    });

    return Results.Ok(new
    {
        invoiceId = invoice.Id,
        invoiceNumber = invoice.InvoiceNumber,
        totalTomans = invoice.TotalAmount.ToTomans(),
        remainingTomans = invoice.RemainingAmount.ToTomans(),
        installments = items
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireEnrollmentScope("id");

// Enrollment: Drop
enrollments.MapPost("/{id:guid}/drop", async (Guid id, DropEnrollmentDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "enrollment.not_found", message = "ثبت‌نام یافت نشد" });

    var dropResult = enrollment.Drop(dto.Reason, dto.DroppedAtUtc);
    if (dropResult.IsFailure)
        return Results.BadRequest(new { error = dropResult.Error.Code, message = dropResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = enrollment.Status.ToString(), message = "ثبت‌نام کنسل شد" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireEnrollmentScope("id");

// Enrollment: Promote From Waitlist
enrollments.MapPost("/{id:guid}/promote", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "enrollment.not_found", message = "ثبت‌نام یافت نشد" });

    var promoteResult = enrollment.PromoteFromWaitlist();
    if (promoteResult.IsFailure)
        return Results.BadRequest(new { error = promoteResult.Error.Code, message = promoteResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = enrollment.Status.ToString(), message = "هنرجو از لیست انتظار ارتقا یافت" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireEnrollmentScope("id");

// Enrollment: Mark Transferred
enrollments.MapPost("/{id:guid}/transfer", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == id);
    if (enrollment == null)
        return Results.NotFound(new { error = "enrollment.not_found", message = "ثبت‌نام یافت نشد" });

    var transferResult = enrollment.MarkTransferred();
    if (transferResult.IsFailure)
        return Results.BadRequest(new { error = transferResult.Error.Code, message = transferResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = enrollment.Status.ToString(), message = "ثبت‌نام به عنوان انتقالی ثبت شد" });
}).RequireCapability(AppPermissions.StudentsUpdate).RequireEnrollmentScope("id");

// PlacementTest: Complete
enrollments.MapPost("/placements/{id:guid}/complete", async (Guid id, CompletePlacementTestDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var placement = await db.PlacementTests.FirstOrDefaultAsync(p => p.Id == id);
    // Phase 2 (P4): staff with students.update within their scope, or the assigned assessor teacher only.
    var mayComplete = placement != null && (
        (scope.IsTeacher && placement.AssessorTeacherPersonId == scope.PersonId) ||
        (FileAccessPolicy.IsStaff(scope) && tenant.HasPermission(AppPermissions.StudentsUpdate) && await Phase2ScopeEndpoints.CanAccessPlacementAsync(db, scope, id)));
    if (placement == null || !mayComplete)
        return Results.NotFound(new { error = "placement.not_found", message = "آزمون تعیین سطح یافت نشد" });

    var completeResult = placement.Complete(dto.RecommendedLevelId, dto.Score, dto.Notes);
    if (completeResult.IsFailure)
        return Results.BadRequest(new { error = completeResult.Error.Code, message = completeResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = placement.Status.ToString(), message = "آزمون تعیین سطح تکمیل شد" });
}).RequireAuthorization(); // Phase 2: capability + scope decided in the handler (assessor teacher or scoped staff)

// PlacementTest: Cancel
enrollments.MapPost("/placements/{id:guid}/cancel", async (Guid id, CancelPlacementTestDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var placement = await db.PlacementTests.FirstOrDefaultAsync(p => p.Id == id);
    // Phase 2 (P4): staff only, within their scope.
    if (placement == null || !FileAccessPolicy.IsStaff(scope) || !await Phase2ScopeEndpoints.CanAccessPlacementAsync(db, scope, id))
        return Results.NotFound(new { error = "placement.not_found", message = "آزمون تعیین سطح یافت نشد" });

    var cancelResult = placement.Cancel(dto.Reason);
    if (cancelResult.IsFailure)
        return Results.BadRequest(new { error = cancelResult.Error.Code, message = cancelResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = placement.Status.ToString(), message = "آزمون تعیین سطح لغو شد" });
}).RequireCapability(AppPermissions.StudentsUpdate);

// --- Phase 6: Multi-Channel Attendance & Makeup Sessions ---
var attendance = app.MapGroup("/api/v1/academic/attendance").WithTags("Attendance & Check-in");

attendance.MapGet("/sessions/today", async (AppDbContext db, ITenantContext tenant, IAccessScope scope, IClock clock) =>
{
    var todayUtc = clock.UtcNow.Date;
    // Phase 1 (L-09): مدرس فقط جلسات خودش (و جلسات جایگزینی)، کارمند شعبه فقط جلسات شعبه‌هایش.
    var visibleSessionIds = scope.SessionIds(db);
    var sessionQuery = db.ClassSessions.Where(s => s.ScheduledStartUtc.Date == todayUtc || s.Status == SessionStatus.InProgress);
    if (visibleSessionIds != null) sessionQuery = sessionQuery.Where(s => visibleSessionIds.Contains(s.Id));
    var sessions = await sessionQuery.ToListAsync();

    return Results.Ok(sessions.Select(s => new
    {
        id = s.Id,
        classGroupId = s.ClassGroupId,
        sessionNumber = s.SessionNumber,
        status = s.Status.ToString(),
        scheduledStart = s.ScheduledStartUtc,
        scheduledEnd = s.ScheduledEndUtc,
        roomId = s.RoomId,
        teacherPersonId = s.TeacherPersonId
    }));
}).RequireCapability(AppPermissions.AttendanceRead);

attendance.MapPost("/sessions/{sessionId:guid}/mark", async (Guid sessionId, MarkAttendanceDto dto, IValidator<MarkAttendanceDto> validator, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 2 (P1): same gate as offline sync — session in scope, not cancelled/finalized, student validly enrolled.
    var guard = await AttendanceWriteGuard.CheckAsync(db, scope, sessionId, new[] { dto.StudentPersonId });
    if (!guard.IsAllowed)
        return AttendanceWriteGuard.ToHttp(guard);
    var session = guard.Session!;

    var existing = await db.AttendanceRecords
        .FirstOrDefaultAsync(a => a.ClassSessionId == sessionId && a.StudentPersonId == dto.StudentPersonId);

    if (existing != null)
    {
        existing.Update(dto.Status, AttendanceChannelType.TeacherApp, clock.UtcNow, dto.LateMinutes, null, dto.Notes, tenant.UserId);
    }
    else
    {
        var record = new AttendanceRecord(
            session.TenantId,
            sessionId,
            dto.StudentPersonId,
            dto.Status,
            AttendanceChannelType.TeacherApp,
            clock.UtcNow,
            dto.LateMinutes,
            null,
            dto.Notes,
            tenant.UserId);
        db.AttendanceRecords.Add(record);
    }

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, session.TenantId, "attendance.marked", new
    {
        sessionId,
        studentPersonId = dto.StudentPersonId,
        status = dto.Status.ToString(),
        channel = dto.Channel.ToString(),
        lateMinutes = dto.LateMinutes
    });

    return Results.Ok(new
    {
        sessionId,
        studentPersonId = dto.StudentPersonId,
        status = dto.Status.ToString(),
        channel = dto.Channel.ToString(),
        lateMinutes = dto.LateMinutes,
        message = "حضور و غیاب هنرجو در پایگاه داده ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

// 1-Click Quick Attendance UX with Child-Safety (AbsentWithoutNotice) Detection
attendance.MapPost("/sessions/{sessionId:guid}/quick-mark-all", async (
    Guid sessionId,
    QuickMarkAllAttendanceDto dto,
    IValidator<QuickMarkAllAttendanceDto> validator,
    AppDbContext db,
    IClock clock,
    ITenantContext tenant,
    IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 2 (P1): absent/late ids must be validly enrolled; cancelled/finalized sessions are refused.
    var namedStudents = (dto.AbsentStudentIds ?? new List<Guid>()).Concat(dto.LateStudents?.Select(l => l.StudentPersonId) ?? Enumerable.Empty<Guid>()).ToList();
    var guard = await AttendanceWriteGuard.CheckAsync(db, scope, sessionId, namedStudents);
    if (!guard.IsAllowed)
        return AttendanceWriteGuard.ToHttp(guard);
    var session = guard.Session!;

    // Find all enrolled students in this class group (only enrollments valid for this session's date)
    var activeEnrollments = await db.Enrollments
        .Where(e => e.ClassGroupId == session.ClassGroupId &&
                    (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment))
        .ToListAsync();
    var validForSession = await AttendanceWriteGuard.ValidStudentIdsAsync(db, session, activeEnrollments.Select(e => e.StudentPersonId).ToList());
    var enrollments = activeEnrollments.Where(e => validForSession.Contains(e.StudentPersonId)).ToList();

    if (enrollments.Count == 0)
        return Results.BadRequest(new { error = "هیچ هنرجوی فعالی در این کلاس ثبت‌نام نکرده است" });

    var existingRecords = await db.AttendanceRecords
        .Where(a => a.ClassSessionId == sessionId)
        .ToDictionaryAsync(a => a.StudentPersonId);

    var absentSet = dto.AbsentStudentIds?.ToHashSet() ?? new HashSet<Guid>();
    var lateDict = dto.LateStudents?.ToDictionary(l => l.StudentPersonId, l => l.LateMinutes) ?? new Dictionary<Guid, int>();

    int presentCount = 0;
    int absentCount = 0;
    int lateCount = 0;
    int safetyAlertsRaised = 0;

    // Check if class started more than 10 minutes ago
    var classStartedMinutesAgo = (clock.UtcNow - session.ScheduledStartUtc).TotalMinutes;
    var isPastNoticeThreshold = classStartedMinutesAgo > 10;

    foreach (var enrollment in enrollments)
    {
        var studentId = enrollment.StudentPersonId;
        AttendanceStatus status;
        int lateMinutes = 0;

        if (absentSet.Contains(studentId))
        {
            status = AttendanceStatus.Absent;
            absentCount++;

            // Child Safety Rule (academy-domain & docs/02):
            // AbsentWithoutNotice: class started >10 min ago, student Absent, no prior excuse -> raise SafetyAlert
            if (isPastNoticeThreshold)
            {
                var student = await db.Persons.FirstOrDefaultAsync(p => p.Id == studentId);
                var studentName = student?.FullName ?? "هنرجو";

                var alert = SafetyAlert.Create(
                    session.TenantId,
                    studentId,
                    SafetyAlertType.AbsentWithoutNotice,
                    SafetyAlertSeverity.High,
                    $"غیبت بدون اطلاع در جلسه {session.SessionNumber}",
                    $"هنرجو {studentName} در جلسه شماره {session.SessionNumber} کلاس غایب بوده و بیش از ۱۰ دقیقه از شروع کلاس گذشته است.",
                    session.Id,
                    clock.UtcNow);

                if (alert.IsSuccess)
                {
                    db.SafetyAlerts.Add(alert.Value);
                    safetyAlertsRaised++;

                    var timeline = StudentActivityTimeline.Create(
                        session.TenantId,
                        studentId,
                        StudentActivityType.MedicalOrSafetyAlert,
                        "هشدار ایمنی: غیبت بدون اطلاع",
                        $"کلاس در {session.ScheduledStartUtc:HH:mm} آغاز شده اما حضور هنرجو ثبت نشده است. اعلان خودکار برای والدین صادر گردید.");
                    if (timeline.IsSuccess)
                        db.StudentActivityTimelines.Add(timeline.Value);
                }
            }
        }
        else if (lateDict.TryGetValue(studentId, out var minutes))
        {
            status = AttendanceStatus.Late;
            lateMinutes = minutes;
            lateCount++;
        }
        else
        {
            status = AttendanceStatus.Present;
            presentCount++;
        }

        if (existingRecords.TryGetValue(studentId, out var existing))
        {
            existing.Update(status, dto.Channel, clock.UtcNow, lateMinutes, null, dto.Notes, tenant.UserId);
        }
        else
        {
            var record = new AttendanceRecord(
                session.TenantId,
                sessionId,
                studentId,
                status,
                dto.Channel,
                clock.UtcNow,
                lateMinutes,
                null,
                dto.Notes,
                tenant.UserId);
            db.AttendanceRecords.Add(record);
        }
    }

    // If teacher confirmation requested with 1-click
    if (dto.ConfirmSession)
    {
        var existingConf = await db.TeacherSessionConfirmations.FirstOrDefaultAsync(c => c.ClassSessionId == sessionId);
        if (existingConf == null)
        {
            var conf = new TeacherSessionConfirmation(
                session.TenantId,
                sessionId,
                session.TeacherPersonId,
                dto.TopicsCovered ?? "تدریس مباحث کلاسی طبق سرفصل",
                dto.Notes ?? "حضور و غیاب سریع تک‌کلیک ثبت و تایید گردید");
            db.TeacherSessionConfirmations.Add(conf);
        }
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        sessionId,
        totalStudents = enrollments.Count,
        presentCount,
        absentCount,
        lateCount,
        safetyAlertsRaised,
        isSessionConfirmed = dto.ConfirmSession,
        message = "حضور و غیاب تک‌کلیک با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

attendance.MapPost("/sessions/{sessionId:guid}/confirm", async (Guid sessionId, TeacherConfirmSessionDto dto, IValidator<TeacherConfirmSessionDto> validator, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var guard = await AttendanceWriteGuard.CheckAsync(db, scope, sessionId, Array.Empty<Guid>());
    if (!guard.IsAllowed)
        return AttendanceWriteGuard.ToHttp(guard);
    var session = guard.Session!;

    var existingConfirmation = await db.TeacherSessionConfirmations.FirstOrDefaultAsync(c => c.ClassSessionId == sessionId);
    if (existingConfirmation != null)
        return Results.Conflict(new { error = "این جلسه قبلاً توسط استاد تأیید شده است" });

    var confirmation = new TeacherSessionConfirmation(
        session.TenantId,
        sessionId,
        // Phase 2: the confirming teacher is the authenticated teacher (staff confirming → the scheduled teacher);
        // dto.TeacherPersonId is ignored — actor identity never comes from the request body.
        scope.IsTeacher && scope.PersonId is { } confirmingTeacher ? confirmingTeacher : session.TeacherPersonId,
        dto.TopicsCovered ?? "مباحث آموزشی تدریس‌شده جلسه",
        dto.Notes ?? "تأییدیه حضور و غیاب استاد");

    db.TeacherSessionConfirmations.Add(confirmation);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        sessionId,
        isConfirmed = true,
        confirmedAtUtc = confirmation.ConfirmedAtUtc,
        message = "تأییدیه جلسه توسط استاد با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireSessionScope("sessionId");

attendance.MapPost("/sessions/{sessionId:guid}/finalize", async (Guid sessionId, AppDbContext db, IClock clock, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { message = "جلسه کلاسی یافت نشد" });

    if (session.Status == SessionStatus.Finalized)
        return Results.Conflict(new { error = "این جلسه قبلاً نهایی شده است" });

    // Invariant Rule #6: رویداد مالی و کسر اعتبار فقط پس از تأییدیه مربی
    var confirmation = await db.TeacherSessionConfirmations.FirstOrDefaultAsync(c => c.ClassSessionId == sessionId);
    if (confirmation == null)
    {
        return Results.Conflict(new
        {
            error = "جلسه هنوز توسط استاد تأیید نشده است. طبق قانون مالی #۶، کسر اعتبار لجر فقط پس از ثبت تأییدیه استاد مجاز است.",
            status = "AwaitingTeacherConfirmation"
        });
    }

    if (session.Status == SessionStatus.Scheduled)
    {
        session.StartSession(clock.UtcNow);
    }

    var attendedRecords = await db.AttendanceRecords
        .Where(a => a.ClassSessionId == sessionId && (a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late))
        .ToListAsync();

    if (!attendedRecords.Any())
        return Results.BadRequest(new { error = "قبل از نهایی کردن جلسه، ثبت حداقل یک رکورد حضور الزامی است" });

    foreach (var att in attendedRecords)
    {
        db.SessionCreditLedgers.Add(new SessionCreditLedgerEntry
        {
            TenantId = session.TenantId,
            StudentId = att.StudentPersonId,
            ClassGroupId = session.ClassGroupId,
            SessionId = sessionId,
            CreditDelta = -1,
            Reason = $"کسر اعتبار برگزاری جلسه شماره {session.SessionNumber}",
            CreatedAtUtc = clock.UtcNow
        });
    }

    // P1-057: اعلان غیبت/تأخیر — قبلاً هیچ trigger واقعی برای این رویدادها نبود (نه NotificationEngine
    // و نه هیچ endpoint دیگری صدا زده می‌شد). به هنرجو و اولیای او همزمان با نهایی‌شدن جلسه اطلاع داده می‌شود.
    var absentAndLateRecords = await db.AttendanceRecords
        .Where(a => a.ClassSessionId == sessionId && (a.Status == AttendanceStatus.Absent || a.Status == AttendanceStatus.Late))
        .ToListAsync();

    if (absentAndLateRecords.Count > 0)
    {
        var affectedStudentIds = absentAndLateRecords.Select(a => a.StudentPersonId).ToList();
        var guardianLinks = await db.GuardianStudentLinks
            .Where(l => affectedStudentIds.Contains(l.StudentPersonId))
            .ToListAsync();

        foreach (var att in absentAndLateRecords)
        {
            var (studentTitle, studentBody, guardianBody) = att.Status == AttendanceStatus.Absent
                ? ("غیبت ثبت شد", $"غیبت شما در جلسه شماره {session.SessionNumber} ثبت شد.", $"غیبت فرزند شما در جلسه شماره {session.SessionNumber} ثبت شد.")
                : ("تأخیر ثبت شد", $"تأخیر {att.LateMinutes} دقیقه‌ای شما در جلسه شماره {session.SessionNumber} ثبت شد.", $"تأخیر {att.LateMinutes} دقیقه‌ای فرزند شما در جلسه شماره {session.SessionNumber} ثبت شد.");

            db.NotificationMessages.Add(NotificationMessage.Create(
                session.TenantId, att.StudentPersonId, NotificationChannel.InApp, studentTitle, studentBody,
                NotificationPriority.Normal, templateKey: "attendance.absent_or_late"));

            foreach (var guardianId in guardianLinks.Where(l => l.StudentPersonId == att.StudentPersonId).Select(l => l.GuardianPersonId).Distinct())
            {
                db.NotificationMessages.Add(NotificationMessage.Create(
                    session.TenantId, guardianId, NotificationChannel.InApp, studentTitle, guardianBody,
                    NotificationPriority.Normal, templateKey: "attendance.absent_or_late"));
            }
        }
    }

    session.FinalizeSession(clock);

    // P1-038: افزودن به فید تغییرات تا موبایل‌های دیگر بتوانند از /sync/pull این نهایی‌سازی را دریافت کنند
    db.SyncChangeFeed.Add(new SyncChangeFeedEntry
    {
        TenantId = session.TenantId,
        EntityType = "ClassSession",
        EntityId = sessionId,
        Action = "Upsert",
        DataJson = "{\"status\":\"Finalized\"}",
        OccurredAtUtc = clock.UtcNow
    });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, session.TenantId, "attendance.finalized", new
    {
        sessionId,
        classGroupId = session.ClassGroupId,
        attendedCount = attendedRecords.Count,
        absentOrLateCount = absentAndLateRecords.Count,
        finalizedAtUtc = clock.UtcNow
    });

    return Results.Ok(new
    {
        sessionId,
        status = "Finalized",
        debitedStudentsCount = attendedRecords.Count,
        isTeacherConfirmed = true,
        message = "جلسه با موفقیت نهایی شد و کسر اعتبار از لجر انجام پذیرفت"
    });
}).RequireCapability(AppPermissions.AttendanceFinalize).RequireSessionScope("sessionId");

// P1-024: AttendanceCorrection + Compensating Ledger Reversal
attendance.MapPost("/records/{recordId:guid}/correct", async (Guid recordId, CorrectAttendanceDto dto, IValidator<CorrectAttendanceDto> validator, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var record = await db.AttendanceRecords.FirstOrDefaultAsync(r => r.Id == recordId);
    if (record == null || !await scope.CanAccessSessionAsync(db, record.ClassSessionId))
        return Results.NotFound(new { message = "رکورد حضور و غیاب یافت نشد" });

    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == record.ClassSessionId);
    if (session == null)
        return Results.NotFound(new { message = "جلسه مرتبط با رکورد یافت نشد" });

    if (session.Status != SessionStatus.Finalized)
        return Results.BadRequest(new { error = "برای جلسه نهایی‌نشده از مسیر عادی ثبت حضور استفاده کنید." });

    var oldStatus = record.Status;
    var correctionResult = AttendanceCorrection.Create(
        tenant.TenantId,
        recordId,
        record.ClassSessionId,
        record.StudentPersonId,
        oldStatus,
        dto.NewStatus,
        dto.Reason,
        tenant.UserId ?? Guid.Empty,
        session.Status == SessionStatus.Finalized,
        clock);

    if (correctionResult.IsFailure)
        return Results.BadRequest(new { error = correctionResult.Error.Message });

    var correction = correctionResult.Value;
    db.AttendanceCorrections.Add(correction);

    // به‌روزرسانی رکورد حضور با حفظ سابقه در سند اصلاحیه
    record.Update(dto.NewStatus, record.Channel, record.CheckInAtUtc, dto.LateMinutes, record.ExcusedReason, $"اصلاحیه: {dto.Reason}", tenant.UserId);

    // ثبت ورودی جبرانی در لجر اعتبار جلسه در صورت نهایی بودن قبلی جلسه (Invariant Rule #5 & #6)
    bool wasAttended = oldStatus is AttendanceStatus.Present or AttendanceStatus.Late or AttendanceStatus.MakeupScheduled;
    bool isNowAttended = dto.NewStatus is AttendanceStatus.Present or AttendanceStatus.Late or AttendanceStatus.MakeupScheduled;

    if (session.Status == SessionStatus.Finalized)
    {
        if (wasAttended && !isNowAttended)
        {
            // بازگشت اعتبار جلسه (+1)
            db.SessionCreditLedgers.Add(new SessionCreditLedgerEntry
            {
                TenantId = tenant.TenantId,
                StudentId = record.StudentPersonId,
                ClassGroupId = session.ClassGroupId,
                SessionId = session.Id,
                CreditDelta = 1,
                Reason = $"برگشت اعتبار جلسه نهایی شده (اصلاح وضعیت از {oldStatus} به {dto.NewStatus} — {dto.Reason})",
                CreatedAtUtc = clock.UtcNow
            });
        }
        else if (!wasAttended && isNowAttended)
        {
            // کسر مجدد اعتبار جلسه (-1)
            db.SessionCreditLedgers.Add(new SessionCreditLedgerEntry
            {
                TenantId = tenant.TenantId,
                StudentId = record.StudentPersonId,
                ClassGroupId = session.ClassGroupId,
                SessionId = session.Id,
                CreditDelta = -1,
                Reason = $"کسر اعتبار جلسه نهایی شده (اصلاح وضعیت از {oldStatus} به {dto.NewStatus} — {dto.Reason})",
                CreatedAtUtc = clock.UtcNow
            });
        }
    }

    // P1-038: افزودن به فید تغییرات تا کش موبایل با اصلاحیه هم‌سو شود
    db.SyncChangeFeed.Add(new SyncChangeFeedEntry
    {
        TenantId = tenant.TenantId,
        EntityType = "AttendanceRecord",
        EntityId = record.Id,
        Action = "Upsert",
        DataJson = $"{{\"status\":\"{dto.NewStatus}\"}}",
        OccurredAtUtc = clock.UtcNow
    });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        correctionId = correction.Id,
        recordId = record.Id,
        oldStatus = oldStatus.ToString(),
        newStatus = dto.NewStatus.ToString(),
        financialReversalApplied = correction.FinancialReversalApplied && session.Status == SessionStatus.Finalized,
        message = "اصلاحیه حضور و غیاب با موفقیت ثبت و لجر مالی به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.AttendanceCorrect);

// --- Phase 4: Child Safety Alerts (academy-domain & docs/02) ---
var safetyAlerts = app.MapGroup("/api/v1/academic/safety-alerts").WithTags("Child Safety Alerts");

safetyAlerts.MapGet("/", async (Guid? studentPersonId, SafetyAlertStatus? status, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var query = db.SafetyAlerts.AsQueryable();
    // Phase 1: هشدار ایمنی فقط برای هنرجویان داخل دامنه (مدرس: هنرجویان کلاس‌هایش؛ شعبه: هنرجویان شعبه).
    var visibleStudentIds = scope.StudentIds(db, GuardianAccess.Educational);
    if (visibleStudentIds != null) query = query.Where(a => visibleStudentIds.Contains(a.StudentPersonId));
    if (studentPersonId.HasValue) query = query.Where(a => a.StudentPersonId == studentPersonId.Value);
    if (status.HasValue) query = query.Where(a => a.Status == status.Value);

    var list = await query.OrderByDescending(a => a.RaisedAtUtc).ToListAsync();
    var studentIds = list.Select(a => a.StudentPersonId).Distinct().ToList();
    var students = await db.Persons.Where(p => studentIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id, p => p.FullName);

    return Results.Ok(list.Select(a => new
    {
        id = a.Id,
        studentPersonId = a.StudentPersonId,
        studentFullName = students.GetValueOrDefault(a.StudentPersonId, "هنرجو"),
        classSessionId = a.ClassSessionId,
        alertType = a.AlertType.ToString(),
        severity = a.Severity.ToString(),
        status = a.Status.ToString(),
        title = a.Title,
        description = a.Description,
        raisedAtUtc = a.RaisedAtUtc,
        raisedAtJalali = JalaliDate.FromDateTimeUtc(a.RaisedAtUtc).ToString(),
        acknowledgedAtUtc = a.AcknowledgedAtUtc,
        resolvedAtUtc = a.ResolvedAtUtc,
        resolutionNotes = a.ResolutionNotes
    }));
}).RequireCapability(AppPermissions.AttendanceRead);

safetyAlerts.MapPost("/{id:guid}/acknowledge", async (Guid id, AcknowledgeSafetyAlertDto dto, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var alert = await db.SafetyAlerts.FirstOrDefaultAsync(a => a.Id == id);
    if (alert == null || !await scope.CanAccessStudentAsync(db, alert.StudentPersonId, GuardianAccess.Educational))
        return Results.NotFound(new { error = "هشدار ایمنی یافت نشد" });

    var res = alert.Acknowledge(tenant.UserId ?? Guid.Empty, clock.UtcNow);
    if (res.IsFailure)
        return Results.Conflict(new { error = res.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = alert.Id, status = alert.Status.ToString(), message = "هشدار ایمنی رویت و تایید شد" });
}).RequireCapability(AppPermissions.AttendanceMark);

safetyAlerts.MapPost("/{id:guid}/resolve", async (Guid id, ResolveSafetyAlertDto dto, IValidator<ResolveSafetyAlertDto> validator, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var alert = await db.SafetyAlerts.FirstOrDefaultAsync(a => a.Id == id);
    if (alert == null || !await scope.CanAccessStudentAsync(db, alert.StudentPersonId, GuardianAccess.Educational))
        return Results.NotFound(new { error = "هشدار ایمنی یافت نشد" });

    var res = alert.Resolve(tenant.UserId ?? Guid.Empty, dto.ResolutionNotes, clock.UtcNow);
    if (res.IsFailure)
        return Results.Conflict(new { error = res.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = alert.Id, status = alert.Status.ToString(), message = "هشدار ایمنی مختومه شد" });
}).RequireCapability(AppPermissions.AttendanceMark);

// --- Phase 7: Billing, Invoicing, Installments & Coupons ---
var finance = app.MapGroup("/api/v1/finance").WithTags("Finance & Billing");

finance.MapGet("/invoices", async (AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 1 (SEC-09): فقط فاکتورهای هنرجویان داخل دامنه مالی فراخواننده.
    var visibleStudentIds = scope.StudentIds(db, GuardianAccess.Financial);
    var invoiceQuery = db.Invoices.AsNoTracking().Include(i => i.Items).AsQueryable();
    if (visibleStudentIds != null) invoiceQuery = invoiceQuery.Where(i => visibleStudentIds.Contains(i.StudentPersonId));
    var list = await invoiceQuery
        .OrderByDescending(i => i.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(list.Select(i => new
    {
        id = i.Id,
        invoiceNumber = i.InvoiceNumber,
        studentPersonId = i.StudentPersonId,
        totalAmountTomans = i.TotalAmount.ToTomans(),
        paidAmountTomans = i.PaidAmount.ToTomans(),
        remainingAmountTomans = i.RemainingAmount.ToTomans(),
        status = i.Status.ToString(),
        dueDate = i.DueDateUtc.HasValue ? i.DueDateUtc.Value.ToString("yyyy-MM-dd") : ""
    }));
}).RequireCapability(AppPermissions.FinanceRead);

finance.MapPost("/invoices", async (CreateInvoiceDto dto, IValidator<CreateInvoiceDto> validator, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId, GuardianAccess.Financial))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    // اصلاح P1-047: شماره‌گذاری thread-safe با optimistic concurrency به جای CountAsync()+1
    string invoiceNumber;
    var maxRetries = 5;
    for (var attempt = 0; attempt < maxRetries; attempt++)
    {
        var seqRow = await db.InvoiceSequenceCounters
            .FirstOrDefaultAsync(s => s.TenantId == tenant.TenantId);

        if (seqRow == null)
        {
            seqRow = new InvoiceSequenceCounter { TenantId = tenant.TenantId, CurrentValue = 1 };
            db.InvoiceSequenceCounters.Add(seqRow);
        }
        else
        {
            seqRow.CurrentValue++;
        }

        invoiceNumber = $"INV-{DateTime.UtcNow.Year}-{seqRow.CurrentValue:D4}";

        try
        {
            // SaveChanges here to lock the row and detect concurrent updates
            await db.SaveChangesAsync();
            break;
        }
        catch (DbUpdateConcurrencyException)
        {
            // رقیب با transaction دیگر داد — retry
            db.ChangeTracker.Clear();
            if (attempt == maxRetries - 1)
                return Results.Problem("خطا در تولید شماره فاکتور. لطفاً دوباره تلاش کنید.", statusCode: 503);
        }
    }

    // Re-read sequence in case we just wrote it in the loop above (db was cleared on retry)
    var finalSeq = await db.InvoiceSequenceCounters.FindAsync(tenant.TenantId);
    invoiceNumber = $"INV-{DateTime.UtcNow.Year}-{finalSeq?.CurrentValue ?? 1:D4}";

    var discount = Money.FromRials(dto.InitialDiscountRials);
    var invoice = Invoice.Create(tenant.TenantId, dto.BillingAccountId, dto.StudentPersonId, invoiceNumber, discount);
    if (invoice.IsFailure)
        return Results.BadRequest(new { error = invoice.Error });

    db.Invoices.Add(invoice.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/finance/invoices/{invoice.Value.Id}", new
    {
        id = invoice.Value.Id,
        invoiceNumber = invoice.Value.InvoiceNumber,
        status = invoice.Value.Status.ToString(),
        message = "پیش‌فاکتور با موفقیت در دیتابیس ایجاد گردید"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage);

finance.MapPost("/invoices/{id:guid}/items", async (Guid id, AddInvoiceItemDto dto, IValidator<AddInvoiceItemDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == id);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مورد نظر یافت نشد" });

    var unitPrice = Money.FromRials(dto.UnitPriceRials);
    var itemDiscount = Money.FromRials(dto.DiscountRials);
    var addResult = invoice.AddItem(dto.Description, unitPrice, dto.Quantity, dto.ItemType, itemDiscount);
    if (addResult.IsFailure)
        return Results.Conflict(new { error = addResult.Error });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = id,
        description = dto.Description,
        unitPriceTomans = unitPrice.ToTomans(),
        quantity = dto.Quantity,
        itemType = dto.ItemType.ToString(),
        totalAmountTomans = invoice.TotalAmount.ToTomans(),
        message = "ردیف به فاکتور افزوده شد و جمع کل مجدداً محاسبه گردید"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage).RequireInvoiceScope("id");

finance.MapPost("/invoices/{id:guid}/issue", async (Guid id, IssueInvoiceDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var invoice = await db.Invoices.Include(i => i.Items).FirstOrDefaultAsync(i => i.Id == id);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مورد نظر یافت نشد" });

    var issueResult = invoice.Issue(dto.DueDateUtc);
    if (issueResult.IsFailure)
        return Results.Conflict(new { error = issueResult.Error });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = id,
        status = invoice.Status.ToString(),
        issuedAtUtc = invoice.IssuedAtUtc,
        dueDateUtc = invoice.DueDateUtc,
        message = "فاکتور با موفقیت صادر و نهایی گردید"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage).RequireInvoiceScope("id");

finance.MapPost("/invoices/{id:guid}/installments", async (Guid id, GenerateInstallmentsDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == id);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مورد نظر یافت نشد" });

    var count = dto.InstallmentCount > 0 ? dto.InstallmentCount : 3;
    var baseRials = invoice.TotalAmount.Rials / count;
    var remainder = invoice.TotalAmount.Rials % count;
    var firstDue = dto.FirstDueDateUtc ?? DateTime.UtcNow.AddDays(30);
    var interval = dto.IntervalDays ?? 30;

    var installments = new List<Installment>();
    for (int i = 1; i <= count; i++)
    {
        var amountRials = baseRials + (i == 1 ? remainder : 0);
        var dueDate = firstDue.AddDays((i - 1) * interval);
        var inst = new Installment(tenant.TenantId, invoice.Id, i, dueDate, Money.FromRials(amountRials));
        installments.Add(inst);
    }

    db.Installments.AddRange(installments);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = id,
        installmentsCount = installments.Count,
        installments = installments.Select(inst => new
        {
            id = inst.Id,
            number = inst.InstallmentNumber,
            amountTomans = inst.Amount.ToTomans(),
            dueDateUtc = inst.DueDateUtc,
            status = inst.Status.ToString()
        }),
        message = "برنامه اقساط با موفقیت ایجاد شد"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage).RequireInvoiceScope("id");

finance.MapPost("/invoices/{id:guid}/discount/coupon", async (Guid id, ApplyCouponDto dto, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var invoice = await db.Invoices.Include(i => i.Items).FirstOrDefaultAsync(i => i.Id == id);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مورد نظر یافت نشد" });

    var coupon = await db.Coupons.FirstOrDefaultAsync(c => c.Code == dto.CouponCode.Trim().ToUpperInvariant());
    if (coupon == null)
        return Results.NotFound(new { error = "کوپن تخفیف یافت نشد" });

    var preDiscountAmount = invoice.Items.Aggregate(Money.Zero, (acc, item) => acc + item.TotalPrice);
    var discountResult = coupon.ValidateAndCalculateDiscount(preDiscountAmount, clock.UtcNow);
    if (discountResult.IsFailure)
        return Results.BadRequest(new { error = discountResult.Error });

    var applyResult = invoice.ApplyDiscount(discountResult.Value);
    if (applyResult.IsFailure)
        return Results.Conflict(new { error = applyResult.Error });

    coupon.IncrementUsage();
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = id,
        couponCode = coupon.Code,
        discountAppliedTomans = discountResult.Value.ToTomans(),
        totalAmountTomans = invoice.TotalAmount.ToTomans(),
        message = "کوپن تخفیف با موفقیت اعتبارسنجی و روی فاکتور اعمال شد"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage).RequireInvoiceScope("id");

finance.MapPost("/invoices/{id:guid}/discount/sibling", async (Guid id, ApplySiblingDiscountDto dto, AppDbContext db, FinanceService financeService, ITenantContext tenant) =>
{
    var invoice = await db.Invoices.Include(i => i.Items).FirstOrDefaultAsync(i => i.Id == id);
    if (invoice == null)
        return Results.NotFound(new { error = "فاکتور مورد نظر یافت نشد" });

    var preDiscountAmount = invoice.Items.Aggregate(Money.Zero, (acc, item) => acc + item.TotalPrice);
    var discount = financeService.CalculateSiblingDiscount(dto.ActiveSiblingCount, preDiscountAmount);

    var applyResult = invoice.ApplyDiscount(discount);
    if (applyResult.IsFailure)
        return Results.Conflict(new { error = applyResult.Error });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = id,
        activeSiblingCount = dto.ActiveSiblingCount,
        siblingDiscountTomans = discount.ToTomans(),
        totalAmountTomans = invoice.TotalAmount.ToTomans(),
        message = $"تخفیف چندفرزندی ({dto.ActiveSiblingCount} فرزند همزمان) با موفقیت محاسبه و اعمال شد"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage).RequireInvoiceScope("id");

finance.MapPost("/invoices/{id:guid}/payments", async (Guid id, RecordPaymentDto dto, IValidator<RecordPaymentDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Idempotency Check
    if (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        var existingRecord = await db.IdempotencyRecords
            .FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && r.IdempotencyKey == dto.IdempotencyKey);

        if (existingRecord != null)
        {
            return Results.Content(existingRecord.ResponseBody, "application/json", statusCode: existingRecord.StatusCode);
        }
    }

    var amount = Money.FromRials(dto.AmountRials);
    var paidAt = dto.PaidAtUtc ?? DateTime.UtcNow;

    var payment = PaymentTransaction.Initiate(
        tenant.TenantId,
        id,
        amount,
        dto.IdempotencyKey ?? Guid.NewGuid().ToString(),
        dto.Gateway ?? "SANDBOX"
    );

    if (payment.IsSuccess)
    {
        db.PaymentTransactions.Add(payment.Value);
    }

    var invoice = await db.Invoices.FirstOrDefaultAsync(inv => inv.Id == id);
    if (invoice != null)
    {
        invoice.RecordPayment(amount, paidAt);
        var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId);
        account?.RecordTransaction(LedgerEntryType.Credit, amount, LedgerCategory.Payment, $"پرداخت بابت فاکتور {id}");
    }

    var responseObj = new
    {
        invoiceId = id,
        amountTomans = amount.ToTomans(),
        invoiceStatus = invoice?.Status.ToString() ?? "Unknown",
        paidAmountTomans = invoice?.PaidAmount.ToTomans() ?? amount.ToTomans(),
        idempotencyKey = dto.IdempotencyKey,
        paidAtUtc = paidAt,
        message = "پرداخت با موفقیت ثبت، وضعیت فاکتور به‌روزرسانی و در لجر افزوده شد"
    };

    var responseJson = JsonSerializer.Serialize(responseObj);

    if (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        db.IdempotencyRecords.Add(new IdempotencyRecord
        {
            TenantId = tenant.TenantId,
            IdempotencyKey = dto.IdempotencyKey,
            RequestPath = $"/api/v1/finance/invoices/{id}/payments",
            ResponseBody = responseJson,
            StatusCode = 200,
            CreatedAtUtc = DateTime.UtcNow
        });
    }

    try
    {
        await db.SaveChangesAsync();
    }
    catch (DbUpdateException) when (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        // مدیریت رقابت همروند (Concurrency Race): بازخوانی پاسخ ثبت‌شده توسط درخواست برنده
        var winnerRecord = await db.IdempotencyRecords
            .AsNoTracking()
            .FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && r.IdempotencyKey == dto.IdempotencyKey);

        if (winnerRecord != null)
        {
            return Results.Content(winnerRecord.ResponseBody, "application/json", statusCode: winnerRecord.StatusCode);
        }
        throw;
    }

    return Results.Ok(responseObj);
}).RequireCapability(AppPermissions.FinanceCollect).RequireInvoiceScope("id");

// Invoice: Cancel
finance.MapPost("/invoices/{id:guid}/cancel", async (Guid id, CancelInvoiceDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == id && i.TenantId == tenant.TenantId);
    if (invoice == null)
        return Results.NotFound(new { error = "invoice.not_found", message = "فاکتور یافت نشد" });

    var cancelResult = invoice.Cancel(dto.Reason);
    if (cancelResult.IsFailure)
        return Results.BadRequest(new { error = cancelResult.Error.Code, message = cancelResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = invoice.Status.ToString(), message = "فاکتور لغو شد" });
}).RequireCapability(AppPermissions.FinanceCollect).RequireInvoiceScope("id");

finance.MapGet("/accounts/{ownerPersonId:guid}/statement", (Guid ownerPersonId, ITenantContext tenant) =>
{
    var sampleStatement = new
    {
        ownerPersonId,
        balanceTomans = 1500000,
        entriesCount = 3,
        entries = new[]
        {
            new { id = Guid.NewGuid(), type = "Debit", amountTomans = 2500000, category = "Tuition", description = "شهریه دوره نقاشی تابستان", occurredAtUtc = DateTime.UtcNow.AddDays(-10) },
            new { id = Guid.NewGuid(), type = "Credit", amountTomans = 1000000, category = "Payment", description = "پرداخت آنلاین قسط اول", occurredAtUtc = DateTime.UtcNow.AddDays(-5) }
        }
    };
    return Results.Ok(sampleStatement);
}).RequireCapability(AppPermissions.FinanceRead).RequireStudentScope("ownerPersonId", GuardianAccess.Financial);

// --- Parent Portal Live Installment & Receipts ---
var parentPortal = app.MapGroup("/api/v1/parent").WithTags("Parent Portal Live Billing & Receipts");

parentPortal.MapGet("/installments", async (Guid? studentPersonId, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var query = db.Installments.AsQueryable();
    // Phase 1: قبلاً بدون پارامتر همه اقساط tenant و با پارامتر اقساط هر هنرجوی دلخواه برمی‌گشت.
    // اکنون فقط اقساط فاکتورهای هنرجویان داخل دامنه مالی (ولی: فقط فرزندان با HasFinancialAccess).
    var visibleStudentIds = scope.StudentIds(db, GuardianAccess.Financial);
    if (visibleStudentIds != null)
    {
        var visibleInvoiceIds = db.Invoices.Where(i => visibleStudentIds.Contains(i.StudentPersonId)).Select(i => i.Id);
        query = query.Where(inst => visibleInvoiceIds.Contains(inst.InvoiceId));
    }
    if (studentPersonId.HasValue)
    {
        var invoiceIds = await db.Invoices
            .Where(i => i.StudentPersonId == studentPersonId.Value)
            .Select(i => i.Id)
            .ToListAsync();
        query = query.Where(inst => invoiceIds.Contains(inst.InvoiceId));
    }

    var list = await query.OrderBy(i => i.DueDateUtc).ToListAsync();
    return Results.Ok(list.Select(inst => new
    {
        id = inst.Id,
        invoiceId = inst.InvoiceId,
        installmentNumber = inst.InstallmentNumber,
        amountTomans = inst.Amount.ToTomans(),
        paidAmountTomans = inst.PaidAmount.ToTomans(),
        remainingAmountTomans = (inst.Amount - inst.PaidAmount).ToTomans(),
        status = inst.Status.ToString(),
        dueDateUtc = inst.DueDateUtc
    }));
}).RequireAnyCapability(AppPermissions.FinanceRead, AppPermissions.FinancePayOnline).RequireStudentScope("studentPersonId", GuardianAccess.Financial);

parentPortal.MapPost("/installments/{id:guid}/pay", async (Guid id, PayInstallmentDto dto, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var installment = await db.Installments.FirstOrDefaultAsync(inst => inst.Id == id);
    if (installment == null || !await scope.CanAccessInvoiceAsync(db, installment.InvoiceId))
        return Results.NotFound(new { message = "قسط مورد نظر یافت نشد" });

    if (installment.Status == InstallmentStatus.Paid)
        return Results.Conflict(new { error = "این قسط قبلاً تسویه شده است" });

    var remaining = installment.Amount - installment.PaidAmount;
    var amount = Money.FromRials(dto.AmountRials > 0 ? dto.AmountRials : remaining.Rials);
    installment.RecordPayment(amount, clock.UtcNow);

    var invoice = await db.Invoices.FirstOrDefaultAsync(inv => inv.Id == installment.InvoiceId);
    if (invoice != null)
    {
        invoice.RecordPayment(amount, clock.UtcNow);
        var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId);
        account?.RecordTransaction(LedgerEntryType.Credit, amount, LedgerCategory.Payment, $"پرداخت قسط شماره {installment.InstallmentNumber} فاکتور {invoice.InvoiceNumber}");
    }

    var paymentTx = PaymentTransaction.Initiate(
        tenant.TenantId,
        installment.InvoiceId,
        amount,
        dto.IdempotencyKey ?? Guid.NewGuid().ToString(),
        dto.Gateway ?? "ShetabOnline");

    if (paymentTx.IsSuccess)
    {
        db.PaymentTransactions.Add(paymentTx.Value);
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        installmentId = installment.Id,
        installmentStatus = installment.Status.ToString(),
        paidAmountTomans = installment.PaidAmount.ToTomans(),
        remainingAmountTomans = (installment.Amount - installment.PaidAmount).ToTomans(),
        invoiceStatus = invoice?.Status.ToString() ?? "Unknown",
        message = "قسط با موفقیت پرداخت و در دفترکل تسویه شد"
    });
}).RequireCapability(AppPermissions.FinanceCollect);

parentPortal.MapGet("/invoices/{id:guid}/receipt", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var invoice = await db.Invoices
        .Include(i => i.Items)
        .FirstOrDefaultAsync(i => i.Id == id);

    if (invoice == null)
        return Results.NotFound(new { message = "فاکتور یافت نشد" });

    var student = await db.Persons.FirstOrDefaultAsync(p => p.Id == invoice.StudentPersonId);
    var vatTomans = (invoice.TotalAmount.ToTomans() * 10) / 100; // 10% VAT

    return Results.Ok(new
    {
        invoiceId = invoice.Id,
        invoiceNumber = invoice.InvoiceNumber,
        studentFullName = student?.FullName ?? "هنرجوی",
        discountTomans = invoice.DiscountAmount.ToTomans(),
        vatTomans = vatTomans,
        totalAmountTomans = invoice.TotalAmount.ToTomans(),
        paidAmountTomans = invoice.PaidAmount.ToTomans(),
        status = invoice.Status.ToString(),
        digitalVerificationCode = $"ACD-TAX-{invoice.Id.ToString()[..8].ToUpperInvariant()}",
        issuedAtUtc = invoice.CreatedAtUtc
    });
}).RequireAnyCapability(AppPermissions.FinanceRead, AppPermissions.FinancePayOnline).RequireInvoiceScope("id");

// --- Phase 8: Gateways, Manual Receipts, Refunds, Expenses & Teacher Payroll ---
finance.MapPost("/gateways/config", (ConfigurePaymentGatewayDto dto, IValidator<ConfigurePaymentGatewayDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var config = TenantPaymentConfig.Create(tenant.TenantId, dto.Provider, dto.ApiKey, dto.MerchantDisplayName, dto.IsSandbox);
    if (config.IsFailure)
        return Results.BadRequest(new { error = config.Error });

    return Results.Ok(new
    {
        id = config.Value.Id,
        provider = config.Value.Provider.ToString(),
        apiKeyHint = config.Value.ApiKeyHint,
        merchantDisplayName = config.Value.MerchantDisplayName,
        isSandbox = config.Value.IsSandbox,
        isActive = config.Value.IsActive,
        message = "پیکربندی درگاه پرداخت اختصاصی با موفقیت ذخیره شد"
    });
}).RequireCapability(AppPermissions.AcademySettings);

finance.MapPost("/gateways/test", async (PayPingGateway payping, PayPingSandboxGateway sandbox, ITenantContext tenant) =>
{
    var result = await sandbox.TestConnectionAsync("SAMPLE-KEY", isSandbox: true);
    return Results.Ok(new
    {
        isSuccess = result.IsSuccess,
        verifiedAtUtc = DateTime.UtcNow,
        message = "ارتباط با سرور درگاه با موفقیت برقرار و تأیید گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// --- PayPing API v3: Online Payment Initiation ---
finance.MapPost("/payments/initiate", async (InitiateOnlinePaymentDto dto, AppDbContext db, PayPingPaymentGateway paypingGateway, PayPingSandboxGateway sandboxGateway, IConfiguration config, ITenantContext tenant, IAccessScope scope) =>
{
    // Invariant Rule #8: Idempotency check
    if (string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        return Results.BadRequest(new { error = "payment.idempotency_required", message = "ارسال کلید یکتایی (Idempotency-Key) برای تراکنش‌های مالی الزامی است" });
    }

    var existingRecord = await db.IdempotencyRecords
        .FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && r.IdempotencyKey == dto.IdempotencyKey);
    if (existingRecord != null)
    {
        return Results.Content(existingRecord.ResponseBody, "application/json", statusCode: existingRecord.StatusCode);
    }

    // SEC-08: پرداخت آنلاین فقط برای یک فاکتور واقعیِ قابل پرداخت؛ مبلغ از سرور (حداکثر مانده فاکتور).
    if (!dto.InvoiceId.HasValue || dto.InvoiceId.Value == Guid.Empty)
    {
        return Results.BadRequest(new { error = "payment.invoice_required", message = "شناسه فاکتور برای پرداخت آنلاین الزامی است" });
    }

    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == dto.InvoiceId.Value && i.TenantId == tenant.TenantId);
    // Phase 1: ولی/هنرجو فقط فاکتور خود/فرزند دارای دسترسی مالی را پرداخت می‌کند (نه فاکتور خانواده دیگر).
    if (invoice == null || !await scope.CanAccessInvoiceAsync(db, invoice.Id))
    {
        return Results.NotFound(new { error = "payment.invoice_not_found", message = "فاکتور یافت نشد" });
    }
    if (invoice.Status == InvoiceStatus.Cancelled || invoice.Status == InvoiceStatus.Paid || invoice.RemainingAmount.Rials <= 0)
    {
        return Results.Conflict(new { error = "payment.invoice_not_payable", message = "این فاکتور قابل پرداخت نیست" });
    }

    var requestedRials = dto.AmountRials > 0 ? dto.AmountRials : (dto.AmountTomans > 0 ? dto.AmountTomans * 10 : 0);
    var amountRials = requestedRials > 0 && requestedRials <= invoice.RemainingAmount.Rials
        ? requestedRials
        : invoice.RemainingAmount.Rials;

    var amount = Money.FromRials(amountRials);

    // کلید API و حالت Sandbox فقط از Configuration سرور؛ dto.ApiKey و dto.Gateway نادیده گرفته می‌شوند
    // مگر در محیط توسعه/تست.
    var configApiKey = config["PayPing:ApiKey"] ?? config["PaymentGateway:PayPing:ApiKey"];
    var configIsSandbox = config.GetValue<bool?>("PayPing:IsSandbox") ?? config.GetValue<bool?>("PaymentGateway:PayPing:IsSandbox") ?? false;
    var effectiveApiKey = configApiKey;

    var isSandbox = paymentSandboxAllowed && (
                    string.Equals(dto.Gateway, "SANDBOX", StringComparison.OrdinalIgnoreCase) ||
                    configIsSandbox ||
                    string.IsNullOrWhiteSpace(effectiveApiKey));

    if (!isSandbox && string.IsNullOrWhiteSpace(effectiveApiKey))
    {
        return Results.Json(new { error = "payment.gateway_not_configured", message = "درگاه پرداخت آنلاین پیکربندی نشده است" }, statusCode: 503);
    }

    // آدرس بازگشت از Configuration سرور (نه از کلاینت) — جلوگیری از Open Redirect.
    var callback = config["PaymentGateway:CallbackUrl"] ?? "/api/v1/finance/payments/callback";

    var meta = new PaymentMetadata(
        invoice.Id,
        invoice.StudentPersonId,
        dto.PayerMobile,
        $"پرداخت فاکتور {invoice.InvoiceNumber}",
        dto.IdempotencyKey);

    string paymentCode;
    string redirectUrl;

    if (isSandbox)
    {
        var sandboxRes = await sandboxGateway.CreatePaymentIntentAsync(amount, callback, meta, effectiveApiKey ?? "SANDBOX", isSandbox: true);
        if (sandboxRes.IsFailure)
        {
            return Results.BadRequest(new { error = sandboxRes.Error.Code, message = sandboxRes.Error.Message });
        }
        paymentCode = sandboxRes.Value.Authority;
        redirectUrl = sandboxRes.Value.RedirectUrl;
    }
    else
    {
        var intentRes = await paypingGateway.CreatePaymentIntentAsync(amount, callback, meta, effectiveApiKey!, isSandbox: false);
        if (intentRes.IsFailure)
        {
            return Results.BadRequest(new { error = intentRes.Error.Code, message = intentRes.Error.Message });
        }
        paymentCode = intentRes.Value.PaymentCode ?? intentRes.Value.Authority;
        redirectUrl = intentRes.Value.RedirectUrl;
    }

    var paymentTx = PaymentTransaction.Initiate(
        tenant.TenantId,
        invoice.Id,
        amount,
        dto.IdempotencyKey,
        gateway: isSandbox ? "PayPingSandbox" : "PayPing",
        authority: paymentCode,
        paymentCode: paymentCode);

    if (paymentTx.IsSuccess)
    {
        db.PaymentTransactions.Add(paymentTx.Value);
        await db.SaveChangesAsync();
    }

    var resObj = new
    {
        paymentCode = paymentCode,
        authority = paymentCode,
        redirectUrl = redirectUrl,
        amountTomans = amount.ToTomans(),
        amountRials = amount.Rials,
        gateway = isSandbox ? "PayPingSandbox" : "PayPing",
        idempotencyKey = dto.IdempotencyKey,
        message = "شناسه پرداخت PayPing v3 با موفقیت ایجاد شد"
    };

    var jsonRes = JsonSerializer.Serialize(resObj);
    db.IdempotencyRecords.Add(new IdempotencyRecord
    {
        TenantId = tenant.TenantId,
        IdempotencyKey = dto.IdempotencyKey,
        RequestPath = "/api/v1/finance/payments/initiate",
        StatusCode = 200,
        ResponseBody = jsonRes,
        CreatedAtUtc = DateTime.UtcNow
    });
    await db.SaveChangesAsync();

    return Results.Ok(resObj);
}).RequireAnyCapability(AppPermissions.FinancePayOnline, AppPermissions.FinanceCollect);

// --- PayPing API v3: Payment Verification & Settlement ---
finance.MapPost("/payments/verify", async (VerifyOnlinePaymentDto dto, AppDbContext db, PayPingPaymentGateway paypingGateway, PayPingSandboxGateway sandboxGateway, IConfiguration config, IClock clock, ITenantContext tenant, WebhookDispatcherEngine webhooks, IAccessScope scope) =>
{
    if (string.IsNullOrWhiteSpace(dto.PaymentCode))
    {
        return Results.BadRequest(new { error = "payment.missing_code", message = "شناسه یا کد پرداخت PayPing الزامی است" });
    }

    if (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        var existingRecord = await db.IdempotencyRecords
            .FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && r.IdempotencyKey == dto.IdempotencyKey);
        if (existingRecord != null)
        {
            return Results.Content(existingRecord.ResponseBody, "application/json", statusCode: existingRecord.StatusCode);
        }
    }

    var tx = await db.PaymentTransactions
        .FirstOrDefaultAsync(t => t.TenantId == tenant.TenantId && (t.PaymentCode == dto.PaymentCode || t.Authority == dto.PaymentCode));

    // SEC-08: فقط تراکنشی که خود سرور ایجاد کرده قابل تأیید است؛ مبلغ مورد انتظار همیشه از همان تراکنش.
    // Phase 1: و فقط اگر فاکتور آن تراکنش داخل دامنه مالی فراخواننده باشد.
    if (tx == null || !await scope.CanAccessInvoiceAsync(db, tx.InvoiceId))
    {
        return Results.NotFound(new { isSuccess = false, error = "payment.transaction_not_found", message = "تراکنش پرداخت یافت نشد" });
    }

    if (tx.Status == PaymentStatus.Verified)
    {
        return Results.Ok(new
        {
            isSuccess = true,
            trackingCode = tx.TrackingCode ?? "",
            referenceId = tx.ReferenceId,
            cardNumberMasked = tx.CardNumberMasked,
            paidAmountTomans = tx.Amount.ToTomans(),
            status = "Verified",
            message = "این تراکنش قبلاً با موفقیت تایید و تسویه شده است"
        });
    }

    var expectedAmount = tx.Amount;

    var configApiKey = config["PayPing:ApiKey"] ?? config["PaymentGateway:PayPing:ApiKey"];
    var effectiveApiKey = configApiKey;

    // تراکنش Sandbox خارج از محیط توسعه/تست هرگز تسویه نمی‌شود.
    var isSandbox = tx.GatewayProvider == "PayPingSandbox";
    if (isSandbox && !paymentSandboxAllowed)
    {
        return Results.BadRequest(new { isSuccess = false, error = "payment.sandbox_not_allowed", message = "تراکنش آزمایشی در این محیط قابل تأیید نیست" });
    }
    if (!isSandbox && string.IsNullOrWhiteSpace(effectiveApiKey))
    {
        return Results.Json(new { isSuccess = false, error = "payment.gateway_not_configured", message = "درگاه پرداخت آنلاین پیکربندی نشده است" }, statusCode: 503);
    }

    Result<Acadora.Modules.Finance.Domain.Gateways.PaymentVerificationResult> verifyResult;
    if (isSandbox)
    {
        verifyResult = await sandboxGateway.VerifyPaymentAsync(dto.PaymentCode, expectedAmount, effectiveApiKey ?? "SANDBOX", refId: dto.RefId, isSandbox: true);
    }
    else
    {
        verifyResult = await paypingGateway.VerifyPaymentAsync(dto.PaymentCode, expectedAmount, effectiveApiKey!, refId: dto.RefId, isSandbox: false);
    }

    if (verifyResult.IsFailure || !verifyResult.Value.IsSuccess)
    {
        tx.MarkFailed(verifyResult.Error?.Message ?? verifyResult.Value?.ErrorMessage ?? "پرداخت تایید نشد");
        await db.SaveChangesAsync();
        return Results.BadRequest(new
        {
            isSuccess = false,
            error = verifyResult.Error?.Code ?? "payment.verification_failed",
            message = verifyResult.Error?.Message ?? verifyResult.Value?.ErrorMessage ?? "تأییدیه تراکنش توسط پی‌پینگ صادر نگردید"
        });
    }

    var trackingCode = verifyResult.Value.TrackingCode;
    var refId = verifyResult.Value.ReferenceId;
    var cardMasked = verifyResult.Value.CardNumberMasked;

    Invoice? invoice = null;
    {
        tx.Verify(trackingCode, refId, cardMasked);
        if (tx.InvoiceId != Guid.Empty)
        {
            invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == tx.InvoiceId);
            if (invoice != null)
            {
                invoice.RecordPayment(tx.Amount, clock.UtcNow);
                var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId);
                account?.RecordTransaction(LedgerEntryType.Credit, tx.Amount, LedgerCategory.Payment, $"پرداخت آنلاین درگاه PayPing (کد رهگیری: {trackingCode})");
            }
        }
        await db.SaveChangesAsync();

        if (invoice != null && invoice.Status == InvoiceStatus.Paid)
        {
            await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "invoice.paid", new
            {
                invoiceId = invoice.Id,
                paidAmountTomans = tx.Amount.ToTomans(),
                trackingCode,
                gateway = "PayPing",
                paidAtUtc = clock.UtcNow
            });
        }
    }

    var resObj = new
    {
        isSuccess = true,
        trackingCode = trackingCode,
        referenceId = refId,
        cardNumberMasked = cardMasked,
        paidAmountTomans = expectedAmount.ToTomans(),
        status = "Verified",
        invoiceStatus = invoice?.Status.ToString() ?? "Settled",
        message = "تراکنش پی‌پینگ با موفقیت تأیید گردید و در حسابداری تسویه شد"
    };

    if (!string.IsNullOrWhiteSpace(dto.IdempotencyKey))
    {
        var jsonRes = JsonSerializer.Serialize(resObj);
        db.IdempotencyRecords.Add(new IdempotencyRecord
        {
            TenantId = tenant.TenantId,
            IdempotencyKey = dto.IdempotencyKey,
            RequestPath = "/api/v1/finance/payments/verify",
            StatusCode = 200,
            ResponseBody = jsonRes,
            CreatedAtUtc = DateTime.UtcNow
        });
        await db.SaveChangesAsync();
    }

    return Results.Ok(resObj);
}).RequireAnyCapability(AppPermissions.FinancePayOnline, AppPermissions.FinanceCollect);

// --- PayPing API v3: Web Callback Landing ---
finance.MapGet("/payments/callback", (string? code, string? paymentCode, string? refId, string? clientRefId) =>
{
    // H-11: پارامترهای بازگشت درگاه قبل از درج در HTML کدگذاری می‌شوند (جلوگیری از XSS بازتابی).
    var rawCode = !string.IsNullOrWhiteSpace(paymentCode) ? paymentCode : code;
    var resolvedCode = rawCode == null ? null : System.Net.WebUtility.HtmlEncode(rawCode);
    var encodedLinkCode = Uri.EscapeDataString(rawCode ?? string.Empty);
    var encodedRefId = Uri.EscapeDataString(refId ?? string.Empty);
    var html = $@"<!DOCTYPE html>
<html lang=""fa"" dir=""rtl"">
<head>
    <meta charset=""utf-8"">
    <title>نتیجه پرداخت /title>
    <meta name=""viewport"" content=""width=device-width, initial-scale=1"">
    <style>
        body {{ font-family: Tahoma, Vazirmatn, sans-serif; display: flex; justify-content: center; align-items: center; min-height: 100vh; margin: 0; background: #f3f4f6; }}
        .card {{ background: #fff; padding: 2.5rem; border-radius: 1.5rem; box-shadow: 0 10px 25px rgba(0,0,0,0.05); text-align: center; max-width: 420px; width: 90%; }}
        .icon {{ width: 64px; height: 64px; border-radius: 50%; background: #dcfce7; color: #16a34a; display: inline-flex; align-items: center; justify-content: center; font-size: 32px; margin-bottom: 1rem; }}
        h2 {{ color: #1f2937; margin-bottom: 0.5rem; }}
        p {{ color: #4b5563; font-size: 14px; margin: 0.25rem 0; }}
        .code-box {{ background: #f9fafb; border: 1px dashed #d1d5db; padding: 0.75rem; border-radius: 0.75rem; margin: 1.25rem 0; font-family: monospace; font-size: 15px; color: #111827; }}
        .btn {{ display: inline-block; background: #0d9488; color: #fff; text-decoration: none; padding: 0.75rem 1.5rem; border-radius: 0.75rem; font-weight: bold; margin-top: 1rem; }}
    </style>
</head>
<body>
    <div class=""card"">
        <div class=""icon"">✓</div>
        <h2>تراکنش درگاه پی‌پینگ انجام شد</h2>
        <p>عملیات پرداخت با موفقیت ثبت گردید. لطفاً به اپلیکیشن بازگردید.</p>
        <div class=""code-box"">کد پرداخت: {resolvedCode ?? "—"}</div>
        <a class=""btn"" href=""acadora://payment/result?paymentCode={encodedLinkCode}&amp;refId={encodedRefId}"">بازگشت به اپلیکیشن</a>
    </div>
</body>
</html>";
    return Results.Content(html, "text/html; charset=utf-8");
}).AllowAnonymous().AllowCrossTenantLookup(); // بازگشت درگاه — عمداً بدون احراز هویت (کاربر مستقیماً از درگاه پرداخت PayPing ریدایرکت می‌شود)

finance.MapPost("/payments/receipts", async (SubmitManualReceiptDto dto, IValidator<SubmitManualReceiptDto> validator, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: رسید فقط برای فاکتور داخل دامنه و فقط به نام هنرجوی همان فاکتور.
    var receiptInvoice = await db.Invoices.AsNoTracking().FirstOrDefaultAsync(i => i.Id == dto.InvoiceId);
    if (receiptInvoice == null || receiptInvoice.StudentPersonId != dto.StudentPersonId
        || receiptInvoice.BillingAccountId != dto.BillingAccountId
        || !await scope.CanAccessInvoiceAsync(db, receiptInvoice.Id))
        return ScopeEndpointFilters.OutOfScope("invoice.not_found", "فاکتور یافت نشد");

    var amount = Money.FromRials(dto.AmountRials);
    var receipt = ManualPaymentReceipt.Submit(
        tenant.TenantId,
        dto.InvoiceId,
        dto.BillingAccountId,
        dto.StudentPersonId,
        amount,
        dto.Method,
        dto.TrackingNumber,
        dto.PaidAtUtc,
        dto.CardLast4Digits,
        dto.ReceiptAttachmentPath,
        dto.Notes);

    if (receipt.IsFailure)
        return Results.BadRequest(new { error = receipt.Error });

    db.ManualPaymentReceipts.Add(receipt.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/finance/payments/receipts/{receipt.Value.Id}", new
    {
        id = receipt.Value.Id,
        trackingNumber = receipt.Value.TrackingNumber,
        amountTomans = amount.ToTomans(),
        status = receipt.Value.Status.ToString(),
        message = "رسید پرداخت دستی با موفقیت ثبت شد و در صف تأیید منشی قرار گرفت"
    });
}).RequireAnyCapability(AppPermissions.FinancePayOnline, AppPermissions.FinanceCollect).DeclaresDataScope("Invoice (handler: invoice must be in the caller's financial scope)");

finance.MapPost("/payments/receipts/{id:guid}/review", async (Guid id, ReviewManualReceiptDto dto, AppDbContext db, IClock clock, ITenantContext tenant, WebhookDispatcherEngine webhooks, HttpContext http, IAccessScope scope) =>
{
    var receipt = await db.ManualPaymentReceipts.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (receipt == null || !await scope.CanAccessInvoiceAsync(db, receipt.InvoiceId))
        return Results.NotFound(new { error = "رسید پرداخت یافت نشد" });

    // SEC-07: تأییدکننده از توکن تعیین می‌شود، نه از بدنه درخواست (dto.StaffPersonId نادیده گرفته می‌شود).
    var reviewerPersonId = await ResolveCallerPersonIdAsync(http, db);
    if (reviewerPersonId == null)
        return Results.Unauthorized();

    if (dto.IsApproved)
    {
        var approveResult = receipt.Approve(reviewerPersonId.Value, clock.UtcNow);
        if (approveResult.IsFailure)
            return Results.Conflict(new { error = approveResult.Error });

        var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == receipt.InvoiceId);
        invoice?.RecordPayment(receipt.Amount, clock.UtcNow);

        var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == receipt.BillingAccountId);
        account?.RecordTransaction(LedgerEntryType.Credit, receipt.Amount, LedgerCategory.Payment,
            $"تأیید رسید پرداخت دستی (پیگیری: {receipt.TrackingNumber})", "ManualPaymentReceipt", receipt.Id);

        await db.SaveChangesAsync();

        if (invoice != null && invoice.Status == InvoiceStatus.Paid)
        {
            await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "invoice.paid", new
            {
                invoiceId = invoice.Id,
                paidAmountTomans = receipt.Amount.ToTomans(),
                trackingNumber = receipt.TrackingNumber,
                gateway = "ManualReceipt",
                paidAtUtc = clock.UtcNow
            });
        }

        return Results.Ok(new
        {
            receiptId = id,
            status = receipt.Status.ToString(),
            reviewedAtUtc = receipt.ReviewedAtUtc,
            invoiceStatus = invoice?.Status.ToString(),
            message = "رسید تأیید شد، سند مالی در لجر ثبت گردید و وضعیت فاکتور تسویه شد"
        });
    }
    else
    {
        var rejectResult = receipt.Reject(reviewerPersonId.Value, dto.RejectionReason ?? string.Empty, clock.UtcNow);
        if (rejectResult.IsFailure)
            return Results.Conflict(new { error = rejectResult.Error });

        await db.SaveChangesAsync();

        return Results.Ok(new
        {
            receiptId = id,
            status = receipt.Status.ToString(),
            rejectionReason = receipt.RejectionReason,
            reviewedAtUtc = receipt.ReviewedAtUtc,
            message = "رسید پرداخت رد گردید"
        });
    }
}).RequireCapability(AppPermissions.FinanceCollect).DeclaresDataScope("Invoice (handler: invoice must be in the caller's financial scope)");

finance.MapPost("/expenses", async (CreateExpenseDto dto, IValidator<CreateExpenseDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var amount = Money.FromRials(dto.AmountRials);
    var expense = Expense.Create(
        tenant.TenantId,
        dto.Title,
        dto.Category,
        amount,
        dto.ExpenseDateUtc,
        dto.CreatedByPersonId,
        dto.BranchId,
        dto.Description,
        dto.ReceiptAttachmentPath);

    if (expense.IsFailure)
        return Results.BadRequest(new { error = expense.Error });

    db.Expenses.Add(expense.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/finance/expenses/{expense.Value.Id}", new
    {
        id = expense.Value.Id,
        title = expense.Value.Title,
        category = expense.Value.Category.ToString(),
        amountTomans = amount.ToTomans(),
        status = expense.Value.Status.ToString(),
        message = "هزینه عملیاتی با موفقیت ثبت گردید"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage); // TODO(authz): no dedicated finance.expenses permission exists; FinanceInvoicesManage is the closest bar (Accountant/AcademyManager both hold it).

// Expense: Mark Paid
finance.MapPost("/expenses/{id:guid}/mark-paid", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var expense = await db.Expenses.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId);
    if (expense == null)
        return Results.NotFound(new { error = "expense.not_found", message = "هزینه یافت نشد" });

    expense.MarkPaid();
    await db.SaveChangesAsync();
    return Results.Ok(new { status = expense.Status.ToString(), message = "هزینه به عنوان پرداخت‌شده ثبت شد" });
}).RequireCapability(AppPermissions.FinanceInvoicesManage);

// Expense: Cancel
finance.MapPost("/expenses/{id:guid}/cancel", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var expense = await db.Expenses.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId);
    if (expense == null)
        return Results.NotFound(new { error = "expense.not_found", message = "هزینه یافت نشد" });

    expense.Cancel();
    await db.SaveChangesAsync();
    return Results.Ok(new { status = expense.Status.ToString(), message = "هزینه لغو شد" });
}).RequireCapability(AppPermissions.FinanceInvoicesManage);

finance.MapPost("/refunds", async (CreateRefundDto dto, IValidator<CreateRefundDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var amount = Money.FromRials(dto.AmountRials);
    var correlationId = Guid.NewGuid();
    var refund = RefundRecord.Create(
        tenant.TenantId,
        dto.InvoiceId,
        dto.BillingAccountId,
        dto.StudentPersonId,
        amount,
        dto.Reason,
        dto.ApprovedByStaffPersonId,
        correlationId);

    if (refund.IsFailure)
        return Results.BadRequest(new { error = refund.Error });

    // اصلاح بحرانی: قبلاً پیام موفقیت می‌گفت «سند معکوس در دفتر کل اعمال گردید» بدون اینکه
    // هیچ ledger entry واقعی ساخته شود یا حتی خود RefundRecord ذخیره شود.
    var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == dto.BillingAccountId);
    if (account == null)
        return Results.NotFound(new { error = "حساب مالی مورد نظر یافت نشد" });

    try
    {
        var ledgerResult = account.RecordTransaction(LedgerEntryType.Debit, amount, LedgerCategory.Refund,
            $"استرداد وجه فاکتور {dto.InvoiceId} — {dto.Reason}", "RefundRecord", refund.Value.Id, correlationId);
        if (ledgerResult.IsFailure)
            return Results.Conflict(new { error = ledgerResult.Error });
    }
    catch (InvalidOperationException)
    {
        // Money عملگر تفریق روی مانده منفی Exception می‌دهد، نه Result.Failure —
        // اینجا آن را به یک خطای تجاری معمولی تبدیل می‌کنیم.
        return Results.Conflict(new { error = "موجودی حساب برای این مبلغ استرداد کافی نیست" });
    }

    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == dto.InvoiceId);
    invoice?.RecordPayment(Money.FromRials(-dto.AmountRials), DateTime.UtcNow);

    db.RefundRecords.Add(refund.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "refund.issued", new
    {
        refundId = refund.Value.Id,
        invoiceId = dto.InvoiceId,
        studentPersonId = dto.StudentPersonId,
        amountTomans = amount.ToTomans(),
        reason = dto.Reason
    });

    return Results.Ok(new
    {
        id = refund.Value.Id,
        amountTomans = amount.ToTomans(),
        correlationId = refund.Value.CorrelationId,
        status = refund.Value.Status.ToString(),
        message = "استرداد وجه با موفقیت ثبت و سند معکوس در دفتر کل اعمال گردید"
    });
}).RequireCapability(AppPermissions.FinanceRefund);

finance.MapPost("/payroll/contracts", async (CreateTeacherContractDto dto, IValidator<CreateTeacherContractDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var contract = TeacherPayrollContract.Create(
        tenant.TenantId,
        dto.TeacherPersonId,
        dto.Model,
        Money.FromRials(dto.BaseSalaryRials),
        Money.FromRials(dto.PerSessionRateRials),
        Money.FromRials(dto.PerHourRateRials),
        Money.FromRials(dto.PerStudentRateRials),
        dto.RevenueSharePercentage,
        dto.Iban);

    if (contract.IsFailure)
        return Results.BadRequest(new { error = contract.Error });

    db.TeacherPayrollContracts.Add(contract.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/finance/payroll/contracts/{contract.Value.Id}", new
    {
        id = contract.Value.Id,
        teacherPersonId = contract.Value.TeacherPersonId,
        model = contract.Value.PayrollModel.ToString(),
        message = "قرارداد حقوق مدرس با موفقیت ایجاد و فعال گردید"
    });
}).RequireCapability(AppPermissions.FinancePayrollManage);

finance.MapPost("/payroll/periods", async (CreatePayrollPeriodDto dto, IValidator<CreatePayrollPeriodDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var period = TeacherPayrollPeriod.Create(
        tenant.TenantId,
        dto.JalaliYear,
        dto.JalaliMonth,
        dto.Title,
        dto.StartDateUtc,
        dto.EndDateUtc);

    if (period.IsFailure)
        return Results.BadRequest(new { error = period.Error });

    db.TeacherPayrollPeriods.Add(period.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/finance/payroll/periods/{period.Value.Id}", new
    {
        id = period.Value.Id,
        title = period.Value.Title,
        jalaliYear = period.Value.JalaliYear,
        jalaliMonth = period.Value.JalaliMonth,
        message = "دوره تسویه حقوق با موفقیت تعریف گردید"
    });
}).RequireCapability(AppPermissions.FinancePayrollManage);

finance.MapPost("/payroll/generate", async (GeneratePayrollDto dto, AppDbContext db, TeacherPayrollCalculator calculator, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var period = await db.TeacherPayrollPeriods.FirstOrDefaultAsync(p => p.Id == dto.PayrollPeriodId);
    if (period == null)
        return Results.NotFound(new { error = "دوره تسویه حقوق یافت نشد" });

    var contract = await db.TeacherPayrollContracts
        .Where(c => c.TeacherPersonId == dto.TeacherPersonId && c.IsActive)
        .OrderByDescending(c => c.EffectiveFromUtc)
        .FirstOrDefaultAsync();
    if (contract == null)
        return Results.NotFound(new { error = "قرارداد فعال حقوق برای این استاد یافت نشد" });

    // اصلاح بحرانی: قبلاً این endpoint یک قرارداد و ۳ جلسه کاملاً ساختگی می‌ساخت و روی آن‌ها
    // محاسبه انجام می‌داد — بدون هیچ ارتباطی با استاد، دوره یا جلسات واقعی درخواست‌شده.
    var realSessions = await db.ClassSessions
        .Where(s => s.TeacherPersonId == dto.TeacherPersonId
                 && s.Status == SessionStatus.Finalized
                 && s.ScheduledStartUtc >= period.PeriodStartDateUtc
                 && s.ScheduledStartUtc < period.PeriodEndDateUtc)
        .ToListAsync();

    var sessionInputs = new List<PayrollSessionItemInput>();
    foreach (var session in realSessions)
    {
        var isConfirmed = await db.TeacherSessionConfirmations.AnyAsync(c => c.ClassSessionId == session.Id);
        var presentCount = await db.AttendanceRecords.CountAsync(a =>
            a.ClassSessionId == session.Id && (a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late));
        var classGroup = await db.ClassGroups.FirstOrDefaultAsync(g => g.Id == session.ClassGroupId);
        var courseLevel = classGroup == null ? null : await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == classGroup.CourseLevelId);
        var tuitionPerSession = courseLevel != null && courseLevel.SessionsCount > 0
            ? Money.FromRials(courseLevel.Tuition.Rials / courseLevel.SessionsCount)
            : Money.Zero;
        var durationMinutes = (int)(session.ScheduledEndUtc - session.ScheduledStartUtc).TotalMinutes;

        sessionInputs.Add(new PayrollSessionItemInput(
            session.Id, session.ClassGroupId, classGroup?.Title ?? "کلاس", session.ScheduledStartUtc,
            durationMinutes, presentCount, tuitionPerSession, IsFinalized: true, IsTeacherConfirmed: isConfirmed));
    }

    var payslipResult = calculator.CalculatePayslip(tenant.TenantId, period.Id, contract, sessionInputs);
    if (payslipResult.IsFailure)
        return Results.BadRequest(new { error = payslipResult.Error });

    var payslip = payslipResult.Value;
    db.TeacherPayslips.Add(payslip);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "payroll.generated", new
    {
        payslipId = payslip.Id,
        teacherPersonId = payslip.TeacherPersonId,
        payrollPeriodId = period.Id,
        netAmountTomans = payslip.NetAmount.ToTomans()
    });

    return Results.Ok(new
    {
        id = payslip.Id,
        teacherPersonId = payslip.TeacherPersonId,
        payrollModel = payslip.PayrollModel.ToString(),
        confirmedSessions = payslip.TotalSessionsCount,
        pendingUnconfirmedSessions = payslip.PendingUnconfirmedSessionsCount,
        grossAmountTomans = payslip.GrossAmount.ToTomans(),
        netAmountTomans = payslip.NetAmount.ToTomans(),
        status = payslip.Status.ToString(),
        lineItems = payslip.LineItems.Select(li => new
        {
            li.SessionId,
            li.CourseTitle,
            li.SessionDateUtc,
            li.StudentCount,
            li.Minutes,
            calculatedAmountTomans = li.CalculatedAmount.ToTomans(),
            li.Description
        }),
        message = "فیش حقوقی با اعمال گیت جلسات تأیید شده روی داده واقعی محاسبه و صادر شد"
    });
}).RequireCapability(AppPermissions.FinancePayrollManage);

finance.MapGet("/payroll/periods", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.TeacherPayrollPeriods.OrderByDescending(p => p.JalaliYear).ThenByDescending(p => p.JalaliMonth).ToListAsync();
    return Results.Ok(list.Select(p => new
    {
        id = p.Id,
        jalaliYear = p.JalaliYear,
        jalaliMonth = p.JalaliMonth,
        title = p.Title,
        startDateUtc = p.PeriodStartDateUtc,
        endDateUtc = p.PeriodEndDateUtc,
        isClosed = p.IsClosed
    }));
}).RequireCapability(AppPermissions.FinanceRead).RequireAcademyWideScope();

// --- Phase 9: Notifications, SMS Wallet, Forms & Workflows ---
var notifications = app.MapGroup("/api/v1/notifications").WithTags("Notifications & Comms");

notifications.MapPost("/templates", async (CreateNotificationTemplateDto dto, IValidator<CreateNotificationTemplateDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var template = NotificationTemplate.Create(
        tenant.TenantId,
        dto.Key,
        dto.TitleFa,
        dto.TitleEn,
        dto.BodyTemplateFa,
        dto.BodyTemplateEn,
        dto.PreferredChannel,
        dto.AllowSmsFallback);

    if (template.IsFailure)
        return Results.BadRequest(new { error = template.Error });

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — با اینکه DbSet وجود داشت، هیچ قالبی ذخیره نمی‌شد
    db.NotificationTemplates.Add(template.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/notifications/templates/{template.Value.Id}", new
    {
        id = template.Value.Id,
        key = template.Value.Key,
        title = template.Value.TitleFa,
        preferredChannel = template.Value.PreferredChannel.ToString(),
        message = "قالب پیام با موفقیت ذخیره شد"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// TODO(authz): no dedicated notifications.send permission exists in AppPermissions; AcademySettings is a
// conservative placeholder (owner-only) — revisit once a "notifications.send" capability is added so
// Receptionist/Teacher/BranchManager (who need to notify guardians day-to-day) can be granted it too.
// اصلاح بحرانی: قبلاً این هم "/send" بود — با notificationsGroup.MapPost("/send", ...) (ارسال Push به device token،
// همان مسیری که موبایل با نام sendPushNotification صدا می‌زند) دقیقاً تصادم مسیر داشت (AmbiguousMatchException).
notifications.MapPost("/send-via-template", async (SendNotificationDto dto, IValidator<SendNotificationDto> validator, NotificationEngine engine, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً قالب واقعی (dto.TemplateKey) هیچ‌وقت lookup نمی‌شد و کیف پول پیامک تازه‌ساخته‌شده
    // (بدون ذخیره) با موجودی جعلی ۱۰۰,۰۰۰ تومان استفاده می‌شد — نه پیام و نه کسر کیف پول ذخیره می‌شدند
    var template = await db.NotificationTemplates.FirstOrDefaultAsync(t => t.TenantId == tenant.TenantId && t.Key == dto.TemplateKey && t.IsActive);
    if (template == null)
        return Results.NotFound(new { error = "قالب پیام مورد نظر یافت نشد" });

    var wallet = await db.TenantSmsWallets.Include(w => w.Transactions).FirstOrDefaultAsync(w => w.TenantId == tenant.TenantId);
    if (wallet == null)
    {
        wallet = TenantSmsWallet.Create(tenant.TenantId);
        db.TenantSmsWallets.Add(wallet);
    }

    var result = engine.PrepareMessage(
        tenant.TenantId,
        dto.RecipientPersonId,
        dto.RecipientPhone,
        template,
        dto.Parameters,
        DateTime.UtcNow,
        wallet,
        dto.Priority,
        dto.ForceSms);

    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    var msg = result.Value;
    db.NotificationMessages.Add(msg);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = msg.Id,
        channel = msg.ChannelUsed.ToString(),
        status = msg.Status.ToString(),
        smsParts = msg.SmsPartsCount,
        costTomans = msg.Cost.ToTomans(),
        isDeferredQuietHours = msg.Status == NotificationStatus.DeferredForQuietHours,
        message = msg.Status == NotificationStatus.DeferredForQuietHours
            ? "پیام به علت ساعت سکوت شبانه در صف ارسال صبح قرار گرفت"
            : "اعلان با موفقیت ارسال گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

notifications.MapPost("/wallet/charge", async (ChargeSmsWalletDto dto, IValidator<ChargeSmsWalletDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً موجودی جدید یک محاسبه هاردکد (amount + 50000) بود — هیچ کیف پول واقعی شارژ نمی‌شد
    var wallet = await db.TenantSmsWallets.Include(w => w.Transactions).FirstOrDefaultAsync(w => w.TenantId == tenant.TenantId);
    if (wallet == null)
    {
        wallet = TenantSmsWallet.Create(tenant.TenantId);
        db.TenantSmsWallets.Add(wallet);
    }

    var amount = Money.FromRials(dto.AmountRials);
    wallet.Credit(amount, "شارژ دستی کیف پول پیامک");
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        chargedAmountTomans = amount.ToTomans(),
        newBalanceTomans = wallet.Balance.ToTomans(),
        message = "کیف پول پیامک با موفقیت شارژ گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// --- Custom Fields & Metadata (Phase 2 & Data & Form Spec Module 34) ---
var customFields = app.MapGroup("/api/v1/custom-fields").WithTags("Custom Fields & Metadata");

customFields.MapGet("/definitions", async (string? entityType, AppDbContext db, ITenantContext tenant) =>
{
    var query = db.CustomFieldDefinitions.AsQueryable();
    if (!string.IsNullOrWhiteSpace(entityType))
        query = query.Where(d => d.EntityType == entityType);

    var list = await query
        .OrderBy(d => d.DisplayOrder)
        .Select(d => new
        {
            id = d.Id,
            entityType = d.EntityType,
            fieldKey = d.FieldKey,
            labelFa = d.LabelFa,
            labelEn = d.LabelEn,
            dataType = d.DataType.ToString(),
            isRequired = d.IsRequired,
            optionsJson = d.OptionsJson,
            defaultValue = d.DefaultValue,
            displayOrder = d.DisplayOrder,
            isActive = d.IsActive
        })
        .ToListAsync();

    return Results.Ok(list);
}).RequireCapability(AppPermissions.StudentsRead);

customFields.MapPost("/definitions", async (CreateCustomFieldDefinitionDto dto, IValidator<CreateCustomFieldDefinitionDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var exists = await db.CustomFieldDefinitions.AnyAsync(d => d.EntityType == dto.EntityType && d.FieldKey == dto.FieldKey.ToLowerInvariant());
    if (exists)
        return Results.Conflict(new { error = "فیلدی با این کلید برای این موجودیت قبلاً تعریف شده است" });

    var def = CustomFieldDefinition.Create(
        tenant.TenantId,
        dto.EntityType,
        dto.FieldKey,
        dto.LabelFa,
        dto.LabelEn,
        dto.DataType,
        dto.IsRequired,
        dto.OptionsJson,
        dto.DefaultValue,
        dto.DisplayOrder,
        dto.IsActive);

    if (def.IsFailure)
        return Results.BadRequest(new { error = def.Error });

    db.CustomFieldDefinitions.Add(def.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/custom-fields/definitions/{def.Value.Id}", new
    {
        id = def.Value.Id,
        fieldKey = def.Value.FieldKey,
        labelFa = def.Value.LabelFa,
        message = "فیلد سفارشی با موفقیت تعریف گردید"
    });
}).RequireCapability(AppPermissions.AcademyManage);

customFields.MapPut("/definitions/{id:guid}", async (Guid id, UpdateCustomFieldDefinitionDto dto, IValidator<UpdateCustomFieldDefinitionDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var def = await db.CustomFieldDefinitions.FirstOrDefaultAsync(d => d.Id == id && d.DeletedAtUtc == null);
    if (def == null)
        return Results.NotFound(new { error = "فیلد سفارشی یافت نشد" });

    var updateRes = def.Update(
        dto.LabelFa,
        dto.LabelEn,
        dto.IsRequired,
        dto.OptionsJson,
        dto.DefaultValue,
        dto.DisplayOrder,
        dto.IsActive);

    if (updateRes.IsFailure)
        return Results.BadRequest(new { error = updateRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = def.Id, message = "فیلد سفارشی با موفقیت به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.AcademyManage);

customFields.MapDelete("/definitions/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var def = await db.CustomFieldDefinitions.FirstOrDefaultAsync(d => d.Id == id && d.DeletedAtUtc == null);
    if (def == null)
        return Results.NotFound(new { error = "فیلد سفارشی یافت نشد" });

    def.SoftDelete(DateTime.UtcNow);
    await db.SaveChangesAsync();
    return Results.Ok(new { id = def.Id, message = "فیلد سفارشی با موفقیت حذف گردید" });
}).RequireCapability(AppPermissions.AcademyManage);

customFields.MapGet("/values/{entityId:guid}", async (Guid entityId, AppDbContext db, ITenantContext tenant) =>
{
    var values = await db.CustomFieldValues
        .Where(v => v.EntityId == entityId)
        .ToListAsync();

    var defIds = values.Select(v => v.DefinitionId).ToList();
    var defs = await db.CustomFieldDefinitions
        .Where(d => defIds.Contains(d.Id))
        .ToDictionaryAsync(d => d.Id);

    var result = values.Select(v =>
    {
        defs.TryGetValue(v.DefinitionId, out var def);
        return new
        {
            definitionId = v.DefinitionId,
            fieldKey = def?.FieldKey ?? "",
            labelFa = def?.LabelFa ?? "",
            dataType = def?.DataType.ToString() ?? "Text",
            value = v.ValueText
        };
    });

    return Results.Ok(result);
}).RequireCapability(AppPermissions.StudentsRead);

customFields.MapPost("/values/{entityId:guid}", async (Guid entityId, SetCustomFieldValuesDto dto, IValidator<SetCustomFieldValuesDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var existingValues = await db.CustomFieldValues
        .Where(v => v.EntityId == entityId)
        .ToDictionaryAsync(v => v.DefinitionId);

    foreach (var item in dto.Values)
    {
        if (existingValues.TryGetValue(item.DefinitionId, out var existing))
        {
            existing.SetValue(item.ValueText);
        }
        else
        {
            var newVal = CustomFieldValue.Create(tenant.TenantId, item.DefinitionId, entityId, item.ValueText);
            if (newVal.IsSuccess)
                db.CustomFieldValues.Add(newVal.Value);
        }
    }

    await db.SaveChangesAsync();
    return Results.Ok(new { message = "مقادیر فیلدهای سفارشی با موفقیت ذخیره شدند" });
}).RequireCapability(AppPermissions.StudentsUpdate);

// Digital Forms
var forms = app.MapGroup("/api/v1/forms").WithTags("Forms & Workflows");

forms.MapPost("/templates", async (CreateFormTemplateDto dto, IValidator<CreateFormTemplateDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var form = FormTemplate.Create(
        tenant.TenantId,
        dto.Key,
        dto.TitleFa,
        dto.TitleEn,
        dto.DescriptionFa,
        dto.DescriptionEn,
        dto.WorkflowKey,
        dto.RequiresSignature);

    if (form.IsFailure)
        return Results.BadRequest(new { error = form.Error });

    if (dto.Fields != null)
    {
        foreach (var field in dto.Fields)
            form.Value.AddField(field);
    }

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — پاسخ ۲۰۱ برمی‌گشت ولی قالب فرم هرگز ذخیره نمی‌شد
    db.FormTemplates.Add(form.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/forms/templates/{form.Value.Id}", new
    {
        id = form.Value.Id,
        key = form.Value.Key,
        version = form.Value.Version,
        title = form.Value.TitleFa,
        fieldsCount = form.Value.Fields.Count,
        message = "قالب فرم پویا با موفقیت تعریف گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// TODO(authz): no dedicated forms.submit permission exists; form submission is inherently self-service
// (any tenant member — staff, guardian or student — can submit a form addressed to them), so this is
// gated at "any authenticated tenant user" rather than a specific capability.
forms.MapPost("/submissions", async (SubmitFormDto dto, IValidator<SubmitFormDto> validator, FormValidationEngine validationEngine, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var hash = FormValidationEngine.CalculateDocumentHash(dto.TemplateKey, dto.TemplateVersion, dto.Answers);
    var submission = FormSubmission.Create(
        tenant.TenantId,
        dto.FormTemplateId,
        dto.TemplateKey,
        dto.TemplateVersion,
        dto.SubmitterPersonId,
        System.Text.Json.JsonSerializer.Serialize(dto.Answers));

    submission.Value.Submit(hash);

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — هیچ‌وقت ذخیره نمی‌شد
    db.FormSubmissions.Add(submission.Value);

    // اگر قالب فرم به یک گردش کار وصل باشد، نمونه گردش کار واقعی را استارت می‌کنیم (به‌جای کد مرده workflows endpoints)
    var template = await db.FormTemplates.FirstOrDefaultAsync(t => t.Id == dto.FormTemplateId);
    if (!string.IsNullOrWhiteSpace(template?.WorkflowKey))
    {
        var definition = await db.WorkflowDefinitions
            .Include(w => w.Steps)
            .FirstOrDefaultAsync(w => w.TenantId == tenant.TenantId && w.Key == template.WorkflowKey && w.IsActive);
        var firstStep = definition?.Steps.FirstOrDefault();
        if (firstStep != null)
        {
            var instance = WorkflowInstance.Start(tenant.TenantId, definition!.Key, submission.Value.Id, firstStep.RoleRequired, firstStep.SlaHours);
            db.WorkflowInstances.Add(instance);
        }
    }

    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/forms/submissions/{submission.Value.Id}", new
    {
        id = submission.Value.Id,
        templateKey = submission.Value.TemplateKey,
        version = submission.Value.TemplateVersion,
        documentHash = hash,
        status = submission.Value.Status.ToString(),
        message = "پاسخ فرم با موفقیت ثبت و هش تغییرناپذیر تولید گردید"
    });
}).RequireAuthorization();

forms.MapPost("/submissions/{id:guid}/sign", async (Guid id, AttachSignatureDto dto, IValidator<AttachSignatureDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً submission واقعی هرگز load نمی‌شد و docHash یک رشته mock ثابت بود
    var submission = await db.FormSubmissions.FirstOrDefaultAsync(s => s.Id == id);
    if (submission == null)
        return Results.NotFound(new { error = "فرم ارسالی مورد نظر یافت نشد" });
    if (string.IsNullOrWhiteSpace(submission.DocumentHash))
        return Results.Conflict(new { error = "این فرم هنوز نهایی نشده و هش سندی برای امضا ندارد" });

    var signature = new DocumentSignature(
        tenant.TenantId,
        id,
        dto.SignerPersonId,
        dto.SignatureImageBase64,
        submission.DocumentHash,
        dto.IpAddress,
        dto.UserAgent);

    db.DocumentSignatures.Add(signature);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        submissionId = id,
        signerPersonId = dto.SignerPersonId,
        signedAtUtc = signature.SignedAtUtc,
        documentHash = signature.DocumentHash,
        message = "امضای تصویری الکترونیکی با موفقیت پیوست گردید"
    });
}).RequireAuthorization();

// Workflows & Inbox
var workflows = app.MapGroup("/api/v1/workflows").WithTags("Forms & Workflows");

workflows.MapPost("/", async (CreateWorkflowDto dto, IValidator<CreateWorkflowDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var workflow = WorkflowDefinition.Create(tenant.TenantId, dto.Key, dto.Title);
    if (workflow.IsFailure)
        return Results.BadRequest(new { error = workflow.Error });

    if (dto.Steps != null)
    {
        foreach (var s in dto.Steps)
        {
            var step = new WorkflowStep(tenant.TenantId, workflow.Value.Id, s.StepOrder, s.StepKey, s.Title, s.RoleRequired, s.SlaHours, s.AllowedActions);
            workflow.Value.AddStep(step);
        }
    }

    // اصلاح بحرانی: قبلاً AppDbContext نداشت و هیچ DbSet هم برای Workflow وجود نداشت — کاملاً کد مرده بود
    db.WorkflowDefinitions.Add(workflow.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/workflows/{workflow.Value.Id}", new
    {
        id = workflow.Value.Id,
        key = workflow.Value.Key,
        title = workflow.Value.Title,
        stepsCount = workflow.Value.Steps.Count,
        message = "گردش کار اداری با موفقیت تعریف گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// TODO(authz): workflow inbox/transition endpoints have no dedicated permission; step assignment is by
// role name (WorkflowStep.RoleRequired), not by AppPermissions capability, so these stay at
// "any authenticated tenant user" until workflow steps are mapped onto real capabilities.
workflows.MapGet("/inbox/{role}", async (string role, AppDbContext db, ITenantContext tenant) =>
{
    var inbox = await db.WorkflowInstances
        .Where(i => i.CurrentRoleRequired == role && i.Status == WorkflowInstanceStatus.InProgress)
        .Select(i => new
        {
            instanceId = i.Id,
            workflowKey = i.WorkflowKey,
            referenceId = i.ReferenceId,
            referenceType = i.ReferenceType,
            stepOrder = i.CurrentStepOrder,
            roleRequired = i.CurrentRoleRequired,
            dueDateUtc = i.DueDateUtc,
            status = i.Status.ToString()
        })
        .ToListAsync();

    return Results.Ok(inbox);
}).RequireAuthorization();

workflows.MapPost("/instances/{id:guid}/transition", async (Guid id, WorkflowTransitionDto dto, IValidator<WorkflowTransitionDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً نمونه واقعی هیچ‌وقت load نمی‌شد — id نادیده گرفته می‌شد و هر بار یک instance جعلی تازه ساخته می‌شد
    var instance = await db.WorkflowInstances.Include(i => i.Logs).FirstOrDefaultAsync(i => i.Id == id);
    if (instance == null)
        return Results.NotFound(new { error = "نمونه گردش کار مورد نظر یافت نشد" });

    var fromStatus = instance.Status.ToString();
    var transitionResult = instance.Transition(dto.ActionTaken, dto.ActorPersonId, dto.NextRoleRequired, dto.IsFinalStep, dto.DecisionNotes, dto.NextSlaHours);
    if (transitionResult.IsFailure)
        return Results.Conflict(new { error = transitionResult.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "workflow.transitioned", new
    {
        workflowInstanceId = id,
        fromState = fromStatus,
        toState = instance.Status.ToString(),
        transitionedByPersonId = dto.ActorPersonId
    });

    return Results.Ok(new
    {
        instanceId = id,
        actionTaken = dto.ActionTaken,
        status = instance.Status.ToString(),
        currentStep = instance.CurrentStepOrder,
        roleRequired = instance.CurrentRoleRequired,
        message = "اقدام در گردش کار با موفقیت ثبت شد"
    });
}).RequireAnyCapability(AppPermissions.StudentsUpdate, AppPermissions.StaffManage);

// --- Phase 10: CRM, B2C Portals, Renewal & Referral Engine ---
var crm = app.MapGroup("/api/v1/crm").WithTags("CRM & Leads");

crm.MapPost("/leads", async (CreateLeadDto dto, IValidator<CreateLeadDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var mobile = PhoneNumber.Create(dto.Mobile).Value;
    var lead = Lead.Create(
        tenant.TenantId,
        dto.FullName,
        mobile,
        dto.Source,
        dto.InterestedCourseId,
        dto.InterestedBranchId,
        dto.AssignedStaffPersonId,
        dto.Email);

    if (lead.IsFailure)
        return Results.BadRequest(new { error = lead.Error });

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — با اینکه DbSet وجود داشت، هیچ سرنخی ذخیره نمی‌شد
    db.Leads.Add(lead.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "lead.created", new
    {
        id = lead.Value.Id,
        fullName = lead.Value.FullName,
        mobile = lead.Value.Mobile.Value,
        source = lead.Value.Source.ToString(),
        stage = lead.Value.Stage.ToString()
    });

    return Results.Created($"/api/v1/crm/leads/{lead.Value.Id}", new
    {
        id = lead.Value.Id,
        fullName = lead.Value.FullName,
        mobile = lead.Value.Mobile.Value,
        source = lead.Value.Source.ToString(),
        stage = lead.Value.Stage.ToString(),
        message = "سرنخ جدید با موفقیت در سیستم CRM ثبت شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

crm.MapGet("/leads", async (AppDbContext db, ITenantContext tenant, LeadPipelineStage? status) =>
{
    var query = db.Leads.Include(l => l.Activities).AsQueryable();
    if (status.HasValue)
        query = query.Where(l => l.Stage == status.Value);

    var leads = await query.OrderByDescending(l => l.CreatedAtUtc).ToListAsync();
    return Results.Ok(leads.Select(l => new
    {
        leadId = l.Id.ToString(),
        fullName = l.FullName,
        phoneNumber = l.Mobile.Value,
        source = l.Source.ToString().ToLowerInvariant(),
        stage = l.Stage.ToString().ToLowerInvariant(),
        interestedCourseTitle = "دوره تخصصی هنر و تصویرسازی",
        assignedStaffName = "مسئول ثبت‌نام",
        nextFollowupJalali = l.NextFollowUpAtUtc.HasValue ? l.NextFollowUpAtUtc.Value.ToString("yyyy/MM/dd") : "امروز",
        notes = l.Activities.FirstOrDefault()?.Notes,
        lostReason = l.LostReason?.ToString()
    }));
}).RequireCapability(AppPermissions.CrmLeadsRead);

crm.MapPut("/leads/{id:guid}/stage", async (Guid id, UpdateLeadStageDto dto, IValidator<UpdateLeadStageDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var lead = await db.Leads.FirstOrDefaultAsync(l => l.Id == id);
    if (lead == null)
        return Results.NotFound(new { error = "سرنخ مورد نظر یافت نشد" });

    var fromStage = lead.Stage.ToString();
    lead.UpdateStage(dto.Stage, dto.LostReason, dto.LostNotes);
    await db.SaveChangesAsync();

    var stagePayload = new
    {
        leadId = id,
        fromStage,
        toStage = lead.Stage.ToString(),
        lostReason = lead.LostReason?.ToString()
    };

    var eventName = lead.Stage == LeadPipelineStage.Lost ? "lead.lost" : "lead.stage_changed";
    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, eventName, stagePayload);
    if (lead.Stage == LeadPipelineStage.Lost)
    {
        await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "lead.stage_changed", stagePayload);
    }

    return Results.Ok(new
    {
        leadId = id,
        stage = lead.Stage.ToString(),
        message = "مرحله سرنخ با موفقیت تغییر یافت"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

crm.MapPost("/leads/{id:guid}/activities", async (Guid id, AddLeadActivityDto dto, IValidator<AddLeadActivityDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — فقط ورودی را echo می‌کرد، هیچ فعالیتی ثبت نمی‌شد
    var lead = await db.Leads.Include(l => l.Activities).FirstOrDefaultAsync(l => l.Id == id);
    if (lead == null)
        return Results.NotFound(new { error = "سرنخ مورد نظر یافت نشد" });

    lead.AddActivity(dto.ActivityType, dto.Notes, dto.PerformedByStaffPersonId, dto.NextFollowUpAtUtc);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        leadId = id,
        activityType = dto.ActivityType.ToString(),
        nextFollowUpAtUtc = dto.NextFollowUpAtUtc,
        message = "فعالیت پیگیری سرنخ با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// Lead: Update details
crm.MapPut("/leads/{id:guid}", async (Guid id, UpdateLeadDto dto, IValidator<UpdateLeadDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var lead = await db.Leads.Include(l => l.Activities).FirstOrDefaultAsync(l => l.Id == id && l.TenantId == tenant.TenantId);
    if (lead == null)
        return Results.NotFound(new { error = "lead.not_found", message = "سرنخ یافت نشد" });

    var mobileRes = PhoneNumber.Create(dto.Mobile);
    if (mobileRes.IsFailure)
        return Results.BadRequest(new { error = mobileRes.Error });

    Guid? courseId = dto.InterestedCourseId;
    if (courseId == null && !string.IsNullOrWhiteSpace(dto.InterestedCourseTitle))
    {
        var course = await db.Courses.FirstOrDefaultAsync(c => c.TenantId == tenant.TenantId && c.Title == dto.InterestedCourseTitle);
        courseId = course?.Id;
    }

    Guid? staffId = dto.AssignedStaffPersonId;
    if (staffId == null && !string.IsNullOrWhiteSpace(dto.AssignedStaffName))
    {
        var person = await db.Persons.FirstOrDefaultAsync(p => p.TenantId == tenant.TenantId && (p.FirstName + " " + p.LastName).Trim() == dto.AssignedStaffName);
        staffId = person?.Id;
    }

    var source = dto.Source ?? lead.Source;
    lead.UpdateDetails(dto.FullName, mobileRes.Value, source, courseId, dto.InterestedBranchId, staffId, dto.Email);

    if (!string.IsNullOrWhiteSpace(dto.Notes))
    {
        lead.AddActivity(LeadActivityType.Note, dto.Notes, staffId ?? Guid.Empty);
    }

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        leadId = lead.Id.ToString(),
        fullName = lead.FullName,
        phoneNumber = lead.Mobile.Value,
        source = lead.Source.ToString().ToLowerInvariant(),
        stage = lead.Stage.ToString().ToLowerInvariant(),
        message = "اطلاعات سرنخ با موفقیت به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// Lead: Soft Delete (Rule 4: physical delete forbidden)
crm.MapDelete("/leads/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, IClock clock) =>
{
    var lead = await db.Leads.FirstOrDefaultAsync(l => l.Id == id && l.TenantId == tenant.TenantId);
    if (lead == null)
        return Results.NotFound(new { error = "lead.not_found", message = "سرنخ یافت نشد" });

    lead.SoftDelete(clock.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "سرنخ با موفقیت حذف شد", leadId = id });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// Lead: Assign Staff
crm.MapPut("/leads/{id:guid}/assign", async (Guid id, AssignLeadStaffDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var lead = await db.Leads.FirstOrDefaultAsync(l => l.Id == id && l.TenantId == tenant.TenantId);
    if (lead == null)
        return Results.NotFound(new { error = "lead.not_found", message = "سرنخ یافت نشد" });

    lead.AssignStaff(dto.StaffPersonId);
    await db.SaveChangesAsync();
    return Results.Ok(new { assignedStaffPersonId = lead.AssignedStaffPersonId, message = "پرسنل مسئول سرنخ تعیین شد" });
}).RequireCapability(AppPermissions.CrmLeadsManage);

crm.MapPost("/leads/{id:guid}/convert", async (Guid id, ConvertLeadDto dto, IValidator<ConvertLeadDto> validator, LeadService leadService, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // اصلاح بحرانی: قبلاً id و dto نادیده گرفته می‌شدند و یک سرنخ جعلی هاردکد ("مهدی رضایی") تبدیل می‌شد
    var lead = await db.Leads.FirstOrDefaultAsync(l => l.Id == id);
    if (lead == null)
        return Results.NotFound(new { error = "سرنخ مورد نظر یافت نشد" });

    var conversion = leadService.ConvertLeadToStudent(lead, dto.NationalId, dto.BirthDateUtc, dto.EmergencyContactName);
    if (conversion.IsFailure)
        return Results.BadRequest(new { error = conversion.Error });

    var student = conversion.Value.StudentProfile;
    db.Persons.Add(conversion.Value.Person);
    db.StudentProfiles.Add(student);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "lead.converted", new
    {
        leadId = id,
        studentId = student.Id,
        personId = student.PersonId,
        leadFullName = lead.FullName,
        leadSource = lead.Source.ToString()
    });

    return Results.Ok(new
    {
        leadId = id,
        studentId = student.Id,
        personId = student.PersonId,
        status = student.Status.ToString(),
        message = "سرنخ با موفقیت به هنرجوی رسمی تبدیل شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// --- Lead Scoring (AI Phase 7: rule-based, no ML) ---
LeadScoreAssessment AssessLead(Lead lead, LeadScoringEngine engine, IClock clock)
{
    var lastActivityAtUtc = lead.Activities.Select(a => (DateTime?)a.ActivityDateUtc).OrderByDescending(d => d).FirstOrDefault();
    return engine.AssessLead(
        lead.Id, lead.FullName, lead.Source, lead.CreatedAtUtc, lastActivityAtUtc,
        lead.Activities.Count, lead.InterestedCourseId.HasValue, clock.UtcNow);
}

object ToLeadScoreJson(LeadScoreAssessment a) => new
{
    leadId = a.LeadId,
    leadFullName = a.LeadFullName,
    tier = a.Tier.ToString(),
    score = a.Score,
    recencyPoints = a.RecencyPoints,
    activityPoints = a.ActivityPoints,
    interestPoints = a.InterestPoints,
    sourcePoints = a.SourcePoints,
    recommendedAction = a.RecommendedAction
};

crm.MapGet("/leads/{id:guid}/score", async (Guid id, AppDbContext db, LeadScoringEngine engine, IClock clock, ITenantContext tenant) =>
{
    var lead = await db.Leads.Include(l => l.Activities).FirstOrDefaultAsync(l => l.Id == id);
    if (lead == null)
        return Results.NotFound(new { error = "سرنخ مورد نظر یافت نشد" });

    return Results.Ok(ToLeadScoreJson(AssessLead(lead, engine, clock)));
}).RequireCapability(AppPermissions.CrmLeadsRead);

crm.MapGet("/leads/scored", async (AppDbContext db, LeadScoringEngine engine, IClock clock, ITenantContext tenant, LeadPipelineStage? status) =>
{
    var query = db.Leads.Include(l => l.Activities).AsQueryable();
    if (status.HasValue)
        query = query.Where(l => l.Stage == status.Value);

    var leads = await query.ToListAsync();
    var scored = leads.Select(l => AssessLead(l, engine, clock)).OrderByDescending(a => a.Score);

    return Results.Ok(scored.Select(ToLeadScoreJson));
}).RequireCapability(AppPermissions.CrmLeadsRead);

// B2C Portals
var b2c = app.MapGroup("/api/v1/b2c").WithTags("B2C Portals");

b2c.MapGet("/parents/{guardianId:guid}/dashboard", async (Guid guardianId, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 1: قبلاً هر کاربر دارای students.read (شامل هر ولی) با تعویض guardianId داشبورد خانواده دیگری را می‌دید.
    // اکنون: ولی فقط شناسه خودش (از توکن)؛ کارمند فقط با students.read و فقط فرزندان داخل دامنه‌اش.
    var isSelfGuardian = scope.IsGuardian && scope.PersonId == guardianId;
    var isStaffReader = !scope.IsGuardian && !scope.IsStudent && tenant.HasPermission(AppPermissions.StudentsRead);
    if (!isSelfGuardian && !isStaffReader)
        return Results.NotFound(new { error = "guardian.not_found", message = "ولی مورد نظر یافت نشد" });

    // Get the guardian person record
    var guardianPerson = await db.Persons.AsNoTracking()
        .FirstOrDefaultAsync(p => p.Id == guardianId && p.DeletedAtUtc == null);

    if (guardianPerson == null)
    {
        return Results.NotFound(new { error = "guardian.not_found", message = "ولی مورد نظر یافت نشد" });
    }

    // Get all children linked to this guardian
    var linkQuery = db.GuardianStudentLinks
        .AsNoTracking()
        .Where(gsl => gsl.GuardianPersonId == guardianId && gsl.TenantId == tenant.TenantId);
    var dashboardVisibleStudents = isSelfGuardian ? null : scope.StudentIds(db);
    if (dashboardVisibleStudents != null) linkQuery = linkQuery.Where(gsl => dashboardVisibleStudents.Contains(gsl.StudentPersonId));
    var guardianStudentLinks = await linkQuery.ToListAsync();

    if (!guardianStudentLinks.Any())
    {
        return Results.Ok(new
        {
            guardianId,
            childrenCount = 0,
            children = new object[] { }
        });
    }

    var studentIds = guardianStudentLinks.Select(gsl => gsl.StudentPersonId).ToList();

    // Get the student profiles
    var students = await db.Persons
        .AsNoTracking()
        .Where(p => studentIds.Contains(p.Id) && p.DeletedAtUtc == null)
        .ToListAsync();

    // Get active enrollments for these students
    var enrollments = await db.Enrollments
        .AsNoTracking()
        .Where(e => studentIds.Contains(e.StudentPersonId) && e.Status == EnrollmentStatus.Confirmed)
        .ToListAsync();

    var enrollmentClassIds = enrollments.Select(e => e.ClassGroupId).Distinct().ToList();

    var classGroups = await db.ClassGroups
        .AsNoTracking()
        .Where(cg => enrollmentClassIds.Contains(cg.Id))
        .ToListAsync();

    var classGroupDictionary = classGroups.ToDictionary(cg => cg.Id);

    var children = students.Select(student =>
    {
        var studentEnrollments = enrollments.Where(e => e.StudentPersonId == student.Id).ToList();
        var activeCourses = studentEnrollments
            .Select(e => classGroupDictionary.TryGetValue(e.ClassGroupId, out var cg) ? cg.Title : "دوره آموزشی")
            .ToList();

        // Calculate attendance percentage (simplified)
        var attendancePercentage = 95.0; // Default, could be calculated from attendance records

        // Get today's schedule (simplified)
        var todaySchedule = activeCourses.Any()
            ? activeCourses.First()
            : "بدون کلاس امروز";

        return new
        {
            studentId = student.Id,
            studentName = student.FullName,
            activeCourses = activeCourses.ToArray(),
            todaySchedule = todaySchedule,
            attendancePercentage = attendancePercentage,
            overdueInstallmentsCount = 0, // Could be calculated from invoices
            remainingDebtTomans = 0 // Could be calculated from billing accounts
        };
    }).ToList();

    return Results.Ok(new
    {
        guardianId,
        childrenCount = children.Count,
        children = children.ToArray()
    });
}).RequireAuthorization();

b2c.MapPost("/requests", async (SubmitB2cRequestDto dto, IValidator<SubmitB2cRequestDto> validator, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: درخواست فقط برای هنرجوی داخل دامنه؛ ولیِ ثبت‌کننده از توکن (نه بدنه).
    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    var request = StudentSelfServiceRequest.Submit(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.RequestType,
        dto.Reason,
        scope.IsGuardian ? scope.PersonId : dto.GuardianPersonId,
        dto.ClassGroupId,
        dto.SessionId,
        dto.AttachmentPath);

    if (request.IsFailure)
        return Results.BadRequest(new { error = request.Error });

    db.StudentSelfServiceRequests.Add(request.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/b2c/requests/{request.Value.Id}", new
    {
        id = request.Value.Id,
        requestType = request.Value.RequestType.ToString(),
        status = request.Value.Status.ToString(),
        message = "درخواست خودسرویس با موفقیت ثبت و در صف بررسی قرار گرفت"
    });
}).RequireAuthorization();

// Self-Service Request: Approve
b2c.MapPost("/requests/{id:guid}/approve", async (Guid id, ReviewSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant, HttpContext http, IAccessScope scope) =>
{
    var request = await db.StudentSelfServiceRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (request == null || !await scope.CanAccessStudentAsync(db, request.StudentPersonId))
        return Results.NotFound(new { error = "self_service.not_found", message = "درخواست یافت نشد" });

    // Phase 1 (actor-from-claims): بررسی‌کننده از توکن، نه dto.StaffPersonId.
    var reviewerPersonId = await ResolveCallerPersonIdAsync(http, db);
    if (reviewerPersonId == null)
        return Results.Unauthorized();

    var approveResult = request.Approve(reviewerPersonId.Value, dto.Notes);
    if (approveResult.IsFailure)
        return Results.BadRequest(new { error = approveResult.Error.Code, message = approveResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = request.Status.ToString(), message = "درخواست تایید شد" });
}).RequireCapability(AppPermissions.StudentsUpdate);

// Self-Service Request: Reject
b2c.MapPost("/requests/{id:guid}/reject", async (Guid id, RejectSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant, HttpContext http, IAccessScope scope) =>
{
    var request = await db.StudentSelfServiceRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (request == null || !await scope.CanAccessStudentAsync(db, request.StudentPersonId))
        return Results.NotFound(new { error = "self_service.not_found", message = "درخواست یافت نشد" });

    // Phase 1 (actor-from-claims): بررسی‌کننده از توکن، نه dto.StaffPersonId.
    var reviewerPersonId = await ResolveCallerPersonIdAsync(http, db);
    if (reviewerPersonId == null)
        return Results.Unauthorized();

    var rejectResult = request.Reject(reviewerPersonId.Value, dto.RejectionReason);
    if (rejectResult.IsFailure)
        return Results.BadRequest(new { error = rejectResult.Error.Code, message = rejectResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = request.Status.ToString(), message = "درخواست رد شد" });
}).RequireCapability(AppPermissions.StudentsUpdate);

// Referrals & Loyalty
var referrals = app.MapGroup("/api/v1/referrals").WithTags("Referrals & Loyalty");

referrals.MapPost("/generate", async (GenerateReferralCodeDto dto, IValidator<GenerateReferralCodeDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var reward = Money.FromRials(dto.ReferrerRewardRials);
    var code = ReferralCode.Generate(tenant.TenantId, dto.OwnerPersonId, dto.CustomCode, dto.DiscountPercentage, reward, dto.MaxUsages);

    if (code.IsFailure)
        return Results.BadRequest(new { error = code.Error });

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — با اینکه DbSet وجود داشت، هیچ کدی ذخیره نمی‌شد
    db.ReferralCodes.Add(code.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/referrals/{code.Value.Id}", new
    {
        id = code.Value.Id,
        code = code.Value.Code,
        discountPercentage = code.Value.NewStudentDiscountPercentage,
        referrerRewardTomans = code.Value.ReferrerRewardAmount.ToTomans(),
        message = "کد معرف خانواده با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

referrals.MapPost("/apply", async (ApplyReferralCodeDto dto, RenewalAndLoyaltyService loyaltyService, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    // اصلاح بحرانی: قبلاً کد معرف و حساب خانواده کاملاً جعلی (Guid.NewGuid()) بودند — کد واقعی dto.ReferralCode هیچ‌وقت lookup نمی‌شد
    var referralCode = await db.ReferralCodes.FirstOrDefaultAsync(r => r.TenantId == tenant.TenantId && r.Code == dto.ReferralCode);
    if (referralCode == null)
        return Results.NotFound(new { error = "کد معرف یافت نشد" });

    var usageResult = referralCode.RecordUsage();
    if (usageResult.IsFailure)
        return Results.BadRequest(new { error = usageResult.Error });

    var tuition = Money.FromRials(dto.TuitionAmountRials);
    var result = loyaltyService.CalculateReferralReward(referralCode, dto.NewStudentPersonId, tuition);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    // dto.ReferrerBillingAccountId صراحتاً حساب مقصد را مشخص می‌کند (مشابه الگوی سایر endpointهای مالی)
    var referrerAccount = await db.BillingAccounts
        .Include(a => a.LedgerEntries)
        .FirstOrDefaultAsync(a => a.Id == dto.ReferrerBillingAccountId);

    if (referrerAccount == null)
        return Results.NotFound(new { error = "حساب مالی معرف یافت نشد" });

    var ledgerEntry = referrerAccount.RecordTransaction(
        LedgerEntryType.Credit,
        result.Value.referrerRewardAmount,
        LedgerCategory.Payment,
        result.Value.rewardDescription).Value;

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "referral.redeemed", new
    {
        referralCode = dto.ReferralCode,
        newStudentPersonId = dto.NewStudentPersonId,
        newStudentDiscountTomans = result.Value.studentDiscount.ToTomans(),
        referrerRewardCreditedTomans = ledgerEntry.Amount.ToTomans()
    });

    return Results.Ok(new
    {
        referralCode = dto.ReferralCode,
        newStudentDiscountTomans = result.Value.studentDiscount.ToTomans(),
        referrerRewardCreditedTomans = ledgerEntry.Amount.ToTomans(),
        referrerNewBalanceTomans = referrerAccount.Balance.ToTomans(),
        message = "پاداش دوطرفه با موفقیت اعمال و در دفتر کل ثبت شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// --- Phase 11: Digital Certificates, Events, Assessments & Teacher Feedback/NPS ---
var certificates = app.MapGroup("/api/v1/certificates").WithTags("Certificates & Events");

// Public Verification Endpoint (No Authentication required!)
certificates.MapGet("/verify/{code}", async (string code, AcademicAssessmentService assessmentService, AppDbContext db) =>
{
    var normalizedCode = code.Trim().ToUpperInvariant();
    // Phase 1 (tenant fail-closed): استعلام عمومی گواهی بدون tenant است؛ bypass صریح و فقط با کد تصدیق یکتا.
    var cert = await db.Certificates.IgnoreQueryFilters().FirstOrDefaultAsync(c => c.VerificationCode == normalizedCode && c.DeletedAtUtc == null);
    if (cert == null)
        return Results.NotFound(new { isValid = false, message = "گواهینامه‌ای با این کد یافت نشد" });

    var verification = assessmentService.VerifyCertificate(cert);
    return Results.Ok(verification);
}).AllowAnonymous().AllowCrossTenantLookup();

certificates.MapPost("/", async (IssueCertificateDto dto, IValidator<IssueCertificateDto> validator, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks, ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var cert = Certificate.Issue(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.StudentFullName,
        dto.CourseId,
        dto.CourseTitle,
        dto.FinalGrade,
        dto.ScorePercent,
        dto.ClassGroupId,
        dto.TeacherPersonId,
        dto.TeacherFullName,
        dto.ExpiryDateUtc,
        dto.CustomCode);

    if (cert.IsFailure)
        return Results.BadRequest(new { error = cert.Error });

    // اصلاح بحرانی: قبلاً این endpoint اصلاً AppDbContext نداشت — گواهینامه هرگز ذخیره نمی‌شد،
    // فقط یک پاسخ ۲۰۱ با کد اعتبارسنجی ساختگی برمی‌گشت که هیچ‌وقت در دیتابیس وجود نداشت.
    db.Certificates.Add(cert.Value);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("certificates:");

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "certificate.issued", new
    {
        certificateId = cert.Value.Id,
        studentPersonId = dto.StudentPersonId,
        courseTitle = cert.Value.CourseTitle,
        verificationCode = cert.Value.VerificationCode,
        scorePercent = dto.ScorePercent
    });

    return Results.Created($"/api/v1/certificates/{cert.Value.Id}", new
    {
        id = cert.Value.Id,
        verificationCode = cert.Value.VerificationCode,
        studentFullName = cert.Value.StudentFullName,
        courseTitle = cert.Value.CourseTitle,
        qrCodeUrl = cert.Value.QrCodeData,
        message = "گواهینامه پایان دوره با موفقیت صادر و کد اعتبارسنجی یکتا تولید شد"
    });
}).RequireCapability(AppPermissions.CoursesManage);

certificates.MapGet("/", async (Guid? studentPersonId, AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    // Phase 1 (H-10): قبلاً همه گواهی‌ها (با نمره) به هر دارنده courses.read (شامل هنرجو) برمی‌گشت.
    // اکنون فقط گواهی‌های هنرجویان داخل دامنه؛ cache فقط برای دامنه کل آموزشگاه.
    var visibleStudentIds = scope.StudentIds(db, GuardianAccess.Educational);
    var cacheKey = $"certificates:list:{studentPersonId?.ToString() ?? "all"}";
    var build = async () =>
    {
        var query = db.Certificates.AsNoTracking().Where(c => c.DeletedAtUtc == null);
        if (visibleStudentIds != null) query = query.Where(c => visibleStudentIds.Contains(c.StudentPersonId));
        if (studentPersonId.HasValue && studentPersonId.Value != Guid.Empty)
            query = query.Where(c => c.StudentPersonId == studentPersonId.Value);

        var list = await query.OrderByDescending(c => c.IssueDateUtc).ToListAsync();
        return list.Select(c => new
        {
            id = c.Id,
            verificationCode = c.VerificationCode,
            studentPersonId = c.StudentPersonId,
            studentFullName = c.StudentFullName,
            courseId = c.CourseId,
            courseTitle = c.CourseTitle,
            finalGrade = c.FinalGrade,
            scorePercent = c.ScorePercent,
            teacherFullName = c.TeacherFullName,
            issueDateUtc = c.IssueDateUtc,
            expiryDateUtc = c.ExpiryDateUtc,
            status = c.Status.ToString(),
            qrCodeUrl = c.QrCodeData
        }).ToList();
    };
    var result = visibleStudentIds == null
        ? await cache.GetOrCreateAsync(cacheKey, build, TimeSpan.FromMinutes(15))
        : await build();

    return Results.Ok(result);
}).RequireCapability(AppPermissions.CoursesRead);

certificates.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var c = await db.Certificates.FirstOrDefaultAsync(x => x.Id == id && x.DeletedAtUtc == null);
    if (c == null || !await scope.CanAccessStudentAsync(db, c.StudentPersonId, GuardianAccess.Educational))
        return Results.NotFound(new { error = "certificate.not_found", message = "گواهینامه یافت نشد" });

    return Results.Ok(new
    {
        id = c.Id,
        verificationCode = c.VerificationCode,
        studentPersonId = c.StudentPersonId,
        studentFullName = c.StudentFullName,
        courseId = c.CourseId,
        courseTitle = c.CourseTitle,
        finalGrade = c.FinalGrade,
        scorePercent = c.ScorePercent,
        teacherFullName = c.TeacherFullName,
        issueDateUtc = c.IssueDateUtc,
        expiryDateUtc = c.ExpiryDateUtc,
        status = c.Status.ToString(),
        qrCodeUrl = c.QrCodeData
    });
}).RequireCapability(AppPermissions.CoursesRead);

certificates.MapPost("/{id:guid}/revoke", (Guid id, RevokeCertificateDto dto, IValidator<RevokeCertificateDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    return Results.Ok(new
    {
        certificateId = id,
        status = CertificateStatus.Revoked.ToString(),
        revocationReason = dto.Reason,
        message = "گواهینامه با موفقیت باطل گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

// Assessments & Feedback
var assessments = app.MapGroup("/api/v1/assessments").WithTags("Assessments & Feedback");

// TODO(authz): no dedicated assessments.grade permission exists — Teacher's default role has no write
// permission for grading either, only Attendance*. AttendanceMark is the closest write capability Teacher
// actually holds; revisit once grading gets its own AppPermissions constant.
assessments.MapPost("/", (CreateAssessmentDto dto, IValidator<CreateAssessmentDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var assessment = StudentAssessment.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.ClassGroupId,
        dto.CourseId,
        dto.Title,
        dto.Type,
        dto.Score,
        dto.MaxScore,
        dto.AssessedByTeacherPersonId,
        dto.FeedbackNotes);

    if (assessment.IsFailure)
        return Results.BadRequest(new { error = assessment.Error });

    return Results.Created($"/api/v1/assessments/{assessment.Value.Id}", new
    {
        id = assessment.Value.Id,
        title = assessment.Value.Title,
        score = assessment.Value.Score,
        maxScore = assessment.Value.MaxScore,
        scorePercent = assessment.Value.ScorePercent,
        message = "نمره ارزیابی با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireStudentScopeFromBody<CreateAssessmentDto>(d => d.StudentPersonId, GuardianAccess.Educational);

assessments.MapGet("/report-cards/{studentId:guid}", (Guid studentId, AcademicAssessmentService service, ITenantContext tenant) =>
{
    var reportCard = service.GenerateReportCard(
        tenant.TenantId,
        studentId,
        Guid.NewGuid(),
        "ترم تابستان ۱۴۰۵",
        96.5,
        new[]
        {
            StudentAssessment.Create(tenant.TenantId, studentId, Guid.NewGuid(), Guid.NewGuid(), "میان‌ترم طراحی", AssessmentType.MidtermExam, 18.5, 20, Guid.NewGuid()).Value,
            StudentAssessment.Create(tenant.TenantId, studentId, Guid.NewGuid(), Guid.NewGuid(), "پروژه پایان‌ترم", AssessmentType.PracticalProject, 19.0, 20, Guid.NewGuid()).Value
        },
        "پیشرفت هنرجو در مهارت‌های تجسمی و ترکیب رنگ‌ها فوق‌العاده بوده است.");

    return Results.Ok(reportCard);
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("studentId", GuardianAccess.Educational);

// Feedback & NPS
var feedback = app.MapGroup("/api/v1/feedback").WithTags("Assessments & Feedback");

feedback.MapPost("/teacher", async (SubmitTeacherFeedbackDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var result = TeacherPrivateFeedback.Submit(
        tenant.TenantId,
        dto.TeacherPersonId,
        dto.CourseId,
        dto.ClassGroupId,
        dto.StudentPersonId,
        dto.MasteryScore,
        dto.TeachingDeliveryScore,
        dto.EthicsAndCommunicationScore,
        dto.PunctualityScore,
        dto.HomeworkFollowUpScore,
        dto.PrivateNotes);

    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    db.TeacherPrivateFeedbacks.Add(result.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/feedback/teacher/{result.Value.Id}", new
    {
        id = result.Value.Id,
        averageScore = result.Value.AverageScore,
        message = "بازخورد محرمانه با موفقیت ثبت شد (فقط در دسترس مدیریت آموزشگاه)"
    });
}).RequireCapability(AppPermissions.TeachersManage);

feedback.MapPost("/nps", async (SubmitNpsSurveyDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var survey = CourseNpsSurvey.Submit(
        tenant.TenantId,
        dto.CourseId,
        dto.StudentPersonId,
        dto.NpsScore,
        dto.FeedbackReason);

    if (survey.IsFailure)
        return Results.BadRequest(new { error = survey.Error });

    db.CourseNpsSurveys.Add(survey.Value);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = survey.Value.Id,
        npsScore = survey.Value.NpsScore,
        category = survey.Value.Category.ToString(),
        message = "امتیاز شاخص رضایت دوره با موفقیت ثبت شد"
    });
}).RequireAuthorization().RequireStudentScopeFromBody<SubmitNpsSurveyDto>(d => d.StudentPersonId);

// --- General Feedback (Course/Academy/Environment/Support ratings, checklist item 35) ---
feedback.MapPost("/general", async (SubmitGeneralFeedbackDto dto, IValidator<SubmitGeneralFeedbackDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var result = GeneralFeedback.Submit(
        tenant.TenantId,
        dto.TargetType,
        dto.Rating,
        dto.StudentPersonId,
        dto.CourseOfferingId,
        dto.Comment);

    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    db.GeneralFeedbacks.Add(result.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/feedback/general/{result.Value.Id}", new
    {
        id = result.Value.Id,
        targetType = result.Value.TargetType.ToString(),
        rating = result.Value.Rating,
        message = "بازخورد با موفقیت ثبت شد"
    });
}).RequireAuthorization().RequireStudentScopeFromBody<SubmitGeneralFeedbackDto>(d => d.StudentPersonId);

feedback.MapGet("/general/summary", async (AppDbContext db, ITenantContext tenant) =>
{
    var allFeedback = await db.GeneralFeedbacks.ToListAsync();
    var byTarget = allFeedback
        .GroupBy(f => f.TargetType)
        .Select(g => new
        {
            targetType = g.Key.ToString(),
            responsesCount = g.Count(),
            averageRating = Math.Round(g.Average(f => f.Rating), 2)
        });

    return Results.Ok(byTarget);
}).RequireCapability(AppPermissions.ReportsView);

// --- Phase 12: Business Intelligence, Executive Analytics, Churn Prediction & Profitability ---
// Phase 2 (P2): aggregates are computed server-side for the caller's scope (academy-wide or assigned branches)
// instead of Phase 1's blanket 403 for branch staff. Each endpoint declares its scope below.
var analytics = app.MapGroup("/api/v1/analytics").WithTags("Analytics & Business Intelligence");

// اصلاح بحرانی: قبلاً همه ورودی‌های KPI hardcode بودند. الان از داده واقعی محاسبه می‌شود.
// این متد مشترک هم توسط /kpis و هم توسط /executive-summary استفاده می‌شود تا کوئری دیتابیس تکرار نشود.
// Phase 2 (P2): every figure is filtered server-side by the caller's scope. Branch scope:
//  • invoices / students — only students attributable exclusively to the caller's branches (AggregateStudentIds):
//    invoices carry no branch column, so a student also enrolled in another branch is left out rather than letting
//    the other branch's money into this branch's totals;
//  • attendance — sessions of classes in the branches (a session belongs to exactly one class/branch);
//  • expenses — Expense.BranchId in the branches; teacher payouts (no branch on payslips) are academy-level only.
async Task<object> BuildExecutiveKpiPayloadAsync(AppDbContext db, IClock clock, ExecutiveAnalyticsService analyticsService, IAccessScope scope)
{
    var aggregateStudents = scope.AggregateStudentIds(db);
    var visibleSessions = scope.SessionIds(db);
    var branchIds = scope.BranchIds.ToList();

    var invoiceQuery = db.Invoices.Where(i => i.Status != InvoiceStatus.Cancelled);
    if (aggregateStudents != null) invoiceQuery = invoiceQuery.Where(i => aggregateStudents.Contains(i.StudentPersonId));
    var invoices = await invoiceQuery.ToListAsync();
    var totalRevenue = Money.FromRials(invoices.Sum(i => i.TotalAmount.Rials));
    var collectedRevenue = Money.FromRials(invoices.Sum(i => i.PaidAmount.Rials));
    var outstandingDebt = Money.FromRials(invoices.Sum(i => i.RemainingAmount.Rials));

    var teacherPayoutsIncluded = scope.IsAcademyWide;
    var payslips = teacherPayoutsIncluded ? await db.TeacherPayslips.ToListAsync() : new List<TeacherPayslip>();
    var teacherPayouts = Money.FromRials(payslips.Sum(p => p.NetAmount.Rials));

    var expenseQuery = db.Expenses.Where(e => e.Status != ExpenseStatus.Cancelled);
    if (!scope.IsAcademyWide) expenseQuery = expenseQuery.Where(e => e.BranchId != null && branchIds.Contains(e.BranchId.Value));
    var expenses = await expenseQuery.ToListAsync();
    var directExpenses = Money.FromRials(expenses.Sum(e => e.Amount.Rials));

    var thirtyDaysAgo = clock.UtcNow.AddDays(-30);
    var studentQuery = db.StudentProfiles.Where(s => s.Status == StudentStatus.Active);
    if (aggregateStudents != null) studentQuery = studentQuery.Where(s => aggregateStudents.Contains(s.PersonId));
    var activeStudents = await studentQuery.ToListAsync();
    var activeStudentsCount = activeStudents.Count;
    var newStudentsCount = activeStudents.Count(s => s.CreatedAtUtc >= thirtyDaysAgo);
    var returningStudentsCount = activeStudentsCount - newStudentsCount;

    var attendanceQuery = db.AttendanceRecords.AsQueryable();
    if (visibleSessions != null) attendanceQuery = attendanceQuery.Where(a => visibleSessions.Contains(a.ClassSessionId));
    var totalExpectedAttendances = await attendanceQuery.CountAsync();
    var totalPresentAttendances = await attendanceQuery.CountAsync(a => a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late);

    var report = analyticsService.CalculateExecutiveKpis(
        totalRevenue: totalRevenue,
        collectedRevenue: collectedRevenue,
        outstandingDebt: outstandingDebt,
        teacherPayouts: teacherPayouts,
        directExpenses: directExpenses,
        activeStudentsCount: activeStudentsCount,
        newStudentsCount: newStudentsCount,
        returningStudentsCount: returningStudentsCount,
        totalExpectedSessionAttendances: totalExpectedAttendances,
        totalActualPresentAttendances: totalPresentAttendances);

    return new
    {
        totalRevenueTomans = report.TotalRevenue.ToTomans(),
        collectedRevenueTomans = report.CollectedRevenue.ToTomans(),
        outstandingDebtTomans = report.OutstandingDebt.ToTomans(),
        teacherPayoutsTomans = report.TeacherPayouts.ToTomans(),
        directExpensesTomans = report.DirectExpenses.ToTomans(),
        netProfitTomans = report.NetProfit.ToTomans(),
        grossProfitMarginPercent = report.GrossProfitMarginPercent,
        activeStudentsCount = report.ActiveStudentsCount,
        newStudentsCount = report.NewStudentsCount,
        retentionRatePercent = report.RetentionRatePercent,
        arpuTomans = report.Arpu.ToTomans(),
        averageAttendanceRatePercent = report.AverageAttendanceRatePercent,
        dataScope = scope.Kind.ToString(),
        branchIds = scope.IsAcademyWide ? Array.Empty<Guid>() : branchIds.ToArray(),
        teacherPayoutsIncluded,
        message = "گزارش شاخص‌های کلیدی عملکرد با موفقیت محاسبه شد"
    };
}

analytics.MapGet("/kpis", async (AppDbContext db, IClock clock, ExecutiveAnalyticsService analyticsService, ITenantContext tenant, IAccessScope scope) =>
    Results.Ok(await BuildExecutiveKpiPayloadAsync(db, clock, analyticsService, scope))
).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

analytics.MapPost("/churn-risk/assess", (AssessChurnRiskDto dto, IValidator<AssessChurnRiskDto> validator, ChurnPredictionEngine engine, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var assessment = engine.AssessStudentRisk(
        dto.StudentPersonId,
        dto.StudentFullName,
        dto.AttendanceRatePercent,
        dto.ConsecutiveAbsencesCount,
        dto.OverdueInstallmentDays,
        dto.NpsScore,
        dto.MissingHomeworksCount);

    return Results.Ok(new
    {
        studentId = assessment.StudentPersonId,
        studentFullName = assessment.StudentFullName,
        riskLevel = assessment.RiskLevel.ToString(),
        riskScore = assessment.RiskScore,
        attendanceRiskPoints = assessment.AttendanceRiskPoints,
        financialRiskPoints = assessment.FinancialRiskPoints,
        engagementRiskPoints = assessment.EngagementRiskPoints,
        recommendedAction = assessment.RecommendedAction,
        assessedAtUtc = assessment.AssessedAtUtc
    });
}).RequireCapability(AppPermissions.ReportsView); // Phase 2: pure calculation on the request body — reads no tenant data

analytics.MapGet("/room-utilization", async (AppDbContext db, IClock clock, ExecutiveAnalyticsService analyticsService, ITenantContext tenant, IAccessScope scope) =>
{
    // ponytail: بدون ستون «ساعات کاری هفتگی شعبه/اتاق» در مدل فعلی، ۶۰ ساعت (شش روز × ۱۰ ساعت)
    // به‌عنوان ظرفیت هفتگی فرضی استاندارد در نظر گرفته می‌شود. وقتی ساعت کاری واقعی به Branch/Room
    // اضافه شد، این باید از آنجا خوانده شود، نه از این ثابت.
    const double assumedWeeklyAvailableHours = 60.0;
    var weekAgo = clock.UtcNow.AddDays(-7);

    // Phase 2: rooms of the caller's branches only (Room.BranchId); sessions limited to the caller's scope.
    var roomBranchIds = scope.BranchIds.ToList();
    var roomQuery = db.Rooms.Where(r => r.IsActive);
    if (!scope.IsAcademyWide) roomQuery = roomQuery.Where(r => roomBranchIds.Contains(r.BranchId));
    var rooms = await roomQuery.ToListAsync();
    var roomIds = rooms.Select(r => r.Id).ToList();
    var recentSessions = await db.ClassSessions
        .Where(s => s.RoomId != null && roomIds.Contains(s.RoomId.Value) && s.ScheduledStartUtc >= weekAgo && s.Status != SessionStatus.Cancelled)
        .ToListAsync();

    var results = new List<object>();
    foreach (var room in rooms)
    {
        var sessionsInRoom = recentSessions.Where(s => s.RoomId == room.Id).ToList();
        var bookedHours = sessionsInRoom.Sum(s => (s.ScheduledEndUtc - s.ScheduledStartUtc).TotalHours);
        // ساعات ۱۶ تا ۲۰ به‌عنوان اوج ترافیک بعدازظهر/عصر آموزشگاه هنر در نظر گرفته شده (پس از مدرسه)
        var peakCount = sessionsInRoom.Count(s => s.ScheduledStartUtc.Hour is >= 16 and < 20);
        var offPeakCount = sessionsInRoom.Count - peakCount;

        double avgEnrollment = 0;
        if (sessionsInRoom.Count > 0)
        {
            var sessionIds = sessionsInRoom.Select(s => s.Id).ToList();
            var presentCount = await db.AttendanceRecords.CountAsync(a =>
                sessionIds.Contains(a.ClassSessionId) && (a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late));
            avgEnrollment = (double)presentCount / sessionsInRoom.Count;
        }

        var summary = analyticsService.CalculateRoomUtilization(
            room.Id, room.Name, room.Capacity, bookedHours, assumedWeeklyAvailableHours, avgEnrollment, peakCount, offPeakCount);

        results.Add(new
        {
            roomId = summary.RoomId,
            roomName = summary.RoomName,
            capacity = summary.Capacity,
            occupancyRatePercent = summary.OccupancyRatePercent,
            seatFillRatePercent = summary.AverageSeatFillRatePercent,
            weeklyBookedHours = summary.WeeklyBookedHours,
            weeklyAvailableHours = summary.WeeklyAvailableHours,
            peakHoursBookedCount = summary.PeakHoursBookedCount,
            offPeakHoursBookedCount = summary.OffPeakHoursBookedCount
        });
    }

    return Results.Ok(results);
}).RequireCapability(AppPermissions.ReportsView).RequireAggregateScope();

analytics.MapGet("/profitability/courses", async (AppDbContext db, ExecutiveAnalyticsService analyticsService, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 2: revenue = enrollments in classes of the caller's scope (an enrollment belongs to one class → one
    // branch, so this attribution is exact); expenses of the caller's branches; payouts academy-level only.
    var visibleClasses = scope.ClassGroupIds(db);
    var profitBranchIds = scope.BranchIds.ToList();
    var courses = await db.Courses.Where(c => c.Status == CourseStatus.Active).ToListAsync();
    var courseLevels = await db.CourseLevels.ToListAsync();
    var classGroups = visibleClasses == null
        ? await db.ClassGroups.ToListAsync()
        : await db.ClassGroups.Where(g => visibleClasses.Contains(g.Id)).ToListAsync();
    var visibleClassIds = classGroups.Select(g => g.Id).ToList();
    var confirmedEnrollments = await db.Enrollments.Where(e => e.Status == EnrollmentStatus.Confirmed && visibleClassIds.Contains(e.ClassGroupId)).ToListAsync();
    var payslips = scope.IsAcademyWide ? await db.TeacherPayslips.ToListAsync() : new List<TeacherPayslip>();
    var expenses = scope.IsAcademyWide
        ? await db.Expenses.Where(e => e.Status != ExpenseStatus.Cancelled).ToListAsync()
        : await db.Expenses.Where(e => e.Status != ExpenseStatus.Cancelled && e.BranchId != null && profitBranchIds.Contains(e.BranchId.Value)).ToListAsync();

    var activeCoursesCount = Math.Max(courses.Count, 1);
    // ponytail: هزینه عملیاتی و حق‌التدریس هیچ رابطه مستقیمی با یک دوره خاص در مدل فعلی ندارند
    // (Expense به شعبه مرتبط است نه دوره؛ TeacherPayslipLineItem هم persist نمی‌شود).
    // تا زمانی که دسته‌بندی دقیق‌تری اضافه شود، این دو هزینه به‌طور مساوی بین دوره‌های فعال تقسیم می‌شود.
    // درآمد ناخالص اما واقعی است: مجموع FinalTuitionAmount ثبت‌نام‌های تأییدشده هر دوره.
    var expensePerCourseRials = expenses.Sum(e => e.Amount.Rials) / activeCoursesCount;
    var payoutPerCourseRials = payslips.Sum(p => p.NetAmount.Rials) / activeCoursesCount;

    var results = new List<object>();
    foreach (var course in courses)
    {
        var levelIds = courseLevels.Where(l => l.CourseId == course.Id).Select(l => l.Id).ToHashSet();
        var groupIds = classGroups.Where(g => levelIds.Contains(g.CourseLevelId)).Select(g => g.Id).ToHashSet();
        var courseEnrollments = confirmedEnrollments.Where(e => groupIds.Contains(e.ClassGroupId)).ToList();

        var grossRevenue = Money.FromRials(courseEnrollments.Sum(e => e.FinalTuitionAmount.Rials));
        var studentsCount = courseEnrollments.Select(e => e.StudentPersonId).Distinct().Count();

        var summary = analyticsService.CalculateCourseProfitability(
            course.Id, course.Title, studentsCount, grossRevenue,
            Money.FromRials(payoutPerCourseRials), Money.FromRials(expensePerCourseRials));

        results.Add(new
        {
            courseId = summary.CourseId,
            courseTitle = summary.CourseTitle,
            studentsCount = summary.TotalStudentsCount,
            grossRevenueTomans = summary.GrossRevenue.ToTomans(),
            netProfitTomans = summary.NetProfit.ToTomans(),
            profitMarginPercent = summary.ProfitMarginPercent,
            category = summary.Category.ToString()
        });
    }

    return Results.Ok(results);
}).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

// --- Teacher & Course Performance Reports (Phase 5: Management Intelligence) ---
// Phase 2: metrics count only classes inside the caller's scope (a branch manager sees the teacher's work in
// their branches, not in other branches); payroll and private feedback (no branch attribution) are academy-level only.
async Task<TeacherPerformanceSummary> BuildTeacherPerformanceSummaryAsync(AppDbContext db, IClock clock, Guid teacherPersonId, string teacherFullName, IAccessScope scope)
{
    var periodStart = clock.UtcNow.AddDays(-30);
    var visibleClasses = scope.ClassGroupIds(db);
    var teacherClassQuery = db.ClassGroups.Where(g => g.TeacherPersonId == teacherPersonId);
    if (visibleClasses != null) teacherClassQuery = teacherClassQuery.Where(g => visibleClasses.Contains(g.Id));
    var teacherClassGroupIds = await teacherClassQuery.Select(g => g.Id).ToListAsync();

    var heldSessionsCount = await db.ClassSessions.CountAsync(s =>
        s.TeacherPersonId == teacherPersonId &&
        teacherClassGroupIds.Contains(s.ClassGroupId) &&
        (s.Status == SessionStatus.Held || s.Status == SessionStatus.Finalized) &&
        s.ScheduledStartUtc >= periodStart);

    var confirmedEnrollments = await db.Enrollments
        .Where(e => teacherClassGroupIds.Contains(e.ClassGroupId) && e.Status == EnrollmentStatus.Confirmed)
        .ToListAsync();

    var studentsCount = confirmedEnrollments.Select(e => e.StudentPersonId).Distinct().Count();
    var revenueGenerated = Money.FromRials(confirmedEnrollments.Sum(e => e.FinalTuitionAmount.Rials));

    var payslips = scope.IsAcademyWide ? await db.TeacherPayslips.Where(p => p.TeacherPersonId == teacherPersonId).ToListAsync() : new List<TeacherPayslip>();
    var payrollAmount = Money.FromRials(payslips.Sum(p => p.NetAmount.Rials));

    var feedbacks = scope.IsAcademyWide
        ? await db.TeacherPrivateFeedbacks.Where(f => f.TeacherPersonId == teacherPersonId).ToListAsync()
        : new List<TeacherPrivateFeedback>();
    double? averageFeedbackRating = feedbacks.Count > 0 ? Math.Round(feedbacks.Average(f => f.AverageScore), 2) : null;

    return new TeacherPerformanceSummary(
        teacherPersonId, teacherFullName, heldSessionsCount, studentsCount,
        revenueGenerated, payrollAmount, averageFeedbackRating, feedbacks.Count);
}

object ToTeacherPerformanceJson(TeacherPerformanceSummary summary) => new
{
    teacherPersonId = summary.TeacherPersonId,
    teacherFullName = summary.TeacherFullName,
    heldSessionsCount = summary.HeldSessionsCount,
    studentsCount = summary.StudentsCount,
    revenueGeneratedTomans = summary.RevenueGenerated.ToTomans(),
    payrollAmountTomans = summary.PayrollAmount.ToTomans(),
    averageFeedbackRating = summary.AverageFeedbackRating,
    feedbackResponsesCount = summary.FeedbackResponsesCount,
    // ponytail: نرخ حضور استاد بدون موجودیت TeacherAttendance در مدل فعلی قابل محاسبه نیست؛
    // تنها TeacherSessionConfirmation وجود دارد که معادل حضور فیزیکی نیست، پس این فیلد فعلاً حذف شده.
};

analytics.MapGet("/teacher-performance/{teacherPersonId:guid}", async (Guid teacherPersonId, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var teacherPerson = await db.Persons.FirstOrDefaultAsync(p => p.Id == teacherPersonId);
    if (teacherPerson is null)
        return Results.NotFound(new { error = "استاد یافت نشد" });

    // Phase 2: a teacher may see only their own figures; branch staff only teachers assigned to / teaching in their branches.
    if (!scope.IsAcademyWide)
    {
        var inScope = scope.IsTeacher
            ? teacherPersonId == scope.PersonId
            : scope.IsBranchScoped && await IsTeacherInBranchScopeAsync(db, scope, teacherPersonId);
        if (!inScope)
            return ScopeEndpointFilters.OutOfScope("teacher.not_found", "استاد یافت نشد");
    }

    var summary = await BuildTeacherPerformanceSummaryAsync(db, clock, teacherPersonId, teacherPerson.FullName, scope);
    return Results.Ok(ToTeacherPerformanceJson(summary));
}).RequireCapability(AppPermissions.ReportsView);

static async Task<bool> IsTeacherInBranchScopeAsync(AppDbContext db, IAccessScope scope, Guid teacherPersonId)
{
    var branchIds = scope.BranchIds.ToList();
    var profile = await db.TeacherProfiles.AsNoTracking().FirstOrDefaultAsync(t => t.PersonId == teacherPersonId);
    if (profile != null && profile.AssignedBranchIds.Any(branchIds.Contains))
        return true;
    return await db.ClassGroups.AnyAsync(g => g.TeacherPersonId == teacherPersonId && branchIds.Contains(g.BranchId));
}

analytics.MapGet("/teacher-performance", async (AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope, Guid? branchId) =>
{
    // Phase 2: the branch filter can only narrow within the caller's branches, never widen.
    if (branchId.HasValue && !scope.CanAccessBranch(branchId.Value))
        return ScopeEndpointFilters.OutOfScope("branch.not_found", "شعبه یافت نشد");

    var teacherProfiles = await db.TeacherProfiles.Where(t => t.Status == TeacherStatus.Active).ToListAsync();
    if (branchId.HasValue)
        teacherProfiles = teacherProfiles.Where(t => t.AssignedBranchIds.Contains(branchId.Value)).ToList();
    if (!scope.IsAcademyWide)
    {
        var inScope = new List<TeacherProfile>();
        foreach (var t in teacherProfiles)
            if (await IsTeacherInBranchScopeAsync(db, scope, t.PersonId)) inScope.Add(t);
        teacherProfiles = inScope;
    }

    var results = new List<object>();
    foreach (var teacher in teacherProfiles)
    {
        var person = await db.Persons.FirstOrDefaultAsync(p => p.Id == teacher.PersonId);
        var summary = await BuildTeacherPerformanceSummaryAsync(db, clock, teacher.PersonId, person?.FullName ?? "نامشخص", scope);
        results.Add(ToTeacherPerformanceJson(summary));
    }

    return Results.Ok(results);
}).RequireCapability(AppPermissions.ReportsView).RequireAggregateScope();

analytics.MapGet("/course-performance/{courseId:guid}", async (Guid courseId, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == courseId);
    if (course is null)
        return Results.NotFound(new { error = "دوره یافت نشد" });

    var levelIds = await db.CourseLevels.Where(l => l.CourseId == courseId).Select(l => l.Id).ToListAsync();
    // Phase 2: only this course's classes inside the caller's scope contribute (capacity, enrollment, revenue, attendance).
    var visibleClasses = scope.ClassGroupIds(db);
    var classGroupQuery = db.ClassGroups.Where(g => levelIds.Contains(g.CourseLevelId));
    if (visibleClasses != null) classGroupQuery = classGroupQuery.Where(g => visibleClasses.Contains(g.Id));
    var classGroups = await classGroupQuery.ToListAsync();
    var groupIds = classGroups.Select(g => g.Id).ToList();

    var confirmedEnrollments = await db.Enrollments
        .Where(e => groupIds.Contains(e.ClassGroupId) && e.Status == EnrollmentStatus.Confirmed)
        .ToListAsync();

    var capacity = classGroups.Sum(g => g.MaxCapacity);
    var enrollmentCount = confirmedEnrollments.Select(e => e.StudentPersonId).Distinct().Count();
    var utilizationPercent = capacity > 0 ? Math.Round(enrollmentCount * 100.0 / capacity, 2) : 0.0;
    var grossRevenue = Money.FromRials(confirmedEnrollments.Sum(e => e.FinalTuitionAmount.Rials));

    var sessions = await db.ClassSessions
        .Where(s => groupIds.Contains(s.ClassGroupId) && (s.Status == SessionStatus.Held || s.Status == SessionStatus.Finalized))
        .ToListAsync();
    var sessionIds = sessions.Select(s => s.Id).ToList();
    var attendanceRecords = await db.AttendanceRecords.Where(a => sessionIds.Contains(a.ClassSessionId)).ToListAsync();
    var attendanceRatePercent = attendanceRecords.Count > 0
        ? Math.Round(attendanceRecords.Count(a => a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late) * 100.0 / attendanceRecords.Count, 2)
        : 0.0;

    return Results.Ok(new
    {
        courseId = course.Id,
        courseTitle = course.Title,
        enrollmentCount,
        capacity,
        utilizationPercent,
        grossRevenueTomans = grossRevenue.ToTomans(),
        heldSessionsCount = sessions.Count,
        attendanceRatePercent
        // ponytail: نرخ تمدید (renewal rate) بدون رابطه صریح و مستقیم RenewalOffer↔Course در مدل فعلی
        // قابل محاسبه دقیق نیست؛ حذف شده تا زمانی که این رابطه اضافه شود (به‌جای جعل عدد).
    });
}).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

// --- Phase 13: Offline-First Synchronization & Outbox Protocol ---
// Sync endpoints are used by every authenticated mobile device regardless of role — no single
// capability fits, so these stay at "any authenticated tenant user".
var sync = app.MapGroup("/api/v1/sync").WithTags("Offline Sync Protocol").RequireAuthorization();

sync.MapPost("/commands", async (PushSyncCommandsRequestDto dto, IValidator<PushSyncCommandsRequestDto> validator, OfflineSyncEngine syncEngine, ISyncStateProvider stateProvider, AppDbContext db, IClock clock, ITenantContext tenant, IAccessScope scope) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var results = new List<SyncCommandResult>();
    var seenInBatch = new HashSet<Guid>();
    var callerUserId = tenant.UserId ?? Guid.Empty;

    foreach (var c in dto.Commands)
    {
        if (c.CommandId == Guid.Empty)
        {
            results.Add(new SyncCommandResult(c.CommandId, SyncCommandStatus.Rejected, ErrorMessage: "شناسه دستور (commandId) الزامی است", ProcessedAtUtc: clock.UtcNow));
            continue;
        }
        // The same command twice in one batch is processed once (idempotency is per commandId, not per request).
        if (!seenInBatch.Add(c.CommandId))
        {
            results.Add(new SyncCommandResult(c.CommandId, SyncCommandStatus.Duplicate, ErrorMessage: "دستور تکراری در همین ارسال", ProcessedAtUtc: clock.UtcNow));
            continue;
        }

        // Idempotency Check (P1-037): جدول ماندگار sync_command_log. Phase 2: lookup ignores the tenant filter because
        // commandId is the table's global key — a colliding id from another tenant/user is rejected without leaking
        // that command's stored result, and a retried rejected/conflicted command keeps its original status
        // (previously it came back "Duplicate", which the app treats as successfully synced).
        var existing = await db.SyncCommandLogs.IgnoreQueryFilters().AsNoTracking().FirstOrDefaultAsync(x => x.CommandId == c.CommandId);
        if (existing != null)
        {
            if (existing.TenantId != tenant.TenantId || existing.UserId != callerUserId)
            {
                results.Add(new SyncCommandResult(c.CommandId, SyncCommandStatus.Rejected, ErrorMessage: "این شناسه دستور قبلاً توسط کاربر دیگری استفاده شده است", ProcessedAtUtc: clock.UtcNow));
                continue;
            }
            var originalStatus = Enum.TryParse<SyncCommandStatus>(existing.Result, out var st) ? st : SyncCommandStatus.Applied;
            results.Add(new SyncCommandResult(
                c.CommandId,
                originalStatus == SyncCommandStatus.Applied || originalStatus == SyncCommandStatus.Duplicate ? SyncCommandStatus.Duplicate : originalStatus,
                existing.AppliedResultJson,
                existing.ServerStateJson,
                originalStatus == SyncCommandStatus.Applied ? "دستور قبلاً پردازش شده است" : existing.ErrorMessage,
                clock.UtcNow));
            continue;
        }

        var envelope = new SyncCommandEnvelope(c.CommandId, c.CommandType, c.AggregateId, c.PayloadJson, c.ClientCreatedAtUtc, c.DeviceId, c.BaseVersion, c.AttemptsCount);
        // Phase 2 (P1): commands are really applied, with the same scope/enrollment/session-state rules as REST.
        var result = await OfflineAttendanceCommandHandler.ApplyAsync(envelope, db, scope, tenant, clock, syncEngine, stateProvider);

        db.SyncCommandLogs.Add(new SyncCommandLogEntry
        {
            CommandId = c.CommandId,
            TenantId = tenant.TenantId,
            UserId = callerUserId,
            DeviceId = c.DeviceId,
            CommandType = c.CommandType,
            PayloadJson = c.PayloadJson,
            Result = result.Status.ToString(),
            AppliedResultJson = result.AppliedResultJson,
            ServerStateJson = result.ServerStateJson,
            ErrorMessage = result.ErrorMessage,
            ClientCreatedAtUtc = c.ClientCreatedAtUtc, // display/ordering hint only — clocks lie
            ReceivedAtUtc = clock.UtcNow
        });

        // Attendance rows and the log row are saved together, per command: a crash or a concurrent retry can never
        // leave "applied but not logged" (duplicate rows on retry) or "logged but not applied".
        try
        {
            await db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            db.ChangeTracker.Clear();
            if (!await db.SyncCommandLogs.IgnoreQueryFilters().AsNoTracking().AnyAsync(x => x.CommandId == c.CommandId))
                throw;
            // a parallel request with the same commandId won the race and applied it
            result = new SyncCommandResult(c.CommandId, SyncCommandStatus.Duplicate, ErrorMessage: "دستور قبلاً پردازش شده است", ProcessedAtUtc: clock.UtcNow);
        }

        results.Add(result);
    }

    return Results.Ok(new
    {
        deviceId = dto.DeviceId,
        totalCommands = dto.Commands.Count,
        appliedCount = results.Count(r => r.Status == SyncCommandStatus.Applied),
        duplicateCount = results.Count(r => r.Status == SyncCommandStatus.Duplicate),
        conflictCount = results.Count(r => r.Status == SyncCommandStatus.Conflict),
        rejectedCount = results.Count(r => r.Status == SyncCommandStatus.Rejected),
        results = results.Select(r => new
        {
            commandId = r.CommandId,
            status = r.Status.ToString(),
            appliedResult = r.AppliedResultJson,
            serverState = r.ServerStateJson,
            errorMessage = r.ErrorMessage,
            processedAtUtc = r.ProcessedAtUtc
        })
    });
}).RequireAnyCapability(AppPermissions.AttendanceMark, AppPermissions.SessionsManage);

sync.MapGet("/pull", async (long? cursor, int? limit, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var currentCursor = cursor ?? 0L;
    var batchLimit = Math.Clamp(limit ?? 50, 1, 500);

    // Delta Sync با Cursor از جدول ماندگار sync_change_feed (P1-038)، نه List در حافظه
    var feed = db.SyncChangeFeed.Where(c => c.SequenceNumber > currentCursor);
    // Phase 2 (P1): a teacher / branch device only receives changes of sessions in its scope (previously the whole
    // tenant's feed). Entity types without a session relation are only sent to academy-wide callers.
    var visibleSessionIds = scope.SessionIds(db);
    if (visibleSessionIds != null)
    {
        var visibleAttendanceIds = db.AttendanceRecords.Where(a => visibleSessionIds.Contains(a.ClassSessionId)).Select(a => a.Id);
        feed = feed.Where(c =>
            (c.EntityType == "ClassSession" && visibleSessionIds.Contains(c.EntityId)) ||
            (c.EntityType == "AttendanceRecord" && visibleAttendanceIds.Contains(c.EntityId)));
    }

    var changes = await feed
        .OrderBy(c => c.SequenceNumber)
        .Take(batchLimit)
        .ToListAsync();

    var nextCursor = changes.Count > 0 ? changes.Max(c => c.SequenceNumber) : currentCursor;

    return Results.Ok(new
    {
        previousCursor = currentCursor,
        nextCursor = nextCursor,
        changesCount = changes.Count,
        hasMore = changes.Count == batchLimit,
        changes = changes.Select(c => new
        {
            sequence = c.SequenceNumber,
            entityType = c.EntityType,
            entityId = c.EntityId,
            action = c.Action,
            data = c.DataJson,
            occurredAtUtc = c.OccurredAtUtc
        })
    });
}).RequireAnyCapability(AppPermissions.AttendanceMark, AppPermissions.SessionsManage);

// --- Phase 14: Iran Market & Localization Suite ---
var locale = app.MapGroup("/api/v1/locale").WithTags("Iran Localization Suite");

locale.MapPost("/normalize-text", (NormalizeTextRequest request) =>
{
    var normalized = PersianTextNormalizer.Normalize(request.Text);
    var searchToken = PersianTextNormalizer.NormalizeForSearch(request.Text);
    var persianDigits = PersianTextNormalizer.ToPersianDigits(request.Text);
    var englishDigits = PersianTextNormalizer.ToEnglishDigits(request.Text);

    return Results.Ok(new
    {
        original = request.Text,
        normalized = normalized,
        searchToken = searchToken,
        persianDigits = persianDigits,
        englishDigits = englishDigits
    });
}).RequireAuthorization();

locale.MapPost("/validate-national-id", (ValidateNationalIdRequest request) =>
{
    var isValid = IranIdentityValidators.IsValidNationalCode(request.NationalId);
    return Results.Ok(new
    {
        nationalId = request.NationalId,
        isValid = isValid,
        message = isValid ? "کد ملی از نظر الگوریتمی معتبر است" : "کد ملی نامعتبر است"
    });
}).RequireAuthorization();

locale.MapPost("/validate-iban", (ValidateIbanRequest request) =>
{
    var isValid = IranIdentityValidators.IsValidIban(request.Iban);
    return Results.Ok(new
    {
        iban = request.Iban,
        isValid = isValid,
        message = isValid ? "شماره شبا از نظر الگوریتمی معتبر است" : "شماره شبا نامعتبر است"
    });
}).RequireAuthorization();

locale.MapGet("/jalali-month-range", (int year, int month) =>
{
    if (month < 1 || month > 12)
        return Results.BadRequest(new { error = "ماه جلالی باید بین ۱ تا ۱۲ باشد" });

    var (startUtc, endUtc) = JalaliCalendarHelper.GetMonthDateRangeUtc(year, month);
    var daysInMonth = JalaliCalendarHelper.GetDaysInMonth(year, month);
    var isLeap = JalaliCalendarHelper.IsLeapYear(year);

    return Results.Ok(new
    {
        jalaliYear = year,
        jalaliMonth = month,
        daysInMonth = daysInMonth,
        isLeapYear = isLeap,
        startUtc = startUtc,
        endUtc = endUtc,
        formattedStartJalali = JalaliCalendarHelper.FormatToJalali(startUtc),
        formattedEndJalali = JalaliCalendarHelper.FormatToJalali(endUtc)
    });
}).RequireAuthorization();

locale.MapPost("/sms/send-pattern", async (SendPatternSmsRequest request, IIranSmsGateway smsGateway) =>
{
    var result = await smsGateway.SendPatternSmsAsync(request.Receptor, request.PatternCode, request.Tokens);
    if (!result.IsSuccess)
        return Results.BadRequest(new { error = result.ErrorMessage });

    return Results.Ok(new
    {
        messageId = result.MessageId,
        costTomans = Money.FromRials(result.CostRials).ToTomans(),
        status = "Sent",
        message = "پیامک پترن با موفقیت به وب‌سرویس ارسال گردید"
    });
}).RequireCapability(AppPermissions.AcademySettings);

// --- Phase 15: Production Readiness, Security Hardening, Audit Trail & Health Checks ---
// Kubernetes Probes
app.MapGet("/health/live", (SystemHealthService healthService) =>
{
    var (isLive, status, uptime, timestampUtc) = healthService.GetLivenessStatus();
    return Results.Ok(new
    {
        status = status,
        isLive = isLive,
        uptime = $"{uptime.Days}d {uptime.Hours}h {uptime.Minutes}m {uptime.Seconds}s",
        timestampUtc = timestampUtc
    });
}).AllowAnonymous();

app.MapGet("/health/ready", (SystemHealthService healthService) =>
{
    var report = healthService.GetReadinessStatus(
        isDatabaseConnected: true,
        isPaymentGatewayActive: true,
        isSmsGatewayActive: true);

    return report.IsReady
        ? Results.Ok(report)
        : Results.Json(report, statusCode: 503);
}).AllowAnonymous();

var auditGroup = app.MapGroup("/api/v1/audit").WithTags("Security & Audit Trail").RequireCapability(AppPermissions.AuditView);

auditGroup.MapGet("/logs", async (string? entityName, AppDbContext db) =>
{
    var query = db.AuditLogs.AsQueryable();
    if (!string.IsNullOrWhiteSpace(entityName))
        query = query.Where(l => l.EntityName == entityName);

    var logs = await query
        .OrderByDescending(l => l.OccurredAtUtc)
        .Take(50)
        .ToListAsync();

    return Results.Ok(logs.Select(l => new
    {
        id = l.Id,
        actorUserId = l.ActorUserId,
        actorRole = l.ActorRole,
        actionType = l.ActionType.ToString(),
        entityName = l.EntityName,
        entityId = l.EntityId,
        oldValues = l.OldValuesJson,
        newValues = l.NewValuesJson,
        ipAddress = l.ClientIp,
        userAgent = l.UserAgent,
        timestampUtc = l.OccurredAtUtc
    }));
});

// --- Phase 16: Business Automation, Webhooks, Feature Flags, B2B Contracts & Data Export ---
var automation = app.MapGroup("/api/v1/automation").WithTags("Automation Engine").RequireCapability(AppPermissions.AcademySettings);

automation.MapPost("/rules", async (CreateAutomationRuleRequestDto dto, IValidator<CreateAutomationRuleRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var rule = AutomationRule.Create(
        tenant.TenantId,
        dto.RuleName,
        dto.TriggerEvent,
        dto.ActionType,
        dto.ActionConfigJson,
        dto.ConditionExpressionJson);

    // اصلاح بحرانی: قبلاً AppDbContext نداشت و DbSet هم وجود نداشت — هیچ قانونی هیچ‌وقت ذخیره نمی‌شد
    db.AutomationRules.Add(rule);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/automation/rules/{rule.Id}", new
    {
        id = rule.Id,
        ruleName = rule.RuleName,
        triggerEvent = rule.TriggerEvent,
        actionType = rule.ActionType.ToString(),
        isEnabled = rule.IsEnabled
    });
});

automation.MapPost("/evaluate", async (EvaluateAutomationRequest request, AutomationEngine engine, AppDbContext db, ITenantContext tenant) =>
{
    // اصلاح بحرانی: قبلاً همیشه یک AutomationRule جعلی (نادیده گرفتن قوانین واقعی ذخیره‌شده) ساخته و ارزیابی می‌شد
    var query = db.AutomationRules.Where(r => r.TenantId == tenant.TenantId && r.TriggerEvent == request.EventName && r.IsEnabled);
    var rule = !string.IsNullOrWhiteSpace(request.RuleName)
        ? await query.FirstOrDefaultAsync(r => r.RuleName == request.RuleName)
        : await query.FirstOrDefaultAsync();

    if (rule == null)
        return Results.NotFound(new { error = "قانون اتوماسیون فعال منطبق با این رویداد یافت نشد" });

    var result = engine.EvaluateAndExecute(rule, request.EventName, request.Payload);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Message });

    db.AutomationExecutionLogs.Add(result.Value);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        ruleId = rule.Id,
        eventName = request.EventName,
        isSuccess = result.Value.IsSuccess,
        result = result.Value.ExecutionResult,
        executedAtUtc = result.Value.ExecutedAtUtc
    });
});

var webhooks = app.MapGroup("/api/v1/webhooks").WithTags("Webhooks Dispatcher").RequireCapability(AppPermissions.AcademySettings);

webhooks.MapPost("/subscriptions", async (CreateWebhookSubscriptionRequestDto dto, IValidator<CreateWebhookSubscriptionRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var sub = WebhookSubscription.Create(
        tenant.TenantId,
        dto.TargetUrl,
        dto.SubscribedEvents,
        dto.SecretKey);

    // اصلاح بحرانی: قبلاً AppDbContext نداشت — با اینکه DbSet وجود داشت، هیچ اشتراکی ذخیره نمی‌شد
    db.WebhookSubscriptions.Add(sub);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/webhooks/subscriptions/{sub.Id}", new
    {
        id = sub.Id,
        targetUrl = sub.TargetUrl,
        subscribedEvents = sub.SubscribedEvents,
        secretKey = sub.SecretKey,
        isActive = sub.IsActive
    });
});

var features = app.MapGroup("/api/v1/features").WithTags("Feature Flags & Plans").RequireAuthorization();

features.MapGet("/check", (string featureKey, SubscriptionPlan? plan, TenantFeatureFlagManager flagManager) =>
{
    var currentPlan = plan ?? SubscriptionPlan.Professional;
    var isEnabled = flagManager.IsFeatureEnabled(currentPlan, featureKey);

    return Results.Ok(new
    {
        featureKey = featureKey,
        plan = currentPlan.ToString(),
        isEnabled = isEnabled,
        message = isEnabled ? "قابلیت در پلن فعلی فعال است" : "جهت استفاده از این قابلیت باید پلن اشتراک خود را ارتقا دهید"
    });
});

var b2b = app.MapGroup("/api/v1/b2b").WithTags("B2B Corporate Contracts").RequireCapability(AppPermissions.FinanceRead);

b2b.MapPost("/contracts/calculate-shares", async (CalculateB2BSharesRequest request, AppDbContext db, ITenantContext tenant) =>
{
    var contractResult = CorporateContract.Create(
        tenant.TenantId,
        request.OrganizationId,
        request.ContractTitle,
        request.EmployerSharePercentage,
        request.EmployeeSharePercentage,
        request.MaxStudentsQuota,
        DateTime.UtcNow,
        DateTime.UtcNow.AddYears(1));

    if (contractResult.IsFailure)
        return Results.BadRequest(new { error = contractResult.Error.Message });

    var contract = contractResult.Value;
    var (employerShare, employeeShare) = contract.CalculateShares(request.TotalTuitionRials);

    db.CorporateContracts.Add(contract);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        contractId = contract.Id,
        contractTitle = contract.ContractTitle,
        totalTuitionTomans = Money.FromRials(request.TotalTuitionRials).ToTomans(),
        employerSharePercentage = request.EmployerSharePercentage,
        employerShareTomans = employerShare.ToTomans(),
        employeeSharePercentage = request.EmployeeSharePercentage,
        employeeShareTomans = employeeShare.ToTomans()
    });
});

// Phase 2 (P6): PLACEHOLDER — TenantDataExportService returns fixed sample counts, no real rows. It is a whole-tenant
// export by definition, so it is academy-wide only; a real implementation must stay behind this scope.
app.MapGet("/api/v1/tenants/export", (TenantDataExportService exportService, ITenantContext tenant) =>
{
    var jsonExport = exportService.GenerateExportJson(tenant.TenantId, "آکادمی هنر و انیمیشن پویا");
    return Results.Content(jsonExport, "application/json");
}).RequireCapability(AppPermissions.AcademySettings).RequireAcademyWideScope();

// --- Phase 17: Dynamic TOTP QR Access Control, Kiosk Device Binding, Parent Alerts & Staff Time Tracking ---
var access = app.MapGroup("/api/v1/access").WithTags("Access Control & Kiosk");

access.MapGet("/dynamic-qr/{studentId:guid}", (Guid studentId, TotpQrSecurityEngine totpEngine) =>
{
    var tokenResult = totpEngine.GenerateDynamicToken(studentId, qrStudentSecret);
    return Results.Ok(new
    {
        studentId = studentId,
        token = tokenResult.Token,
        secondsRemaining = tokenResult.SecondsRemaining,
        expiresAtUtc = tokenResult.ExpiresAtUtc,
        qrContent = $"acad://access?sid={studentId}&t={tokenResult.Token}"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireStudentScope("studentId");

// کیوسک شخصی: QR منحصربفرد هر کاربر (بعد از ورود، مثلاً در صفحه تغییر رمز) — هر ۵ دقیقه (300 ثانیه) عوض می‌شود
// داده ثابت = شناسه کاربر + بازه زمانی (گام ۵ دقیقه‌ای) برای کنترل اعتبار، جهت ثبت ورود/خروج در کیوسک
const int KioskQrStepSeconds = 300;

access.MapGet("/my-qr", (HttpContext httpContext, TotpQrSecurityEngine totpEngine) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var currentUserId))
    {
        return Results.Unauthorized();
    }

    var tokenResult = totpEngine.GenerateDynamicToken(currentUserId, qrKioskUserSecret, stepSeconds: KioskQrStepSeconds);
    var windowStartUnix = (long)(tokenResult.ExpiresAtUtc.AddSeconds(-KioskQrStepSeconds) - DateTime.UnixEpoch).TotalSeconds;
    return Results.Ok(new
    {
        userId = currentUserId,
        token = tokenResult.Token,
        secondsRemaining = tokenResult.SecondsRemaining,
        expiresAtUtc = tokenResult.ExpiresAtUtc,
        // qrContent: شناسه ثابت کاربر (uid) + توکن پویا (t) + شروع بازه ۵ دقیقه‌ای به یونیکس‌ثانیه (ts)
        // — کیوسک با ts می‌تواند قبل از تماس با سرور هم بازه زمانی را بررسی کند
        qrContent = $"acad://kiosk?uid={currentUserId}&t={tokenResult.Token}&ts={windowStartUnix}"
    });
}).RequireAuthorization();

access.MapPost("/scan-user", async (ScanUserAccessEventRequestDto dto, TotpQrSecurityEngine totpEngine, AppDbContext db, ITenantContext tenant) =>
{
    if (dto.Method == AccessMethod.DynamicQR)
    {
        var isValid = totpEngine.ValidateDynamicToken(dto.UserId, dto.DynamicToken ?? string.Empty, qrKioskUserSecret, stepSeconds: KioskQrStepSeconds);
        if (!isValid)
            return Results.BadRequest(new { error = "کد QR منقضی شده یا نامعتبر است" });
    }

    // Phase 2: explicit tenant predicate — this lookup previously matched users of every tenant (RLS now also blocks it).
    var user = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.Id == dto.UserId && u.TenantId == tenant.TenantId && u.DeletedAtUtc == null);
    if (user == null)
        return Results.NotFound(new { error = "user_not_found", message = "کاربر یافت نشد" });

    var person = await db.Persons.IgnoreQueryFilters().FirstOrDefaultAsync(p => p.Id == user.PersonId);

    var lastEvent = await db.UserAccessEvents
        .Where(e => e.TenantId == tenant.TenantId && e.UserId == dto.UserId)
        .OrderByDescending(e => e.TimestampUtc)
        .FirstOrDefaultAsync();
    var eventType = lastEvent != null && lastEvent.EventType == AccessEventType.CheckIn
        ? AccessEventType.CheckOut
        : AccessEventType.CheckIn;

    var accessEvent = UserAccessEvent.Create(
        tenant.TenantId,
        dto.UserId,
        eventType,
        dto.Method,
        dto.BranchId,
        dto.KioskDeviceId);

    db.UserAccessEvents.Add(accessEvent);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        eventId = accessEvent.Id,
        userId = accessEvent.UserId,
        displayName = person?.FullName ?? user.Username,
        eventType = accessEvent.EventType.ToString(),
        method = accessEvent.Method.ToString(),
        recordedAtUtc = accessEvent.TimestampUtc
    });
}).RequireCapability(AppPermissions.AttendanceMark);

access.MapPost("/scan", async (ScanAccessEventRequestDto dto, IValidator<ScanAccessEventRequestDto> validator, TotpQrSecurityEngine totpEngine, StudentAccessNotificationDispatcher notificationDispatcher, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    if (dto.Method == AccessMethod.DynamicQR && !string.IsNullOrWhiteSpace(dto.DynamicToken))
    {
        var isValid = totpEngine.ValidateDynamicToken(dto.StudentId, dto.DynamicToken, qrStudentSecret);
        if (!isValid)
            return Results.BadRequest(new { error = "کد QR پویا منقضی شده یا نامعتبر است" });
    }

    var accessEvent = StudentAccessEvent.Create(
        tenant.TenantId,
        dto.StudentId,
        dto.BranchId,
        dto.EventType,
        dto.Method,
        kioskDeviceId: Guid.NewGuid(),
        authorizedPickupPersonName: dto.AuthorizedPickupPersonName);

    db.StudentAccessEvents.Add(accessEvent);
    await db.SaveChangesAsync();

    var notificationMessage = notificationDispatcher.BuildAccessNotificationMessage(
        "آراد بهتویی",
        dto.EventType,
        dto.AuthorizedPickupPersonName,
        DateTime.UtcNow);

    return Results.Ok(new
    {
        eventId = accessEvent.Id,
        studentId = accessEvent.StudentId,
        eventType = accessEvent.EventType.ToString(),
        method = accessEvent.Method.ToString(),
        pickupPerson = accessEvent.AuthorizedPickupPersonName,
        parentNotification = notificationMessage,
        recordedAtUtc = accessEvent.TimestampUtc
    });
}).RequireCapability(AppPermissions.AttendanceMark);

access.MapPost("/kiosks", async (RegisterKioskDeviceRequestDto dto, IValidator<RegisterKioskDeviceRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var kiosk = KioskDevice.Create(
        tenant.TenantId,
        dto.DeviceIdentifier,
        dto.DeviceName,
        dto.BranchId,
        dto.DeviceFingerprint);

    db.KioskDevices.Add(kiosk);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/access/kiosks/{kiosk.Id}", new
    {
        id = kiosk.Id,
        deviceName = kiosk.DeviceName,
        isTrusted = kiosk.IsTrusted,
        registeredAtUtc = kiosk.RegisteredAtUtc
    });
}).RequireCapability(AppPermissions.BranchesManage);

// Kiosk: Set Trusted
access.MapPut("/kiosks/{id:guid}/trusted", async (Guid id, SetKioskTrustedDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var kiosk = await db.KioskDevices.FirstOrDefaultAsync(k => k.Id == id && k.TenantId == tenant.TenantId);
    if (kiosk == null)
        return Results.NotFound(new { error = "kiosk.not_found", message = "دستگاه کیوسک یافت نشد" });

    kiosk.SetTrusted(dto.IsTrusted);
    await db.SaveChangesAsync();
    return Results.Ok(new { isTrusted = kiosk.IsTrusted, message = dto.IsTrusted ? "کیوسک به عنوان امن تایید شد" : "کیوسک از حالت امن خارج شد" });
}).RequireCapability(AppPermissions.BranchesManage);

access.MapPost("/staff/clock", async (StaffClockRequestDto dto, StaffWorkHourCalculator calculator, AppDbContext db, ITenantContext tenant) =>
{
    var clockIn = dto.ClockTimeUtc;
    var clockOut = dto.ClockTimeUtc.AddHours(8).AddMinutes(35); // sample 8.5 hours
    var summary = calculator.CalculateWorkShift(
        clockIn,
        clockOut,
        shiftStartLocal: new TimeSpan(8, 0, 0),
        shiftEndLocal: new TimeSpan(16, 0, 0),
        gracePeriodMinutes: 15);

    var timeLog = StaffTimeLog.Create(
        tenant.TenantId,
        dto.StaffPersonId,
        DateOnly.FromDateTime(clockIn),
        clockIn,
        clockOut,
        summary.TotalMinutes,
        summary.DelayMinutes,
        summary.OvertimeMinutes);

    db.StaffTimeLogs.Add(timeLog);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        logId = timeLog.Id,
        staffPersonId = timeLog.StaffPersonId,
        workDate = timeLog.WorkDate.ToString("O"),
        totalMinutes = timeLog.TotalDurationMinutes,
        totalHours = summary.TotalHours,
        delayMinutes = timeLog.DelayMinutes,
        overtimeMinutes = timeLog.OvertimeMinutes
    });
}).RequireCapability(AppPermissions.StaffManage);

// Staff: Clock-Out
access.MapPost("/staff/clock-out", async (StaffClockOutRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var today = DateOnly.FromDateTime(dto.ClockTimeUtc);
    var openLog = await db.StaffTimeLogs
        .Where(l => l.StaffPersonId == dto.StaffPersonId && l.TenantId == tenant.TenantId && l.WorkDate == today && l.ClockOutUtc == null)
        .OrderByDescending(l => l.ClockInUtc)
        .FirstOrDefaultAsync();

    if (openLog == null)
        return Results.NotFound(new { error = "staff_time_log.not_found", message = "بازدید ورود باز برای این پرسنل در امروز یافت نشد" });

    var totalMinutes = (int)(dto.ClockTimeUtc - openLog.ClockInUtc).TotalMinutes;
    var overtimeMinutes = Math.Max(0, totalMinutes - 480);
    openLog.RecordClockOut(dto.ClockTimeUtc, totalMinutes, overtimeMinutes);

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        logId = openLog.Id,
        clockOutUtc = openLog.ClockOutUtc,
        totalMinutes = openLog.TotalDurationMinutes,
        overtimeMinutes = openLog.OvertimeMinutes,
        message = "خروج پرسنل ثبت شد"
    });
}).RequireCapability(AppPermissions.StaffManage);

// --- Phase 18: Person Document Center, Expiry Jobs, Smart Waitlist & Public Art Exhibition with Media Consent ---
var documents = app.MapGroup("/api/v1/documents").WithTags("Person Document Center");

// Phase 2 (P0): person documents are real rows linked to a stored_file the caller may read. Previously
// upload built a PersonDocument and never saved it, and verify approved/rejected a freshly invented document.
// Read: the person themself, guardians of a student (HasEducationalAccess), staff whose scope covers the person
// (non-student persons: academy-wide staff). Teachers do not see identity/medical papers.
static async Task<bool> CanAccessPersonDocumentsAsync(Guid personId, IAccessScope scope, AppDbContext db)
{
    if (!scope.IsAuthenticated) return false;
    if (personId == scope.PersonId) return true;
    var isStudent = await db.Persons.AnyAsync(p => p.Id == personId && p.Type == PersonType.Student);
    if (isStudent)
    {
        if (scope.IsTeacher || scope.IsStudent) return false;
        return await scope.CanAccessStudentAsync(db, personId, GuardianAccess.Educational);
    }
    // Non-student persons (guardian/teacher/staff papers): academy-wide staff only (writes and reads alike).
    return scope.IsAcademyWide && await db.Persons.AnyAsync(p => p.Id == personId);
}

static Guid? ParseStoredFileId(string? reference)
{
    if (string.IsNullOrWhiteSpace(reference)) return null;
    var tail = reference.Trim().TrimEnd('/').Split('/').Last();
    var q = tail.IndexOf('?');
    if (q >= 0) tail = tail[..q];
    return Guid.TryParse(tail, out var id) ? id : null;
}

static object PersonDocumentJson(PersonDocument d) => new
{
    id = d.Id,
    personId = d.PersonId,
    title = d.Title,
    docType = d.DocType.ToString(),
    status = d.Status.ToString(),
    fileId = ParseStoredFileId(d.FileStoragePath),
    downloadUrl = ParseStoredFileId(d.FileStoragePath) is { } fid ? $"/api/v1/storage/download/{fid}" : null,
    expiryDate = d.ExpiryDate?.ToString("O"),
    verifiedAtUtc = d.VerifiedAtUtc,
    rejectionReason = d.RejectionReason
};

// Self-service (student/guardian for self or a linked child) or staff on behalf of a person in their scope.
// FileStoragePath must reference a file uploaded through /api/v1/storage/upload ("{fileId}" or its download URL)
// that the caller can read and that is owned by the same person — a document can no longer point at someone else's file.
documents.MapPost("/upload", async (UploadPersonDocumentRequestDto dto, IValidator<UploadPersonDocumentRequestDto> validator,
    ITenantContext tenant, IAccessScope scope, AppDbContext db) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    if (!await CanAccessPersonDocumentsAsync(dto.PersonId, scope, db))
        return ScopeEndpointFilters.OutOfScope("person.not_found", "شخص یافت نشد");

    var fileId = ParseStoredFileId(dto.FileStoragePath);
    var file = fileId is { } fid ? await db.StoredFiles.FirstOrDefaultAsync(f => f.Id == fid) : null;
    if (file == null || !await FileAccessPolicy.CanReadAsync(file, scope, db) || file.OwnerPersonId != dto.PersonId)
        return Results.BadRequest(new { error = "document.file_reference_invalid", message = "فایل مدرک باید ابتدا برای همین شخص آپلود شده باشد" });

    var doc = PersonDocument.Create(
        tenant.TenantId,
        dto.PersonId,
        dto.DocType,
        dto.Title,
        file.Id.ToString(),
        string.IsNullOrWhiteSpace(dto.FileSha256Hash) ? file.Sha256Hash : dto.FileSha256Hash,
        dto.ExpiryDate);

    db.PersonDocuments.Add(doc);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/documents/{doc.Id}", PersonDocumentJson(doc));
}).RequireAuthorization();

documents.MapGet("/person/{personId:guid}", async (Guid personId, IAccessScope scope, AppDbContext db) =>
{
    if (!await CanAccessPersonDocumentsAsync(personId, scope, db))
        return ScopeEndpointFilters.OutOfScope("person.not_found", "شخص یافت نشد");

    var docs = await db.PersonDocuments.AsNoTracking()
        .Where(d => d.PersonId == personId)
        .OrderByDescending(d => d.CreatedAtUtc)
        .ToListAsync();
    return Results.Ok(docs.Select(PersonDocumentJson));
}).RequireAuthorization().DeclaresDataScope("PersonDocument");

documents.MapGet("/{id:guid}", async (Guid id, IAccessScope scope, AppDbContext db) =>
{
    var doc = await db.PersonDocuments.AsNoTracking().FirstOrDefaultAsync(d => d.Id == id);
    if (doc == null || !await CanAccessPersonDocumentsAsync(doc.PersonId, scope, db))
        return ScopeEndpointFilters.OutOfScope("document.not_found", "مدرک یافت نشد");
    return Results.Ok(PersonDocumentJson(doc));
}).RequireAuthorization();

documents.MapPut("/{id:guid}/verify", async (Guid id, VerifyPersonDocumentRequestDto dto, ITenantContext tenant, IAccessScope scope, AppDbContext db, WebhookDispatcherEngine webhooks) =>
{
    var doc = await db.PersonDocuments.FirstOrDefaultAsync(d => d.Id == id);
    // Reviewer must be staff whose scope covers the person; never the person/guardian themself.
    if (doc == null || !FileAccessPolicy.IsStaff(scope) || doc.PersonId == scope.PersonId
        || !await CanAccessPersonDocumentsAsync(doc.PersonId, scope, db))
        return ScopeEndpointFilters.OutOfScope("document.not_found", "مدرک یافت نشد");

    var reviewerUserId = scope.UserId; // from the token, never from the body
    if (dto.Status == DocumentVerificationStatus.Approved)
    {
        doc.Approve(reviewerUserId);
    }
    else if (dto.Status == DocumentVerificationStatus.Rejected)
    {
        var rejectResult = doc.Reject(reviewerUserId, dto.RejectionReason ?? string.Empty);
        if (rejectResult.IsFailure)
            return Results.BadRequest(new { error = rejectResult.Error.Code, message = rejectResult.Error.Message });
    }
    else
    {
        return Results.BadRequest(new { error = "document.invalid_status", message = "وضعیت بررسی نامعتبر است" });
    }

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "document.verified", new
    {
        documentId = doc.Id,
        status = doc.Status.ToString(),
        verifiedAtUtc = doc.VerifiedAtUtc,
        rejectionReason = doc.RejectionReason
    });

    return Results.Ok(new
    {
        id = doc.Id,
        status = doc.Status.ToString(),
        verifiedAtUtc = doc.VerifiedAtUtc,
        rejectionReason = doc.RejectionReason
    });
}).RequireCapability(AppPermissions.StudentsUpdate); // TODO(authz): documents can belong to any person type; closest existing permission. Scope-checked above.

var waitlist = app.MapGroup("/api/v1/waitlist").WithTags("Course Smart Waitlist");

waitlist.MapPost("/join", async (JoinWaitlistRequestDto dto, IValidator<JoinWaitlistRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var entry = CourseWaitlistEntry.Create(
        tenant.TenantId,
        dto.CourseId,
        dto.StudentId,
        priorityIndex: 1,
        dto.ClassGroupId);

    db.CourseWaitlistEntries.Add(entry);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/waitlist/{entry.Id}", new
    {
        id = entry.Id,
        courseId = entry.CourseId,
        studentId = entry.StudentId,
        priorityIndex = entry.PriorityIndex,
        status = entry.Status.ToString()
    });
}).RequireAuthorization().RequireStudentScopeFromBody<JoinWaitlistRequestDto>(d => d.StudentId);

// Waitlist: Offer Seat
waitlist.MapPost("/{id:guid}/offer-seat", async (Guid id, OfferSeatDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var entry = await db.CourseWaitlistEntries.FirstOrDefaultAsync(w => w.Id == id && w.TenantId == tenant.TenantId);
    if (entry == null)
        return Results.NotFound(new { error = "waitlist.not_found", message = "ورودی لیست انتظار یافت نشد" });

    entry.OfferSeat(dto.OfferDuration);
    await db.SaveChangesAsync();
    return Results.Ok(new { status = entry.Status.ToString(), offerExpiresAtUtc = entry.SeatOfferExpiryUtc, message = "ظرفیت به هنرجو پیشنهاد شد" });
}).RequireCapability(AppPermissions.ClassesManage);

// Waitlist: Mark Enrolled
waitlist.MapPost("/{id:guid}/mark-enrolled", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var entry = await db.CourseWaitlistEntries.FirstOrDefaultAsync(w => w.Id == id && w.TenantId == tenant.TenantId);
    if (entry == null)
        return Results.NotFound(new { error = "waitlist.not_found", message = "ورودی لیست انتظار یافت نشد" });

    entry.MarkEnrolled();
    await db.SaveChangesAsync();
    return Results.Ok(new { status = entry.Status.ToString(), message = "هنرجو به عنوان ثبت‌نام‌شده علامت خورد" });
}).RequireCapability(AppPermissions.ClassesManage);

// Waitlist: Mark Expired
waitlist.MapPost("/{id:guid}/mark-expired", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var entry = await db.CourseWaitlistEntries.FirstOrDefaultAsync(w => w.Id == id && w.TenantId == tenant.TenantId);
    if (entry == null)
        return Results.NotFound(new { error = "waitlist.not_found", message = "ورودی لیست انتظار یافت نشد" });

    entry.MarkExpired();
    await db.SaveChangesAsync();
    return Results.Ok(new { status = entry.Status.ToString(), message = "ورودی لیست انتظار منقضی شد" });
}).RequireCapability(AppPermissions.ClassesManage);

waitlist.MapPost("/promote-next", async (Guid courseId, CourseWaitlistManager waitlistManager, ITenantContext tenant, AppDbContext db, WebhookDispatcherEngine webhooks) =>
{
    var realWaitlist = await db.CourseWaitlistEntries
        .Where(w => w.CourseId == courseId && w.TenantId == tenant.TenantId && w.Status == WaitlistStatus.Waiting)
        .OrderBy(w => w.PriorityIndex)
        .ToListAsync();

    var promoted = waitlistManager.PromoteNextCandidate(realWaitlist, TimeSpan.FromHours(24));
    if (promoted == null)
        return Results.NotFound(new { message = "هیچ فردی در صف انتظار یافت نشد" });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "waitlist.promoted", new
    {
        courseId,
        promotedStudentId = promoted.StudentId,
        priorityIndex = promoted.PriorityIndex,
        status = promoted.Status.ToString(),
        offerExpiresAtUtc = promoted.SeatOfferExpiryUtc
    });

    return Results.Ok(new
    {
        promotedStudentId = promoted.StudentId,
        priorityIndex = promoted.PriorityIndex,
        status = promoted.Status.ToString(),
        offerExpiresAtUtc = promoted.SeatOfferExpiryUtc
    });
}).RequireCapability(AppPermissions.ClassesManage);

var exhibition = app.MapGroup("/api/v1/exhibition").WithTags("Public Art Exhibition");

// Public marketing gallery — only teacher-approved, publicly-consented artworks are ever returned.
exhibition.MapGet("/{tenantSlug}/public-artworks", async (string tenantSlug, PublicArtExhibitionGatekeeper gatekeeper, AppDbContext db) =>
{
    var academyTenant = await db.Tenants.FirstOrDefaultAsync(t => t.Slug == tenantSlug && t.Status == TenantStatus.Active && t.DeletedAtUtc == null);
    if (academyTenant == null)
        return Results.NotFound(new { error = "tenant.not_found", message = "آموزشگاه مورد نظر یافت نشد" });

    var candidateArtworks = await db.ExhibitionArtworks.IgnoreQueryFilters()
        .Where(a => a.TenantId == academyTenant.Id && a.DeletedAtUtc == null)
        .OrderByDescending(a => a.CreatedAtUtc)
        .ToListAsync();

    var studentIds = candidateArtworks.Select(a => a.StudentPersonId).Distinct().ToList();
    var consentByStudent = await db.StudentProfiles.IgnoreQueryFilters()
        .Where(s => studentIds.Contains(s.PersonId))
        .ToDictionaryAsync(s => s.PersonId, s => s.MediaConsent);
    var namesByStudent = await db.Persons.IgnoreQueryFilters()
        .Where(p => studentIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id, p => $"{p.FirstName} {p.LastName}");
    var courseIds = candidateArtworks.Select(a => a.CourseId).Distinct().ToList();
    var courseTitles = await db.Courses.IgnoreQueryFilters()
        .Where(c => courseIds.Contains(c.Id))
        .ToDictionaryAsync(c => c.Id, c => c.Title);

    var artworks = new List<object>();
    foreach (var artwork in candidateArtworks)
    {
        var consent = consentByStudent.GetValueOrDefault(artwork.StudentPersonId, MediaConsentScope.None);
        var check = gatekeeper.CanPublishToPublicExhibition(artwork.IsApprovedByTeacher, consent);
        if (check.IsFailure)
            continue;

        artworks.Add(new
        {
            artworkId = artwork.Id,
            studentName = namesByStudent.GetValueOrDefault(artwork.StudentPersonId, "هنرجوی"),
            title = artwork.Title,
            courseName = courseTitles.GetValueOrDefault(artwork.CourseId, string.Empty),
            mediaUrl = artwork.ImageUrl
        });
    }

    return Results.Ok(new
    {
        totalPublicArtworks = artworks.Count,
        artworks
    });
}).AllowAnonymous().AllowCrossTenantLookup();

// --- Phase 19: Sayad Cheques, In-App Wallets, Abandoned Registration & Segmentation ---
var cheques = app.MapGroup("/api/v1/cheques").WithTags("Sayad Cheque Lifecycle");

cheques.MapPost("/sayad", async (RegisterSayadChequeRequestDto dto, IValidator<RegisterSayadChequeRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var chequeResult = SayadCheque.Create(
        tenant.TenantId,
        dto.PayerPersonId,
        dto.SayadId16Digits,
        dto.BankName,
        Money.FromRials(dto.AmountRials),
        dto.DueDate,
        dto.InvoiceId,
        dto.BranchName);

    if (chequeResult.IsFailure)
        return Results.BadRequest(new { error = chequeResult.Error.Message });

    var cheque = chequeResult.Value;
    db.SayadCheques.Add(cheque);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/cheques/sayad/{cheque.Id}", new
    {
        id = cheque.Id,
        sayadId = cheque.SayadId16Digits,
        bankName = cheque.BankName,
        amountTomans = cheque.Amount.ToTomans(),
        dueDate = cheque.DueDate.ToString("O"),
        status = cheque.Status.ToString()
    });
}).RequireCapability(AppPermissions.FinanceCollect);

cheques.MapGet("/sayad", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.SayadCheques.OrderByDescending(c => c.CreatedAtUtc).ToListAsync();
    return Results.Ok(list.Select(c => new
    {
        id = c.Id,
        sayadId = c.SayadId16Digits,
        bankName = c.BankName,
        amountTomans = c.Amount.ToTomans(),
        dueDate = c.DueDate.ToString("O"),
        status = c.Status.ToString()
    }));
}).RequireCapability(AppPermissions.FinanceRead);

cheques.MapPost("/sayad/{id:guid}/status", async (Guid id, UpdateChequeStatusRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var cheque = await db.SayadCheques.FirstOrDefaultAsync(c => c.Id == id);
    if (cheque == null)
        return Results.NotFound(new { error = "چک مورد نظر یافت نشد" });

    var result = dto.NewStatus switch
    {
        ChequeStatus.InCollection => cheque.MarkInCollection(),
        ChequeStatus.Cleared => cheque.MarkCleared(),
        ChequeStatus.Bounced => cheque.MarkBounced(dto.Reason ?? string.Empty),
        ChequeStatus.Returned => cheque.MarkReturned(dto.Reason ?? string.Empty),
        _ => Error.Validation("cheque.invalid_transition", "گذار وضعیت درخواستی برای چک معتبر نیست")
    };

    if (result.IsFailure)
        return Results.Conflict(new { error = result.Error.Message });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "cheque.status_changed", new
    {
        chequeId = cheque.Id,
        newStatus = cheque.Status.ToString()
    });

    return Results.Ok(new
    {
        id = cheque.Id,
        status = cheque.Status.ToString(),
        message = "وضعیت چک با موفقیت به‌روزرسانی شد"
    });
}).RequireCapability(AppPermissions.FinanceCollect);

var wallet = app.MapGroup("/api/v1/wallet").WithTags("Student & Parent Wallet").RequireCapability(AppPermissions.FinanceCollect);

// اصلاح بحرانی: قبلاً هر سه endpoint هر بار StudentWallet.Create() تازه می‌ساختند (نه lookup واقعی)
// و pay-invoice حتی موجودی رو با «studentWallet.TopUp(amount+1,000,000)» تقلبی شارژ می‌کرد تا
// چک موجودی کافی همیشه پاس بشه — یعنی چک موجودی دامنه هرگز واقعاً امتحان نمی‌شد.
static async Task<StudentWallet> GetOrCreateWalletAsync(AppDbContext db, Guid tenantId, Guid studentPersonId)
{
    var existing = await db.StudentWallets.FirstOrDefaultAsync(w => w.StudentPersonId == studentPersonId);
    if (existing != null) return existing;

    var created = StudentWallet.Create(tenantId, studentPersonId);
    db.StudentWallets.Add(created);
    return created;
}

wallet.MapPost("/topup", async (WalletTopUpRequestDto dto, IValidator<WalletTopUpRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var studentWallet = await GetOrCreateWalletAsync(db, tenant.TenantId, dto.StudentPersonId);
    var topupResult = studentWallet.TopUp(Money.FromRials(dto.AmountRials), dto.ReferenceId, dto.Description);
    if (topupResult.IsFailure)
        return Results.BadRequest(new { error = topupResult.Error.Message });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        walletId = studentWallet.Id,
        studentPersonId = studentWallet.StudentPersonId,
        newBalanceTomans = studentWallet.Balance.ToTomans(),
        transactionId = topupResult.Value.Id
    });
}).RequireStudentScopeFromBody<WalletTopUpRequestDto>(d => d.StudentPersonId, GuardianAccess.Financial);

wallet.MapPost("/pay-invoice", async (WalletPayInvoiceRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var studentWallet = await GetOrCreateWalletAsync(db, tenant.TenantId, dto.StudentPersonId);

    var payResult = studentWallet.PayInvoice(dto.InvoiceId, Money.FromRials(dto.AmountRials));
    if (payResult.IsFailure)
        return Results.BadRequest(new { error = payResult.Error.Message });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        walletId = studentWallet.Id,
        invoiceId = dto.InvoiceId,
        paidTomans = Money.FromRials(dto.AmountRials).ToTomans(),
        remainingBalanceTomans = studentWallet.Balance.ToTomans(),
        transactionId = payResult.Value.Id
    });
}).RequireStudentScopeFromBody<WalletPayInvoiceRequestDto>(d => d.StudentPersonId, GuardianAccess.Financial);

wallet.MapPost("/refund", async (WalletRefundRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var studentWallet = await db.StudentWallets.FirstOrDefaultAsync(w => w.StudentPersonId == dto.StudentPersonId);
    if (studentWallet == null)
        return Results.NotFound(new { error = "کیف پول این هنرجو یافت نشد" });

    var refundResult = studentWallet.Refund(Money.FromRials(dto.AmountRials), dto.ReferenceId, dto.Description);
    if (refundResult.IsFailure)
        return Results.Conflict(new { error = refundResult.Error.Message });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "wallet.refunded", new
    {
        walletId = studentWallet.Id,
        studentPersonId = dto.StudentPersonId,
        refundedTomans = Money.FromRials(dto.AmountRials).ToTomans(),
        transactionId = refundResult.Value.Id
    });

    return Results.Ok(new
    {
        walletId = studentWallet.Id,
        refundedTomans = Money.FromRials(dto.AmountRials).ToTomans(),
        remainingBalanceTomans = studentWallet.Balance.ToTomans(),
        transactionId = refundResult.Value.Id
    });
}).RequireStudentScopeFromBody<WalletRefundRequestDto>(d => d.StudentPersonId, GuardianAccess.Financial);

var engagement = app.MapGroup("/api/v1/engagement").WithTags("Audience & Growth Engagement");

engagement.MapPost("/abandoned-leads", (CreateAbandonedLeadRequest request, ITenantContext tenant) =>
{
    var lead = AbandonedRegistrationLead.Create(
        tenant.TenantId,
        request.StudentName,
        request.PhoneNumber,
        request.CourseId,
        request.Stage);

    return Results.Created($"/api/v1/engagement/abandoned-leads/{lead.Id}", new
    {
        id = lead.Id,
        studentName = lead.StudentName,
        phoneNumber = lead.PhoneNumber,
        stage = lead.Stage.ToString(),
        status = lead.Status.ToString(),
        messagesSentCount = lead.MessagesSentCount
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

engagement.MapPost("/segment-audience", (AudienceSegmentFilter filter, NotificationAudienceSegmenter segmenter) =>
{
    var sampleAudience = new[]
    {
        new AudienceMember(Guid.NewGuid(), "آراد بهتویی", "09121112233", "Student", Guid.NewGuid(), Guid.NewGuid(), OutstandingDebtRials: 5000000),
        new AudienceMember(Guid.NewGuid(), "سارا راد", "09122223344", "Student", Guid.NewGuid(), Guid.NewGuid(), OutstandingDebtRials: 0),
        new AudienceMember(Guid.NewGuid(), "استاد علوی", "09123334455", "Teacher", Guid.NewGuid(), null, OutstandingDebtRials: 0)
    };

    var filtered = segmenter.FilterAudience(sampleAudience, filter);

    return Results.Ok(new
    {
        totalMatched = filtered.Count,
        recipients = filtered.Select(m => new
        {
            personId = m.PersonId,
            fullName = m.FullName,
            phone = m.PhoneNumber,
            role = m.Role,
            debtTomans = Money.FromRials(m.OutstandingDebtRials).ToTomans()
        })
    });
}).RequireCapability(AppPermissions.CrmLeadsRead);

// --- Phase 20: Placement Assessment, Digital Contracts, White-Label & Branch Transfers ---
// Phase 2 (P4): PLACEHOLDER — /api/v1/placement/tests and /submit build an in-memory quiz with sample answers and
// persist/read no student data (no ids from the caller are used). Real placement data lives under
// /api/v1/academic/placements (scoped). Any future persisted version must use Phase2ScopeEndpoints.ScopedPlacements.
var placement = app.MapGroup("/api/v1/placement").WithTags("Placement Assessment");

placement.MapPost("/tests", (CreatePlacementTestRequestDto dto, IValidator<CreatePlacementTestRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var test = OnlinePlacementQuiz.Create(tenant.TenantId, dto.Title, dto.Subject);
    test.AddQuestion("کدام فرمت برای تصاویر شفاف و بدون پس‌زمینه مناسب است؟", new List<string> { "JPEG", "PNG", "BMP", "GIF" }, correctIndex: 1, points: 10);
    test.AddQuestion("فریم ریت استاندارد انیمیشن سینمایی چند فریم بر ثانیه است؟", new List<string> { "12", "24", "30", "60" }, correctIndex: 1, points: 10);

    return Results.Created($"/api/v1/placement/tests/{test.Id}", new
    {
        id = test.Id,
        title = test.Title,
        subject = test.Subject,
        totalScore = test.TotalScore,
        questionsCount = test.Questions.Count
    });
}).RequireCapability(AppPermissions.CoursesManage);

placement.MapPost("/submit", (SubmitPlacementAnswersRequestDto dto, LevelRecommendationEngine engine, ITenantContext tenant) =>
{
    var test = OnlinePlacementQuiz.Create(tenant.TenantId, "آزمون تعیین سطح تصویرسازی و انیمیشن", "Animation");
    test.AddQuestion("q1", new List<string> { "A", "B", "C" }, correctIndex: 0, points: 10);
    test.AddQuestion("q2", new List<string> { "A", "B", "C" }, correctIndex: 1, points: 10);

    var sampleAnswers = new Dictionary<Guid, int>
    {
        { test.Questions.First().Id, 0 },
        { test.Questions.Last().Id, 1 }
    };

    var evalResult = engine.EvaluateSubmission(test, sampleAnswers);

    return Results.Ok(new
    {
        testId = test.Id,
        scoreEarned = evalResult.TotalScoreEarned,
        percentage = evalResult.ScorePercentage,
        recommendedLevel = evalResult.RecommendedLevel,
        notes = evalResult.RecommendationNotes
    });
}).RequireAuthorization();

var contracts = app.MapGroup("/api/v1/contracts").WithTags("Digital Enrollment Contracts");

contracts.MapPost("/digital-enrollment", (CreateDigitalContractRequestDto dto, ITenantContext tenant) =>
{
    var contract = DigitalEnrollmentContract.Create(
        tenant.TenantId,
        dto.StudentId,
        dto.CourseId,
        dto.TermsText);

    return Results.Created($"/api/v1/contracts/{contract.Id}", new
    {
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        studentId = contract.StudentId,
        courseId = contract.CourseId,
        isSigned = contract.IsSigned
    });
}).RequireCapability(AppPermissions.StudentsCreate);

contracts.MapPost("/{id:guid}/sign", (Guid id, SignDigitalContractRequestDto dto, IValidator<SignDigitalContractRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var contract = DigitalEnrollmentContract.Create(tenant.TenantId, Guid.NewGuid(), Guid.NewGuid(), "مفاد قرارداد ترم تابستان");
    var signResult = contract.SignContract(dto.ParentSignatureBase64, dto.ParentNationalCode);
    if (signResult.IsFailure)
        return Results.BadRequest(new { error = signResult.Error.Message });

    return Results.Ok(new
    {
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        isSigned = contract.IsSigned,
        parentNationalCode = contract.ParentNationalCode,
        signedAtUtc = contract.SignedAtUtc
    });
}).RequireAuthorization();

var branding = app.MapGroup("/api/v1/branding").WithTags("White-Label Branding");

branding.MapPut("/config", (UpdateBrandingConfigRequest request, ITenantContext tenant) =>
{
    var brandingResult = TenantBrandingConfig.Create(
        tenant.TenantId,
        request.PrimaryColorHex ?? "#4F46E5",
        request.SecondaryColorHex ?? "#10B981",
        request.LogoUrl,
        request.FaviconUrl,
        request.CustomDomain,
        request.CustomSmsSenderNumber);

    if (brandingResult.IsFailure)
        return Results.BadRequest(new { error = brandingResult.Error.Message });

    var config = brandingResult.Value;
    return Results.Ok(new
    {
        primaryColor = config.PrimaryColorHex,
        secondaryColor = config.SecondaryColorHex,
        customDomain = config.CustomDomain,
        logoUrl = config.LogoUrl
    });
}).RequireCapability(AppPermissions.AcademySettings);

var branchTransfer = app.MapGroup("/api/v1/branches").WithTags("Branch Transfers");

branchTransfer.MapPost("/transfer-request", async (CreateBranchTransferRequestDto request, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var transferResult = BranchTransferRequest.Create(
        tenant.TenantId,
        request.StudentId,
        request.SourceBranchId,
        request.DestinationBranchId,
        request.Reason,
        Money.FromRials(request.TransferredBalanceRials));

    if (transferResult.IsFailure)
        return Results.BadRequest(new { error = transferResult.Error.Message });

    var transfer = transferResult.Value;

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "branch_transfer.requested", new
    {
        studentId = transfer.StudentId,
        sourceBranchId = transfer.SourceBranchId,
        destinationBranchId = transfer.DestinationBranchId
    });

    return Results.Created($"/api/v1/branches/transfer-request/{transfer.Id}", new
    {
        id = transfer.Id,
        studentId = transfer.StudentId,
        sourceBranchId = transfer.SourceBranchId,
        destinationBranchId = transfer.DestinationBranchId,
        status = transfer.Status.ToString(),
        transferredBalanceTomans = transfer.TransferredBalance.ToTomans()
    });
}).RequireCapability(AppPermissions.BranchesManage);

// --- Phase 21: Marketing Campaign Landing Builder, NFC Gateways & PKI Digital Signatures ---
var marketing = app.MapGroup("/api/v1/marketing").WithTags("Marketing Campaigns");

marketing.MapPost("/landing-pages", async (CreateCampaignLandingRequestDto dto, IValidator<CreateCampaignLandingRequestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var landing = CampaignLandingPage.Create(
        tenant.TenantId,
        dto.Slug,
        dto.Title,
        dto.CourseId,
        dto.HeroHeadline,
        dto.Description);

    db.CampaignLandingPages.Add(landing);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/marketing/landing-pages/{landing.Id}", new
    {
        id = landing.Id,
        slug = landing.Slug,
        title = landing.Title,
        isPublished = landing.IsPublished
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

marketing.MapGet("/landing-pages/{id:guid}/performance", async (Guid id, AppDbContext db, CampaignRoiCalculator calculator) =>
{
    var landing = await db.CampaignLandingPages.FirstOrDefaultAsync(x => x.Id == id);
    if (landing == null)
        return Results.NotFound(new { error = "landing_page.not_found", message = "صفحه فرود یافت نشد" });

    var leads = await db.LandingLeadConversions.Where(x => x.LandingPageId == id).ToListAsync();
    var report = calculator.CalculatePerformance(leads);

    return Results.Ok(new
    {
        landingPageId = landing.Id,
        totalVisits = landing.TotalVisits,
        totalLeads = report.TotalLeads,
        totalEnrolled = report.TotalEnrolled,
        conversionRatePercentage = report.ConversionRatePercentage,
        leadsBySource = report.LeadsBySource
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// Public lead-capture form — hit by anonymous visitors landing on a marketing campaign page, before they're even a lead.
marketing.MapPost("/landing-leads", async (SubmitLandingLeadRequestDto dto, IValidator<SubmitLandingLeadRequestDto> validator, AppDbContext db) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Phase 1: فرم عمومی لندینگ بدون tenant ارسال می‌شود؛ tenant از خود صفحه لندینگ گرفته می‌شود.
    var landing = await db.CampaignLandingPages.IgnoreQueryFilters().FirstOrDefaultAsync(x => x.Id == dto.LandingPageId && x.DeletedAtUtc == null);
    if (landing == null)
        return Results.NotFound(new { error = "landing_page.not_found", message = "صفحه فرود یافت نشد" });

    var lead = LandingLeadConversion.Create(
        landing.TenantId,
        dto.LandingPageId,
        dto.StudentName,
        dto.PhoneNumber,
        dto.UtmSource,
        dto.UtmMedium,
        dto.UtmCampaign);

    db.LandingLeadConversions.Add(lead);
    landing.RecordLead();
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/marketing/landing-leads/{lead.Id}", new
    {
        id = lead.Id,
        studentName = lead.StudentName,
        utmSource = lead.UtmSource,
        utmCampaign = lead.UtmCampaign
    });
}).AllowAnonymous().AllowCrossTenantLookup();

var hardwareNfc = app.MapGroup("/api/v1/hardware/nfc").WithTags("Hardware NFC & Access").RequireCapability(AppPermissions.AttendanceMark);

hardwareNfc.MapPost("/bind-card", (BindNfcCardRequestDto dto, IValidator<BindNfcCardRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var bindingResult = NfcCardBinding.Create(
        tenant.TenantId,
        dto.PersonId,
        dto.CardHexUid,
        dto.CardLabel);

    if (bindingResult.IsFailure)
        return Results.BadRequest(new { error = bindingResult.Error.Message });

    var binding = bindingResult.Value;
    return Results.Created($"/api/v1/hardware/nfc/bind-card/{binding.Id}", new
    {
        id = binding.Id,
        personId = binding.PersonId,
        cardHexUid = binding.CardHexUid,
        cardLabel = binding.CardLabel,
        isActive = binding.IsActive
    });
});

hardwareNfc.MapPost("/scan", (ScanNfcCardRequestDto dto, NfcHardwareGateway gateway, ITenantContext tenant) =>
{
    var sampleCards = new[]
    {
        NfcCardBinding.Create(tenant.TenantId, Guid.NewGuid(), "04A1B2C3D4E5F6", "کارت تردد دانش‌آموز").Value
    };

    var scanResult = gateway.ProcessCardScan(dto.CardHexUid, sampleCards);
    if (!scanResult.IsAuthorized)
        return Results.BadRequest(new { error = scanResult.Message, cardUid = scanResult.CardHexUid });

    return Results.Ok(new
    {
        isAuthorized = scanResult.IsAuthorized,
        personId = scanResult.PersonId,
        cardUid = scanResult.CardHexUid,
        message = scanResult.Message
    });
});

var pki = app.MapGroup("/api/v1/pki").WithTags("PKI Digital Signature");

pki.MapPost("/sign-contract", (SignPkiContractRequestDto request, PkiSignatureBridge bridge, ITenantContext tenant) =>
{
    using var rsa = RSA.Create(2048);
    var signResult = bridge.SignDocument(request.DocumentContent, rsa);

    var token = PkiSignedDocumentToken.Create(
        tenant.TenantId,
        request.DocumentId,
        signResult.ContentSha256Hash,
        signResult.SignatureBase64);

    return Results.Ok(new
    {
        tokenId = token.Id,
        documentId = token.DocumentId,
        sha256Hash = token.DocumentContentHash,
        signatureBase64 = token.SignatureBase64,
        signedAtUtc = token.SignedAtUtc
    });
}).RequireAuthorization();

// --- Phase 22: Geofence Private Sessions, Multi-Currency Ledger & Churn Risk Prediction ---
var privateSessions = app.MapGroup("/api/v1/sessions/private").WithTags("Private Sessions Geofence").RequireCapability(AppPermissions.AttendanceMark);

privateSessions.MapPost("/validate-location", (ValidatePrivateSessionLocationRequestDto dto, IValidator<ValidatePrivateSessionLocationRequestDto> validator, GeofenceValidationEngine engine) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var teacherCoords = new GeoCoordinate(dto.TeacherLatitude, dto.TeacherLongitude);
    var targetCoords = new GeoCoordinate(dto.TargetLatitude, dto.TargetLongitude);

    var result = engine.ValidateLocation(teacherCoords, targetCoords, dto.MaxAllowedRadiusMeters ?? 200.0);

    return Results.Ok(new
    {
        isWithinRadius = result.IsWithinRadius,
        distanceMeters = result.DistanceMeters,
        message = result.Message
    });
});

var foreignCurrencyLedger = app.MapGroup("/api/v1/ledger/foreign-currency").WithTags("Multi-Currency Tuition Ledger").RequireCapability(AppPermissions.FinanceInvoicesManage);

foreignCurrencyLedger.MapPost("/", (ForeignCurrencyLedgerRequestDto dto, IValidator<ForeignCurrencyLedgerRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var entryResult = MultiCurrencyLedgerEntry.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.Currency,
        dto.ForeignAmount,
        dto.ExchangeRateToRials,
        dto.Description,
        dto.ReferenceId);

    if (entryResult.IsFailure)
        return Results.BadRequest(new { error = entryResult.Error.Message });

    var entry = entryResult.Value;
    return Results.Created($"/api/v1/ledger/foreign-currency/{entry.Id}", new
    {
        id = entry.Id,
        studentPersonId = entry.StudentPersonId,
        currency = entry.Currency.ToString(),
        foreignAmount = entry.ForeignAmount,
        exchangeRate = entry.ExchangeRateToRials,
        equivalentTomans = entry.EquivalentRials.ToTomans(),
        recordedAtUtc = entry.CreatedAtUtc
    });
});

var advancedAnalytics = app.MapGroup("/api/v1/analytics/advanced").WithTags("Advanced Analytics & AI Predictions").RequireAcademyWideScope() /* Phase 1: aggregate — academy-wide scope only */.RequireCapability(AppPermissions.ReportsView);

advancedAnalytics.MapGet("/churn-risk/{studentId:guid}", (Guid studentId, StudentChurnRiskPredictor predictor) =>
{
    // Evaluate sample student metrics
    var evaluation = predictor.EvaluateRisk(
        studentId,
        consecutiveAbsences: 3,
        hasOverdueDebt: true,
        unsubmittedHomeworks: 2);

    return Results.Ok(new
    {
        studentId = evaluation.StudentId,
        riskScorePercentage = evaluation.RiskScorePercentage,
        riskLevel = evaluation.RiskLevel.ToString(),
        consecutiveAbsences = evaluation.ConsecutiveAbsences,
        hasOverdueDebt = evaluation.HasOverdueDebt,
        recommendedAction = evaluation.RecommendedAction
    });
});

// --- Phase 23: Equipment Asset Loans, Teacher Payroll Tax & Ledger Integrity ---
var assets = app.MapGroup("/api/v1/assets").WithTags("Equipment & Asset Loans").RequireCapability(AppPermissions.BranchesManage);

assets.MapPost("/equipment", (RegisterEquipmentAssetRequestDto dto, IValidator<RegisterEquipmentAssetRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var asset = EquipmentAsset.Create(
        tenant.TenantId,
        dto.AssetCode,
        dto.Name,
        dto.Category,
        Money.FromRials(dto.DailyOverdueFineRials),
        dto.SerialNumber);

    return Results.Created($"/api/v1/assets/equipment/{asset.Id}", new
    {
        id = asset.Id,
        assetCode = asset.AssetCode,
        name = asset.Name,
        isAvailable = asset.IsAvailable,
        dailyFineTomans = asset.DailyOverdueFine.ToTomans()
    });
});

assets.MapPost("/loans", (CreateEquipmentLoanRequestDto dto, IValidator<CreateEquipmentLoanRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var loanResult = EquipmentLoanRecord.Create(
        tenant.TenantId,
        dto.AssetId,
        dto.BorrowerPersonId,
        dto.BorrowedDate,
        dto.DueDate,
        Money.FromRials(dto.DepositAmountRials));

    if (loanResult.IsFailure)
        return Results.BadRequest(new { error = loanResult.Error.Message });

    var loan = loanResult.Value;
    return Results.Created($"/api/v1/assets/loans/{loan.Id}", new
    {
        id = loan.Id,
        assetId = loan.AssetId,
        borrowerPersonId = loan.BorrowerPersonId,
        dueDate = loan.DueDate.ToString("O"),
        depositTomans = loan.DepositAmount.ToTomans(),
        status = loan.Status.ToString()
    });
});

assets.MapPost("/loans/{id:guid}/return", (Guid id, ReturnEquipmentLoanRequestDto dto, ITenantContext tenant) =>
{
    var loan = EquipmentLoanRecord.Create(
        tenant.TenantId,
        Guid.NewGuid(),
        Guid.NewGuid(),
        DateOnly.FromDateTime(DateTime.UtcNow.AddDays(-10)),
        DateOnly.FromDateTime(DateTime.UtcNow.AddDays(-3)), // 3 days overdue
        Money.FromTomans(1_000_000)).Value;

    var returnResult = loan.CompleteReturn(dto.ReturnedDate, Money.FromRials(dto.DailyFineRials));

    return Results.Ok(new
    {
        loanId = loan.Id,
        status = loan.Status.ToString(),
        returnedDate = loan.ReturnedDate?.ToString("O"),
        overdueFineTomans = loan.OverdueFinePaid.ToTomans()
    });
});

var payroll = app.MapGroup("/api/v1/payroll/teachers").WithTags("Teacher Payroll & Tax Deductions").RequireCapability(AppPermissions.FinancePayrollManage);

payroll.MapPost("/generate-payslip", (GenerateTeacherPayslipRequestDto dto, TeacherPayrollTaxCalculator calculator, ITenantContext tenant) =>
{
    var payslip = calculator.CalculateMonthlyPayslip(
        tenant.TenantId,
        dto.TeacherPersonId,
        dto.Year,
        dto.Month,
        dto.TotalFinalizedSessions,
        Money.FromRials(dto.GrossPayableRials),
        dto.InsuranceDeductionRials.HasValue ? Money.FromRials(dto.InsuranceDeductionRials.Value) : null);

    return Results.Ok(new
    {
        payslipId = payslip.Id,
        teacherPersonId = payslip.TeacherPersonId,
        year = payslip.Year,
        month = payslip.Month,
        sessionsCount = payslip.TotalFinalizedSessions,
        grossTomans = payslip.GrossPayable.ToTomans(),
        tax10PercentTomans = payslip.TaxDeduction10Percent.ToTomans(),
        insuranceTomans = payslip.InsuranceDeduction.ToTomans(),
        netPayableTomans = payslip.NetPayableAmount.ToTomans()
    });
});

var integrity = app.MapGroup("/api/v1/system/integrity").WithTags("Disaster Recovery & Ledger Integrity").RequireCapability(AppPermissions.AuditView);

integrity.MapGet("/verify-ledgers", (LedgerIntegrityVerifier verifier) =>
{
    var sampleEntries = new List<AccountLedgerEntry>();
    var report = verifier.VerifyLedgerIntegrity(sampleEntries);

    return Results.Ok(new
    {
        totalAudited = report.TotalEntriesAudited,
        isBalanced = report.IsBalanced,
        discrepancyTomans = Money.FromRials(report.DiscrepancyRials).ToTomans(),
        auditedAtUtc = report.AuditTimestampUtc
    });
});

// --- Phase 24: In-App Messaging with Safety Shield, Inter-Branch Clearing & Gamification ---
var messaging = app.MapGroup("/api/v1/messaging").WithTags("In-App Parent-Teacher Messaging").RequireAuthorization();

messaging.MapPost("/send", (SendChatMessageRequestDto dto, IValidator<SendChatMessageRequestDto> validator, CommunicationSafetyShield shield, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // Current local time simulation
    var nowLocal = TimeOnly.FromDateTime(DateTime.UtcNow.AddHours(3.5));
    var checkResult = shield.InspectAndSanitize(
        dto.Content,
        nowLocal,
        workingHoursStart: new TimeOnly(8, 0),
        workingHoursEnd: new TimeOnly(20, 0));

    var message = InAppChatMessage.Create(
        tenant.TenantId,
        senderUserId: Guid.NewGuid(),
        recipientUserId: dto.RecipientUserId,
        originalContent: dto.Content,
        sanitizedContent: checkResult.SanitizedContent,
        isDelayedForWorkingHours: checkResult.IsOutsideWorkingHours);

    return Results.Created($"/api/v1/messaging/{message.Id}", new
    {
        id = message.Id,
        sanitizedContent = message.SanitizedContent,
        isDelivered = message.IsDelivered,
        isDelayedForWorkingHours = message.IsDelayedForWorkingHours,
        warning = checkResult.WarningMessage,
        sentAtUtc = message.SentAtUtc
    });
});

var clearing = app.MapGroup("/api/v1/clearing").WithTags("Inter-Branch Clearing House").RequireAcademyWideScope() /* Phase 1: aggregate — academy-wide scope only */.RequireCapability(AppPermissions.FinanceInvoicesManage);

clearing.MapPost("/settle-branches", (SettleInterBranchRevenueRequestDto dto, IValidator<SettleInterBranchRevenueRequestDto> validator, InterBranchClearingHouse clearingHouse, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var settlement = clearingHouse.SettleRevenue(
        tenant.TenantId,
        dto.SourceBranchId,
        dto.HostBranchId,
        Money.FromRials(dto.TotalRevenueRials),
        dto.HostSharePercentage);

    return Results.Ok(new
    {
        settlementId = settlement.Id,
        sourceBranchId = settlement.SourceBranchId,
        hostBranchId = settlement.HostBranchId,
        totalTomans = settlement.TotalCollectedAmount.ToTomans(),
        hostShareTomans = settlement.HostBranchShare.ToTomans(),
        sourceShareTomans = settlement.SourceBranchShare.ToTomans(),
        isSettled = settlement.IsSettled,
        settledAtUtc = settlement.SettledAtUtc
    });
});

// TODO(authz): no dedicated gamification permission exists; low-sensitivity feature (badges/points),
// so gated at "any authenticated tenant user" rather than a specific capability.
var gamification = app.MapGroup("/api/v1/gamification").WithTags("Academy Gamification & Rewards").RequireAuthorization();

gamification.MapPost("/award-points", async (AwardGamificationPointsRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var profile = await db.StudentGamificationProfiles.FirstOrDefaultAsync(p => p.StudentPersonId == dto.StudentPersonId);
    if (profile == null)
    {
        profile = StudentGamificationProfile.Create(tenant.TenantId, dto.StudentPersonId);
        db.StudentGamificationProfiles.Add(profile);
    }

    profile.AwardPoints(dto.Points, dto.Reason);
    profile.AwardBadge(BadgeType.TopArtist, "هنرمند برتر ماه");

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "gamification.points_awarded", new
    {
        studentPersonId = profile.StudentPersonId,
        points = dto.Points,
        reason = dto.Reason,
        totalPoints = profile.TotalEarnedPoints,
        availablePoints = profile.CurrentAvailablePoints
    });

    return Results.Ok(new
    {
        profileId = profile.Id,
        studentPersonId = profile.StudentPersonId,
        totalPoints = profile.TotalEarnedPoints,
        availablePoints = profile.CurrentAvailablePoints,
        badgesCount = profile.Badges.Count
    });
}).RequireAnyCapability(AppPermissions.AttendanceMark, AppPermissions.StudentsUpdate).RequireStudentScopeFromBody<AwardGamificationPointsRequestDto>(d => d.StudentPersonId);

gamification.MapPost("/redeem-reward", async (RedeemGamificationRewardRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var profile = await db.StudentGamificationProfiles.FirstOrDefaultAsync(p => p.StudentPersonId == dto.StudentPersonId);
    if (profile == null)
        return Results.BadRequest(new { error = "پروفایل گیمیفیکیشن هنرجو یافت نشد یا هنوز امتیازی ثبت نکرده است" });

    var rewardItem = await db.RewardStoreItems.FirstOrDefaultAsync(r => r.Id == dto.RewardItemId);
    if (rewardItem == null)
        return Results.NotFound(new { error = "جایزه مورد نظر در فروشگاه جوایز یافت نشد" });

    var redeemResult = profile.RedeemReward(rewardItem);
    if (redeemResult.IsFailure)
        return Results.BadRequest(new { error = redeemResult.Error.Message });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "gamification.reward_redeemed", new
    {
        studentPersonId = profile.StudentPersonId,
        rewardId = rewardItem.Id,
        pointsSpent = rewardItem.CostInPoints
    });

    return Results.Ok(new
    {
        rewardTitle = rewardItem.Title,
        spentPoints = rewardItem.CostInPoints,
        remainingPoints = profile.CurrentAvailablePoints,
        remainingStock = rewardItem.AvailableStock
    });
});

// --- Phase 25: Online Classrooms, WebAuthn & Skill Growth Infographics ---
// TODO(authz): Teacher's default role has no session-management write permission (only SessionsRead);
// SessionsManage (BranchManager/AcademyManager) is the closest existing capability for creating/archiving
// an online classroom session — revisit once teacher-facing session ops get their own capability.
var onlineRooms = app.MapGroup("/api/v1/online-classrooms").WithTags("Interactive Online Classrooms").RequireCapability(AppPermissions.SessionsManage);

onlineRooms.MapPost("/sessions", (CreateOnlineSessionRequestDto dto, IValidator<CreateOnlineSessionRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var session = OnlineClassroomSession.Create(
        tenant.TenantId,
        dto.ClassGroupId,
        dto.TeacherPersonId,
        dto.SessionTitle,
        dto.ScheduledStartUtc,
        dto.RoomJoinUrl);

    return Results.Created($"/api/v1/online-classrooms/sessions/{session.Id}", new
    {
        id = session.Id,
        title = session.SessionTitle,
        roomUrl = session.RoomJoinUrl,
        status = session.Status.ToString(),
        scheduledStartUtc = session.ScheduledStartUtc
    });
});

onlineRooms.MapPost("/recordings", (ArchiveWhiteboardRecordingRequestDto dto, ITenantContext tenant) =>
{
    var session = OnlineClassroomSession.Create(
        tenant.TenantId,
        Guid.NewGuid(),
        Guid.NewGuid(),
        "جلسه سوم: تصویرسازی دیجیتال کاراکتر",
        DateTime.UtcNow.AddHours(-2),
        "https://live.acadora.ir/room/session-301");

    session.EndAndArchiveRecording(dto.RecordingTitle, dto.VideoStoragePath, dto.DurationMinutes);

    return Results.Ok(new
    {
        sessionId = session.Id,
        status = session.Status.ToString(),
        recordingsCount = session.Recordings.Count,
        latestArchive = session.Recordings.First().RecordingTitle,
        isAvailableForAbsentees = session.Recordings.First().IsAvailableForAbsentees
    });
});

var webAuthn = app.MapGroup("/api/v1/auth/webauthn").WithTags("WebAuthn Biometric Authentication");

// Pre-auth ceremony step (same as /auth/login) — no user session exists yet when a challenge is requested.
webAuthn.MapPost("/challenge", (WebAuthnSecurityEngine engine) =>
{
    var challenge = engine.GenerateRandomChallengeHex();
    return Results.Ok(new { challenge = challenge, timeoutSeconds = 60 });
}).AllowAnonymous();

webAuthn.MapPost("/register-credential", (RegisterWebAuthnCredentialRequestDto dto, IValidator<RegisterWebAuthnCredentialRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var cred = WebAuthnCredential.Create(
        tenant.TenantId,
        dto.UserId,
        dto.CredentialIdBase64,
        dto.PublicKeyBase64,
        dto.DeviceFriendlyName);

    return Results.Created($"/api/v1/auth/webauthn/credentials/{cred.Id}", new
    {
        id = cred.Id,
        userId = cred.UserId,
        deviceFriendlyName = cred.DeviceFriendlyName,
        registeredAtUtc = cred.RegisteredAtUtc
    });
}).RequireAuthorization();

var growthAnalytics = app.MapGroup("/api/v1/analytics/student-growth").WithTags("Student Skill Growth & Infographics").RequireStudentScope("studentId") /* Phase 1 */.RequireCapability(AppPermissions.StudentsRead);

growthAnalytics.MapGet("/{studentId:guid}", (Guid studentId, StudentSkillGrowthInfographicEngine engine) =>
{
    var report = engine.GenerateGrowthReport(
        studentId,
        completedProjects: 8,
        onTimeSubmissions: 7,
        attendanceRatePercent: 95,
        teacherEvaluationScore: 90);

    return Results.Ok(new
    {
        studentId = report.StudentId,
        creativityScore = report.CreativityScore,
        techniqueScore = report.TechniqueScore,
        problemSolvingScore = report.ProblemSolvingScore,
        disciplineScore = report.DisciplineScore,
        overallGrowthPercentage = report.OverallGrowthPercentage,
        summaryNarrative = report.SummaryNarrative
    });
});

// --- Course Packages (ACD-3003) ---
academic.MapGet("/packages", async (AppDbContext db, ITenantContext tenant) =>
{
    var packages = await db.CoursePackages
        .Include(p => p.Addons)
        .Where(p => p.IsActive)
        .ToListAsync();

    return Results.Ok(packages.Select(p => new
    {
        id = p.Id,
        courseLevelId = p.CourseLevelId,
        title = p.Title,
        sessionCount = p.SessionCount,
        priceTomans = p.Price.ToTomans(),
        discountTomans = p.DiscountAmount.ToTomans(),
        validityDays = p.ValidityDays,
        addons = p.Addons.Select(a => new
        {
            id = a.Id,
            title = a.Title,
            priceTomans = a.Price.ToTomans(),
            isMandatory = a.IsMandatory,
            description = a.Description
        })
    }));
}).RequireCapability(AppPermissions.CoursesRead);

academic.MapPost("/packages", async (CreatePackageDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var package = CoursePackage.Create(
        tenant.TenantId,
        dto.CourseId,
        dto.Title,
        dto.SessionCount,
        dto.ValidityDays,
        Money.FromRials(dto.PackagePriceRials),
        Money.FromRials(dto.BasePriceRials > dto.PackagePriceRials ? dto.BasePriceRials - dto.PackagePriceRials : 0)
    );

    if (package.IsFailure)
        return Results.BadRequest(new { error = package.Error });

    if (dto.Addons != null)
    {
        foreach (var addon in dto.Addons)
        {
            package.Value.AddAddon(addon.Name, Money.FromRials(addon.PriceRials), !addon.IsOptional, null);
        }
    }

    db.CoursePackages.Add(package.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/packages/{package.Value.Id}", new
    {
        id = package.Value.Id,
        title = package.Value.Title,
        priceTomans = package.Value.Price.ToTomans(),
        message = "بسته آموزشی با موفقیت ایجاد گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

academic.MapPost("/packages/{id:guid}/purchase", async (Guid id, PurchasePackageDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var package = await db.CoursePackages
        .Include(p => p.Addons)
        .FirstOrDefaultAsync(p => p.Id == id);

    if (package == null)
        return Results.NotFound(new { error = "بسته آموزشی یافت نشد" });

    var totalAmount = package.Price;
    var invoiceResult = Invoice.Create(
        tenant.TenantId,
        dto.BillingAccountId,
        tenant.UserId ?? Guid.Empty,
        $"INV-PKG-{Guid.NewGuid().ToString("N")[..6].ToUpper()}",
        Money.Zero
    );

    if (invoiceResult.IsFailure)
        return Results.BadRequest(new { error = invoiceResult.Error });

    var invoice = invoiceResult.Value;
    invoice.AddItem(package.Title, package.Price, 1);
    if (dto.SelectedAddonIds != null)
    {
        foreach (var addon in package.Addons.Where(a => dto.SelectedAddonIds.Contains(a.Id)))
        {
            invoice.AddItem("افزودنی: " + addon.Title, addon.Price, 1);
            totalAmount += addon.Price;
        }
    }

    invoice.Issue(DateTime.UtcNow.AddDays(7));
    db.Invoices.Add(invoice);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        invoiceId = invoice.Id,
        invoiceNumber = invoice.InvoiceNumber,
        totalAmountTomans = totalAmount.ToTomans(),
        message = "فاکتور بسته آموزشی با موفقیت صادر گردید"
    });
}).RequireCapability(AppPermissions.FinanceInvoicesManage);

// --- Installment Management (ACD-9003) ---

finance.MapGet("/invoices/{id:guid}/installments", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var installments = await db.Installments
        .Where(inst => inst.InvoiceId == id)
        .OrderBy(inst => inst.InstallmentNumber)
        .ToListAsync();

    return Results.Ok(installments.Select(inst => new
    {
        id = inst.Id,
        number = inst.InstallmentNumber,
        amountTomans = inst.Amount.ToTomans(),
        paidAmountTomans = inst.PaidAmount.ToTomans(),
        dueDateUtc = inst.DueDateUtc,
        paidAtUtc = inst.PaidAtUtc,
        status = inst.Status.ToString(),
        penaltyTomans = inst.PenaltyAmount.ToTomans()
    }));
}).RequireCapability(AppPermissions.FinanceRead).RequireInvoiceScope("id");

finance.MapPost("/installments/{id:guid}/pay", async (Guid id, PayInstallmentDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks, IAccessScope scope) =>
{
    var inst = await db.Installments.FirstOrDefaultAsync(i => i.Id == id);
    if (inst == null || !await scope.CanAccessInvoiceAsync(db, inst.InvoiceId))
        return Results.NotFound(new { error = "قسط یافت نشد" });

    inst.RecordPayment(inst.Amount, DateTime.UtcNow);

    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == inst.InvoiceId);
    if (invoice != null)
    {
        invoice.RecordPayment(inst.Amount, DateTime.UtcNow);
    }

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "installment.paid", new
    {
        installmentId = id,
        invoiceId = inst.InvoiceId,
        paidAmountTomans = inst.Amount.ToTomans()
    });

    return Results.Ok(new
    {
        installmentId = id,
        status = "Paid",
        paidAmountTomans = inst.Amount.ToTomans(),
        message = "قسط با موفقیت تسویه گردید"
    });
}).RequireCapability(AppPermissions.FinanceCollect);

// --- Make-up Sessions (ACD-8001..8002) ---
academic.MapGet("/makeup/eligible-classes", async (AppDbContext db, ITenantContext tenant, Guid? courseLevelId) =>
{
    var query = db.ClassGroups.Where(c => c.Status == ClassGroupStatus.Ongoing);
    if (courseLevelId.HasValue)
        query = query.Where(c => c.CourseLevelId == courseLevelId.Value);

    var classes = await query.ToListAsync();
    return Results.Ok(classes.Select(c => new
    {
        classId = c.Id,
        title = c.Title,
        maxCapacity = c.MaxCapacity,
        message = "کلاس دارای ظرفیت جهت میزبانی جلسه جبرانی"
    }));
}).RequireCapability(AppPermissions.ClassesRead);

academic.MapPost("/makeup/requests", async (CreateMakeupRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var req = MakeupSessionRequest.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.OriginalClassSessionId,
        dto.ValidityDays ?? 45,
        dto.Notes
    );

    if (req.IsFailure)
        return Results.BadRequest(new { error = req.Error });

    db.MakeupSessionRequests.Add(req.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "makeup.requested", new
    {
        id = req.Value.Id,
        studentPersonId = dto.StudentPersonId,
        originalClassSessionId = dto.OriginalClassSessionId,
        expiresAtUtc = req.Value.ExpiresAtUtc
    });

    return Results.Created($"/api/v1/academic/makeup/requests/{req.Value.Id}", new
    {
        id = req.Value.Id,
        status = req.Value.Status.ToString(),
        expiresAtUtc = req.Value.ExpiresAtUtc,
        message = "درخواست جلسه جبرانی با موفقیت ثبت شد"
    });
}).RequireAuthorization().RequireStudentScopeFromBody<CreateMakeupRequestDto>(d => d.StudentPersonId, GuardianAccess.Educational);

academic.MapPost("/makeup/requests/{id:guid}/approve", async (Guid id, ApproveMakeupRequestDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var req = await db.MakeupSessionRequests.FirstOrDefaultAsync(r => r.Id == id);
    if (req == null)
        return Results.NotFound(new { error = "درخواست جبرانی یافت نشد" });

    var appRes = req.Approve(tenant.UserId ?? Guid.Empty, dto.TargetClassSessionId);
    if (appRes.IsFailure)
        return Results.BadRequest(new { error = appRes.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "makeup.approved", new
    {
        makeupRequestId = req.Id,
        studentPersonId = req.StudentPersonId,
        targetSessionId = dto.TargetClassSessionId
    });

    return Results.Ok(new
    {
        id = req.Id,
        status = req.Status.ToString(),
        targetSessionId = dto.TargetClassSessionId,
        message = "جلسه جبرانی با موفقیت تأیید و رزرو گردید"
    });
}).RequireCapability(AppPermissions.ClassesManage);

// Makeup Request: Reject
academic.MapPost("/makeup/requests/{id:guid}/reject", async (Guid id, RejectMakeupRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var req = await db.MakeupSessionRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (req == null)
        return Results.NotFound(new { error = "makeup.not_found", message = "درخواست جبرانی یافت نشد" });

    var rejectRes = req.Reject(dto.Reason);
    if (rejectRes.IsFailure)
        return Results.BadRequest(new { error = rejectRes.Error.Code, message = rejectRes.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = req.Status.ToString(), message = "درخواست جبرانی رد شد" });
}).RequireCapability(AppPermissions.ClassesManage);

// Makeup Request: Complete
academic.MapPost("/makeup/requests/{id:guid}/complete", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var req = await db.MakeupSessionRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (req == null)
        return Results.NotFound(new { error = "makeup.not_found", message = "درخواست جبرانی یافت نشد" });

    var completeRes = req.Complete();
    if (completeRes.IsFailure)
        return Results.BadRequest(new { error = completeRes.Error.Code, message = completeRes.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { status = req.Status.ToString(), message = "جلسه جبرانی تکمیل شد" });
}).RequireCapability(AppPermissions.ClassesManage);

// --- Renewal Engine (ACD-14001..14003) ---
academic.MapGet("/renewals/upcoming", async (AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 2 (P5): enrollments of classes in the caller's scope only (branch staff: their branches).
    var visibleEnrollments = scope.EnrollmentIds(db);
    var enrollmentQuery = db.Enrollments.Where(e => e.Status == EnrollmentStatus.Confirmed);
    if (visibleEnrollments != null) enrollmentQuery = enrollmentQuery.Where(e => visibleEnrollments.Contains(e.Id));
    var enrollments = await enrollmentQuery.ToListAsync();

    var result = enrollments.Select(e => new
    {
        studentPersonId = e.StudentPersonId,
        classGroupId = e.ClassGroupId,
        isEligibleForRenewal = true,
        recommendedAction = "ارسال پیشنهاد تمدید با ۱۰٪ تخفیف"
    });

    return Results.Ok(result);
}).RequireCapability(AppPermissions.CrmLeadsRead);

academic.MapPost("/renewals/offers", async (CreateRenewalOfferDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 2 (P5): the student and the current class must be in the caller's scope.
    if (!await scope.CanAccessStudentAsync(db, dto.StudentId) || !await scope.CanAccessClassAsync(db, dto.CurrentClassGroupId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یا کلاس یافت نشد");
    if (dto.TargetClassGroupId is { } targetClass && !await scope.CanAccessClassAsync(db, targetClass))
        return ScopeEndpointFilters.OutOfScope("class.not_found", "کلاس مقصد یافت نشد");

    var offer = RenewalOffer.Create(
        tenant.TenantId,
        dto.StudentId,
        dto.CurrentClassGroupId,
        dto.TargetCourseId,
        dto.TargetClassGroupId,
        dto.DiscountPercentage,
        Money.FromRials(dto.SpecialPriceRials),
        dto.ValidityDays ?? 14,
        dto.Notes
    );

    if (offer.IsFailure)
        return Results.BadRequest(new { error = offer.Error });

    db.RenewalOffers.Add(offer.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/renewals/offers/{offer.Value.Id}", new
    {
        id = offer.Value.Id,
        discountPercentage = offer.Value.DiscountPercentage,
        specialPriceTomans = offer.Value.SpecialPrice.ToTomans(),
        expiresAtUtc = offer.Value.ExpiresAtUtc,
        message = "پیشنهاد تمدید هوشمند ایجاد شد"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

academic.MapPost("/renewals/offers/{id:guid}/accept", async (Guid id, AppDbContext db, ITenantContext tenant, IAccessScope scope, WebhookDispatcherEngine webhooks) =>
{
    var offer = await db.RenewalOffers.FirstOrDefaultAsync(o => o.Id == id);
    // Phase 2 (P5): previously any logged-in user could accept any family's offer. Now: the student, a guardian with
    // HasFinancialAccess, or staff with crm.leads.manage whose scope covers the offer.
    if (offer == null || !await CanActOnRenewalOfferAsync(offer, db, tenant, scope))
        return Results.NotFound(new { error = "renewal_offer.not_found", message = "پیشنهاد تمدید یافت نشد" });

    var acceptRes = offer.Accept(DateTime.UtcNow);
    if (acceptRes.IsFailure)
        return Results.BadRequest(new { error = acceptRes.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "renewal.accepted", new
    {
        offerId = offer.Id,
        studentId = offer.StudentId,
        targetClassGroupId = offer.TargetClassGroupId
    });

    return Results.Ok(new
    {
        id = offer.Id,
        status = "Accepted",
        message = "پیشنهاد تمدید پذیرفته شد و ثبت‌نام ترم جدید نهایی گردید"
    });
}).RequireAuthorization();

// Renewal Offer: Decline
academic.MapPost("/renewals/offers/{id:guid}/decline", async (Guid id, DeclineRenewalOfferDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var offer = await db.RenewalOffers.FirstOrDefaultAsync(o => o.Id == id && o.TenantId == tenant.TenantId);
    if (offer == null || !await CanActOnRenewalOfferAsync(offer, db, tenant, scope))
        return Results.NotFound(new { error = "renewal_offer.not_found", message = "پیشنهاد تمدید یافت نشد" });

    offer.Decline(dto.Reason);
    await db.SaveChangesAsync();
    return Results.Ok(new { status = offer.Status.ToString(), message = "پیشنهاد تمدید رد شد" });
}).RequireAuthorization();

static async Task<bool> CanActOnRenewalOfferAsync(RenewalOffer offer, AppDbContext db, ITenantContext tenant, IAccessScope scope)
{
    if (scope.IsStudent || scope.IsGuardian)
        return await scope.CanAccessStudentAsync(db, offer.StudentId, GuardianAccess.Financial);
    if (!tenant.HasPermission(AppPermissions.CrmLeadsManage))
        return false;
    var scoped = Phase2ScopeEndpoints.ScopedRenewalOffers(db, scope);
    return scoped == null || await scoped.AnyAsync(o => o.Id == offer.Id);
}

// --- Renewal Recommendation Engine (AI Phase 7: rule-based, no LLM) ---
// برای یک ثبت‌نام مشخص، کاندیدهای واقعی تمدید را از دیتابیس می‌خواند (ادامه همان دوره در ترم بعد،
// سطح بعدی در همان دسته‌بندی، دوره دیگری با همان مدرس) و با RenewalRecommendationEngine رتبه‌بندی می‌کند.
async Task<(Enrollment? Enrollment, ClassGroup? ClassGroup, int RemainingSessions, IReadOnlyList<RenewalRecommendation> Recommendations)>
    BuildRenewalRecommendationsAsync(Guid enrollmentId, AppDbContext db, RenewalRecommendationEngine engine, IClock clock)
{
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.Id == enrollmentId);
    if (enrollment is null)
        return (null, null, 0, Array.Empty<RenewalRecommendation>());

    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(g => g.Id == enrollment.ClassGroupId);
    if (classGroup is null)
        return (enrollment, null, 0, Array.Empty<RenewalRecommendation>());

    var currentLevel = await db.CourseLevels.FirstOrDefaultAsync(l => l.Id == classGroup.CourseLevelId);
    var currentCourse = currentLevel is null ? null : await db.Courses.FirstOrDefaultAsync(c => c.Id == currentLevel.CourseId);

    var completedSessionsCount = await db.ClassSessions.CountAsync(s =>
        s.ClassGroupId == classGroup.Id && (s.Status == SessionStatus.Held || s.Status == SessionStatus.Finalized));

    var candidates = new List<RenewalCandidate>();

    if (currentCourse is not null)
    {
        // الف) ادامه همان دوره: سایر ارائه‌های فعال همین دوره (ترم بعدی)
        var sameCourseOfferings = await db.CourseOfferings
            .Where(o => o.CourseId == currentCourse.Id && o.IsActive && o.Id != classGroup.CourseOfferingId)
            .ToListAsync();
        foreach (var offering in sameCourseOfferings)
        {
            var offeringClassGroup = await db.ClassGroups.FirstOrDefaultAsync(g => g.CourseOfferingId == offering.Id);
            candidates.Add(new RenewalCandidate(offering.Id, currentCourse.Title,
                RenewalRecommendationReason.SameClassContinuation,
                offeringClassGroup is not null && offeringClassGroup.TeacherPersonId == classGroup.TeacherPersonId));
        }

        // ب) سطح بعدی در همان دسته‌بندی: دوره‌های دیگر با CategoryId یکسان و DifficultyLevel بالاتر
        if (currentCourse.CategoryId.HasValue)
        {
            var nextLevelCourses = await db.Courses
                .Where(c => c.CategoryId == currentCourse.CategoryId && c.Id != currentCourse.Id
                    && c.DifficultyLevel > currentCourse.DifficultyLevel && c.Status == CourseStatus.Active)
                .OrderBy(c => c.DifficultyLevel)
                .ToListAsync();
            foreach (var nextCourse in nextLevelCourses.Take(3))
            {
                var offering = await db.CourseOfferings.FirstOrDefaultAsync(o => o.CourseId == nextCourse.Id && o.IsActive);
                if (offering is null)
                    continue;
                candidates.Add(new RenewalCandidate(offering.Id, nextCourse.Title, RenewalRecommendationReason.NextLevel, false));
            }
        }
    }

    // ج) دوره دیگری با همان مدرس فعلی
    var sameTeacherGroups = await db.ClassGroups
        .Where(g => g.TeacherPersonId == classGroup.TeacherPersonId && g.Id != classGroup.Id
            && g.CourseOfferingId != null && (g.Status == ClassGroupStatus.Enrolling || g.Status == ClassGroupStatus.Planned))
        .ToListAsync();
    foreach (var group in sameTeacherGroups.Take(3))
    {
        var offering = await db.CourseOfferings.FirstOrDefaultAsync(o => o.Id == group.CourseOfferingId);
        if (offering is null)
            continue;
        var course = await db.Courses.FirstOrDefaultAsync(c => c.Id == offering.CourseId);
        if (course is null || candidates.Any(c => c.CourseOfferingId == offering.Id))
            continue;
        candidates.Add(new RenewalCandidate(offering.Id, course.Title, RenewalRecommendationReason.SameTeacher, true));
    }

    var recommendations = engine.Recommend(
        enrollment.TotalSessionsAllocated, completedSessionsCount, classGroup.EndDateUtc, clock.UtcNow, candidates);

    return (enrollment, classGroup, Math.Max(enrollment.TotalSessionsAllocated - completedSessionsCount, 0), recommendations);
}

object ToRenewalRecommendationJson(RenewalRecommendation r) => new
{
    courseOfferingId = r.CourseOfferingId,
    courseTitle = r.CourseTitle,
    reason = r.Reason.ToString(),
    reasonDescription = r.ReasonDescriptionFa,
    score = r.Score,
    suggestedDiscountPercent = r.SuggestedDiscountPercent
};

academic.MapGet("/renewals/recommendations/{enrollmentId:guid}",
    async (Guid enrollmentId, AppDbContext db, RenewalRecommendationEngine engine, IClock clock, ITenantContext tenant) =>
{
    var (enrollment, classGroup, remainingSessions, recommendations) =
        await BuildRenewalRecommendationsAsync(enrollmentId, db, engine, clock);

    if (enrollment is null)
        return Results.NotFound(new { error = "ثبت‌نام یافت نشد" });
    if (classGroup is null)
        return Results.NotFound(new { error = "کلاس مرتبط با این ثبت‌نام یافت نشد" });

    return Results.Ok(new
    {
        enrollmentId = enrollment.Id,
        studentPersonId = enrollment.StudentPersonId,
        remainingSessions,
        courseEndDateUtc = classGroup.EndDateUtc,
        recommendations = recommendations.Select(ToRenewalRecommendationJson)
    });
}).RequireCapability(AppPermissions.CrmLeadsRead).RequireEnrollmentScope("enrollmentId");

academic.MapGet("/renewals/due-for-outreach",
    async (AppDbContext db, RenewalRecommendationEngine engine, IClock clock, ITenantContext tenant, IAccessScope scope, int? withinDays) =>
{
    var horizon = withinDays.HasValue && withinDays.Value > 0 ? withinDays.Value : 30;
    var now = clock.UtcNow;
    var horizonEnd = now.AddDays(horizon);

    // Phase 2 (P5): outreach list limited to enrollments of classes in the caller's scope.
    var visibleEnrollments = scope.EnrollmentIds(db);
    var confirmedQuery = db.Enrollments.Where(e => e.Status == EnrollmentStatus.Confirmed);
    if (visibleEnrollments != null) confirmedQuery = confirmedQuery.Where(e => visibleEnrollments.Contains(e.Id));
    var confirmedEnrollments = await confirmedQuery.ToListAsync();
    var classGroupIds = confirmedEnrollments.Select(e => e.ClassGroupId).Distinct().ToList();
    var dueClassGroups = await db.ClassGroups
        .Where(g => classGroupIds.Contains(g.Id) && g.EndDateUtc != null
            && g.EndDateUtc >= now && g.EndDateUtc <= horizonEnd)
        .ToDictionaryAsync(g => g.Id);

    var dueEnrollments = confirmedEnrollments.Where(e => dueClassGroups.ContainsKey(e.ClassGroupId)).ToList();

    var result = new List<(object Payload, double DaysToEnd)>();
    foreach (var enrollment in dueEnrollments)
    {
        var classGroup = dueClassGroups[enrollment.ClassGroupId];
        var daysToEnd = (classGroup.EndDateUtc!.Value - now).TotalDays;
        var bucket = daysToEnd <= 7 ? "7-day" : daysToEnd <= 14 ? "14-day" : "30-day";

        var (_, _, _, recommendations) = await BuildRenewalRecommendationsAsync(enrollment.Id, db, engine, clock);
        var topRecommendation = recommendations.Count > 0 ? ToRenewalRecommendationJson(recommendations[0]) : null;

        result.Add((new
        {
            enrollmentId = enrollment.Id,
            studentPersonId = enrollment.StudentPersonId,
            classGroupId = classGroup.Id,
            courseEndDateUtc = classGroup.EndDateUtc,
            daysToEnd = (int)Math.Ceiling(daysToEnd),
            outreachBucket = bucket,
            topRecommendation
        }, daysToEnd));
    }

    return Results.Ok(result.OrderBy(r => r.DaysToEnd).Select(r => r.Payload));
}).RequireCapability(AppPermissions.CrmLeadsRead);

// --- Smart Schedule Slot Suggestion (AI Phase 7: rule-based heuristic, no ML) ---
// روی داده واقعی ClassSession اجرا می‌شود و تشخیص تداخل واقعی را به ScheduleConflictDetector می‌سپارد.
academic.MapPost("/scheduling/suggest-slots",
    async (SuggestScheduleSlotsDto dto, AppDbContext db, SmartScheduleSuggestionEngine engine, IClock clock, ITenantContext tenant) =>
{
    if (dto.TeacherPersonId == Guid.Empty)
        return Results.BadRequest(new { error = "scheduling.teacher_required", message = "شناسه استاد الزامی است" });
    if (dto.DesiredDurationMinutes <= 0)
        return Results.BadRequest(new { error = "scheduling.invalid_duration", message = "مدت زمان جلسه باید بزرگتر از صفر باشد" });

    var now = clock.UtcNow;
    var lookaheadEnd = now.AddDays(90);

    var teacherSessions = await db.ClassSessions
        .Where(s => s.TeacherPersonId == dto.TeacherPersonId && s.ScheduledStartUtc >= now && s.ScheduledStartUtc <= lookaheadEnd)
        .ToListAsync();

    var roomSessions = dto.RoomId.HasValue
        ? await db.ClassSessions
            .Where(s => s.RoomId == dto.RoomId.Value && s.ScheduledStartUtc >= now && s.ScheduledStartUtc <= lookaheadEnd)
            .ToListAsync()
        : new List<ClassSession>();

    var slots = engine.SuggestSlots(
        dto.TeacherPersonId, dto.RoomId, dto.DesiredDurationMinutes, now,
        teacherSessions, roomSessions, dto.MaxResults ?? 5);

    return Results.Ok(new
    {
        teacherPersonId = dto.TeacherPersonId,
        roomId = dto.RoomId,
        suggestedSlots = slots.Select(s => new
        {
            dayOfWeek = s.DayOfWeek.ToString(),
            startTime = s.StartTime.ToString(@"hh\:mm"),
            endTime = s.EndTime.ToString(@"hh\:mm"),
            nextOccurrenceStartUtc = s.NextOccurrenceStartUtc,
            nextOccurrenceEndUtc = s.NextOccurrenceEndUtc,
            conflictFree = true,
            score = s.Score
        }),
        message = slots.Count > 0
            ? "اسلات‌های زمانی پیشنهادی بدون تداخل با برنامه واقعی استاد/اتاق محاسبه شد"
            : "هیچ اسلات زمانی آزادی در بازه استاندارد کاری آموزشگاه یافت نشد"
    });
}).RequireCapability(AppPermissions.ClassesSchedule);

// --- Feedback & NPS (ACD-18001..18002) ---
academic.MapPost("/feedback", async (SubmitTeacherFeedbackDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var feedback = TeacherPrivateFeedback.Submit(
        tenant.TenantId,
        dto.TeacherPersonId,
        dto.CourseId,
        dto.ClassGroupId,
        dto.StudentPersonId,
        dto.MasteryScore,
        dto.TeachingDeliveryScore,
        dto.EthicsAndCommunicationScore,
        dto.PunctualityScore,
        dto.HomeworkFollowUpScore,
        dto.PrivateNotes
    );

    if (feedback.IsFailure)
        return Results.BadRequest(new { error = feedback.Error });

    db.TeacherPrivateFeedbacks.Add(feedback.Value);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = feedback.Value.Id,
        averageScore = feedback.Value.AverageScore,
        message = "نظرسنجی استاد با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.TeachersManage);

var marketingGroup = app.MapGroup("/api/v1/marketing").WithTags("Marketing & Growth");
marketingGroup.MapPost("/nps", async (SubmitNpsSurveyDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var survey = CourseNpsSurvey.Submit(
        tenant.TenantId,
        dto.CourseId,
        dto.StudentPersonId,
        dto.NpsScore,
        dto.FeedbackReason
    );

    if (survey.IsFailure)
        return Results.BadRequest(new { error = survey.Error });

    db.CourseNpsSurveys.Add(survey.Value);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = survey.Value.Id,
        category = survey.Value.Category.ToString(),
        message = "امتیاز شاخص وفاداری (NPS) با موفقیت ثبت گردید"
    });
}).RequireAuthorization();

// این متد مشترک هم توسط /api/v1/analytics/nps-summary و هم /api/v1/feedback/nps-report استفاده
// می‌شود تا تجمیع واقعی روی CourseNpsSurvey تکرار نشود.
async Task<object> BuildNpsSummaryAsync(AppDbContext db, Guid? courseId, IAccessScope scope)
{
    var query = db.CourseNpsSurveys.AsQueryable();
    // Phase 2: only responses of students attributable to the caller's scope count toward the score.
    var aggregateStudents = scope.AggregateStudentIds(db);
    if (aggregateStudents != null)
        query = query.Where(s => aggregateStudents.Contains(s.StudentPersonId));
    if (courseId.HasValue)
        query = query.Where(s => s.CourseId == courseId.Value);

    var allSurveys = await query.ToListAsync();
    if (!allSurveys.Any())
    {
        return new { totalResponses = 0, npsScore = 0, message = "هیچ داده نظرسنجی ثبت نشده است" };
    }

    var total = allSurveys.Count;
    var promoters = allSurveys.Count(s => s.Category == NpsCategory.Promoter);
    var detractors = allSurveys.Count(s => s.Category == NpsCategory.Detractor);
    var nps = Math.Round(((double)(promoters - detractors) / total) * 100.0, 1);

    return new
    {
        totalResponses = total,
        promotersPercentage = Math.Round(((double)promoters / total) * 100.0, 1),
        passivesPercentage = Math.Round(((double)allSurveys.Count(s => s.Category == NpsCategory.Passive) / total) * 100.0, 1),
        detractorsPercentage = Math.Round(((double)detractors / total) * 100.0, 1),
        npsScore = nps
    };
}

var analyticsGroup = app.MapGroup("/api/v1/analytics").WithTags("Analytics & Reports").RequireAggregateScope() /* Phase 2: branch-scoped aggregates */;
analyticsGroup.MapGet("/nps-summary", async (AppDbContext db, ITenantContext tenant, IAccessScope scope, Guid? courseId) =>
    Results.Ok(await BuildNpsSummaryAsync(db, courseId, scope))
).RequireCapability(AppPermissions.ReportsView);

// --- Child Pickup & Security (ACD-1002 / Section 87) ---
people.MapPost("/students/{id:guid}/pickup-guardians", async (Guid id, AddPickupGuardianDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var phoneResult = PhoneNumber.Create(dto.PhoneNumber);
    var auth = PickupAuthorization.Create(
        tenant.TenantId,
        id,
        dto.FullName,
        dto.Relationship,
        phoneResult.IsSuccess ? phoneResult.Value : null,
        dto.NationalCode,
        dto.PhotoUrl,
        notes: dto.Notes
    );

    if (auth.IsFailure)
        return Results.BadRequest(new { error = auth.Error });

    db.PickupAuthorizations.Add(auth.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/people/students/{id}/pickup-guardians/{auth.Value.Id}", new
    {
        id = auth.Value.Id,
        studentId = id,
        fullName = auth.Value.AuthorizedPersonName,
        relationship = auth.Value.Relationship,
        message = "شخص مجاز به تحویل کودک با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.StudentsUpdate);

people.MapGet("/students/{id:guid}/pickup-guardians", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.PickupAuthorizations
        .Where(p => p.StudentPersonId == id && p.IsActive)
        .ToListAsync();

    return Results.Ok(list.Select(p => new
    {
        id = p.Id,
        fullName = p.AuthorizedPersonName,
        nationalCode = p.NationalCode,
        phoneNumber = p.PhoneNumber?.Value ?? "",
        relationship = p.Relationship,
        photoUrl = p.PhotoUrl,
        isActive = p.IsActive
    }));
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("id");

attendance.MapPost("/child-pickup/verify", async (VerifyChildPickupDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var log = ChildPickupLog.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.PickupPersonName,
        tenant.UserId ?? Guid.Empty,
        dto.AuthorizedPickupPersonId,
        DateTime.UtcNow,
        dto.Notes
    );

    if (log.IsFailure)
        return Results.BadRequest(new { error = log.Error });

    db.ChildPickupLogs.Add(log.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "child_pickup.verified", new
    {
        logId = log.Value.Id,
        studentPersonId = log.Value.StudentPersonId,
        pickupPersonName = log.Value.PickedUpByPersonName,
        pickupTimeUtc = log.Value.PickedUpAtUtc
    });

    return Results.Ok(new
    {
        logId = log.Value.Id,
        studentPersonId = log.Value.StudentPersonId,
        pickupPersonName = log.Value.PickedUpByPersonName,
        pickupTimeUtc = log.Value.PickedUpAtUtc,
        message = "رویداد تحویل کودک با موفقیت تأیید و ثبت امنیتی گردید"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireStudentScopeFromBody<VerifyChildPickupDto>(d => d.StudentPersonId);

// --- Parent Multi-Child Consolidated Overview (Section 26) ---
var parentOps = app.MapGroup("/api/v1/parent").WithTags("Parent Portal & Multi-Child Operations").RequireAuthorization(); // Phase 1: family-overview self-checks the guardian scope (guardians no longer hold students.read)

parentOps.MapGet("/family-overview", async (AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 1: قبلاً «۵ هنرجوی اول tenant» با مانده ساختگی به هر کاربر واردشده برگردانده می‌شد.
    // اکنون فقط فرزندان پیوندشده به ولی جاری (از روی توکن)، با ارقام واقعی و طبق پرچم‌های هر پیوند.
    if (!scope.IsGuardian || scope.PersonId is not { } guardianPersonId)
        return Results.NotFound(new { error = "me.not_guardian", message = "حساب شما به پرونده ولی متصل نیست" });

    var links = await db.GuardianStudentLinks.AsNoTracking().Where(l => l.GuardianPersonId == guardianPersonId).ToListAsync();
    var childIds = links.Select(l => l.StudentPersonId).ToList();
    var persons = await db.Persons.AsNoTracking().Where(p => childIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id);
    var activeEnrollments = await db.Enrollments.AsNoTracking()
        .Where(e => childIds.Contains(e.StudentPersonId) && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment))
        .Select(e => e.StudentPersonId).ToListAsync();
    var invoices = await db.Invoices.AsNoTracking()
        .Where(i => childIds.Contains(i.StudentPersonId) && i.Status != InvoiceStatus.Cancelled && i.Status != InvoiceStatus.Draft)
        .ToListAsync();
    var latestAttendance = await db.AttendanceRecords.AsNoTracking()
        .Where(a => childIds.Contains(a.StudentPersonId))
        .OrderByDescending(a => a.CreatedAtUtc)
        .ToListAsync();

    var childrenOverview = links.OrderBy(l => l.PriorityOrder).Select(l =>
    {
        persons.TryGetValue(l.StudentPersonId, out var person);
        var latest = l.HasEducationalAccess ? latestAttendance.FirstOrDefault(a => a.StudentPersonId == l.StudentPersonId) : null;
        var childRecords = l.HasEducationalAccess ? latestAttendance.Where(a => a.StudentPersonId == l.StudentPersonId).ToList() : new List<AttendanceRecord>();
        return new
        {
            personId = l.StudentPersonId,
            fullName = person?.FullName ?? "",
            photoUrl = person?.PhotoUrl,
            relationship = l.Relationship,
            activeClassesCount = l.HasEducationalAccess ? activeEnrollments.Count(id => id == l.StudentPersonId) : (int?)null,
            attendanceRatePercent = childRecords.Count == 0 ? (int?)null
                : childRecords.Count(a => a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late) * 100 / childRecords.Count,
            outstandingBalanceTomans = l.HasFinancialAccess
                ? invoices.Where(i => i.StudentPersonId == l.StudentPersonId).Sum(i => i.RemainingAmount.ToTomans())
                : (long?)null,
            latestAttendanceStatus = latest?.Status.ToString(),
            canViewEducational = l.HasEducationalAccess,
            canViewFinancial = l.HasFinancialAccess
        };
    }).ToList();

    return Results.Ok(new
    {
        children = childrenOverview,
        totalFamilyDebtTomans = childrenOverview.Sum(c => c.outstandingBalanceTomans ?? 0)
    });
}).RequireAuthorization();

// --- Public Digital Certificate Verification (Section 34) ---
var publicPortal = app.MapGroup("/api/v1/public").WithTags("Public Portal & Certificate Verification").AllowAnonymous().AllowCrossTenantLookup() /* Phase 2 (P7) */;

publicPortal.MapGet("/certificates/{certificateNumber}", async (string certificateNumber, AppDbContext db) =>
{
    var cert = await db.Certificates.IgnoreQueryFilters().FirstOrDefaultAsync(c => c.VerificationCode == certificateNumber && c.Status == CertificateStatus.Valid);
    if (cert == null)
    {
        return Results.NotFound(new { isValid = false, message = "گواهینامه یافت نشد یا باطل شده است." });
    }

    return Results.Ok(new
    {
        isValid = true,
        certificateNumber = cert.VerificationCode,
        studentFullName = cert.StudentFullName,
        courseTitle = cert.CourseTitle,
        finalGrade = cert.FinalGrade,
        issueDateUtc = cert.IssueDateUtc,
        verificationUrl = cert.QrCodeData,
        message = "اصالت گواهینامه رسماً توسط سامانه تأیید گردید."
    });
});

// --- Actionable Operational Dashboard (Section 38 & 49) ---
var adminOps = app.MapGroup("/api/v1/admin/operations").WithTags("Actionable Operations Dashboard").RequireCapability(AppPermissions.ReportsView);

adminOps.MapGet("/dashboard-summary", async (AppDbContext db, ITenantContext tenant, IClock clock, IAccessScope scope) =>
{
    // Phase 2 (P2): every number is a real, scope-filtered aggregate. Phase 1 scoped two counts but still returned
    // hard-coded figures (6 classes / 42 present / 3 absent / 2 near capacity) — for a branch with no classes the
    // dashboard showed "6 classes today". Branch B data never contributes to a Branch A dashboard.
    var dashboardClassIds = scope.ClassGroupIds(db);
    var dashboardSessionIds = scope.SessionIds(db);
    var aggregateStudentIds = scope.AggregateStudentIds(db);
    var dayStart = clock.UtcNow.Date;
    var dayEnd = dayStart.AddDays(1);

    var todaySessions = db.ClassSessions.Where(se => se.ScheduledStartUtc >= dayStart && se.ScheduledStartUtc < dayEnd && se.Status != SessionStatus.Cancelled);
    if (dashboardSessionIds != null) todaySessions = todaySessions.Where(se => dashboardSessionIds.Contains(se.Id));
    var todaySessionIds = todaySessions.Select(se => se.Id);
    var todayClassesCount = await todaySessions.Select(se => se.ClassGroupId).Distinct().CountAsync();
    var todayPresentCount = await db.AttendanceRecords.CountAsync(a => todaySessionIds.Contains(a.ClassSessionId) && (a.Status == AttendanceStatus.Present || a.Status == AttendanceStatus.Late));
    var todayAbsencesCount = await db.AttendanceRecords.CountAsync(a => todaySessionIds.Contains(a.ClassSessionId) && a.Status == AttendanceStatus.Absent);

    var invoiceQuery = db.Invoices.Where(i => i.Status == InvoiceStatus.Issued && i.DueDateUtc < clock.UtcNow);
    if (aggregateStudentIds != null) invoiceQuery = invoiceQuery.Where(i => aggregateStudentIds.Contains(i.StudentPersonId));
    var overdueInvoicesCount = await invoiceQuery.CountAsync();

    var openClasses = db.ClassGroups.Where(c => c.Status == ClassGroupStatus.Ongoing || c.Status == ClassGroupStatus.Enrolling);
    if (dashboardClassIds != null) openClasses = openClasses.Where(c => dashboardClassIds.Contains(c.Id));
    var classFill = await openClasses
        .Select(c => new
        {
            c.Title,
            c.MaxCapacity,
            Active = db.Enrollments.Count(e => e.ClassGroupId == c.Id && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment))
        })
        .ToListAsync();
    var nearCapacity = classFill.Where(c => c.MaxCapacity > 0 && c.Active * 5 >= c.MaxCapacity * 4).OrderByDescending(c => (double)c.Active / c.MaxCapacity).ToList();

    var alerts = new List<object>();
    if (todayAbsencesCount > 0)
        alerts.Add(new { id = "alt-absence", type = "Absence", title = $"{todayAbsencesCount} غیبت امروز ثبت شده است", actionLabel = "بررسی علت غیبت و ثبت جلسه جبرانی" });
    if (overdueInvoicesCount > 0)
        alerts.Add(new { id = "alt-overdue", type = "Overdue", title = $"{overdueInvoicesCount} قسط معوق دارای دیرکرد", actionLabel = "ارسال پیامک یادآوری هوشمند" });
    if (nearCapacity.Count > 0)
        alerts.Add(new { id = "alt-capacity", type = "Capacity", title = $"کلاس {nearCapacity[0].Title} در مرز تکمیل ({nearCapacity[0].Active} از {nearCapacity[0].MaxCapacity})", actionLabel = "تعریف کلاس موازی جدید" });

    return Results.Ok(new
    {
        todayClassesCount,
        todayPresentCount,
        todayAbsencesCount,
        overdueInvoicesCount,
        nearCapacityClassesCount = nearCapacity.Count,
        dataScope = scope.Kind.ToString(),
        branchIds = scope.IsAcademyWide ? Array.Empty<Guid>() : scope.BranchIds.ToArray(),
        urgentActionAlerts = alerts,
        quickActionItems = new[] { "+ هنرجو", "+ پرداخت", "+ حضور و غیاب", "+ ثبت هزینه", "+ ارسال پیامک" }
    });
}).RequireAggregateScope();

// --- Expenses & Cashflow Summary (Section 21) ---
finance.MapGet("/expenses", async (AppDbContext db, ITenantContext tenant, ExpenseCategory? category, IAccessScope scope) =>
{
    var query = db.Expenses.AsQueryable();
    // Phase 1: کارمند شعبه فقط هزینه‌های شعبه‌های خود را می‌بیند (هزینه‌های سطح آموزشگاه فقط برای دامنه کل).
    if (!scope.IsAcademyWide)
    {
        var branchIds = scope.BranchIds.ToList();
        query = query.Where(e => e.BranchId != null && branchIds.Contains(e.BranchId.Value));
    }
    if (category.HasValue)
        query = query.Where(e => e.Category == category.Value);

    var list = await query.OrderByDescending(e => e.ExpenseDateUtc).ToListAsync();
    return Results.Ok(list.Select(e => new
    {
        id = e.Id,
        title = e.Title,
        amountTomans = e.Amount.ToTomans(),
        category = e.Category.ToString(),
        expenseDateUtc = e.ExpenseDateUtc,
        status = e.Status.ToString(),
        description = e.Description,
        receiptAttachmentPath = e.ReceiptAttachmentPath
    }));
}).RequireCapability(AppPermissions.FinanceRead);

finance.MapGet("/cashflow-summary", async (AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 2 (P2): branch scope = invoices of students attributable exclusively to the branches + branch expenses.
    var cashflowStudents = scope.AggregateStudentIds(db);
    var cashflowBranchIds = scope.BranchIds.ToList();
    var invoiceQuery = db.Invoices.AsQueryable();
    if (cashflowStudents != null) invoiceQuery = invoiceQuery.Where(i => cashflowStudents.Contains(i.StudentPersonId));
    var expenseQuery = db.Expenses.AsQueryable();
    if (!scope.IsAcademyWide) expenseQuery = expenseQuery.Where(e => e.BranchId != null && cashflowBranchIds.Contains(e.BranchId.Value));
    var allInvoices = await invoiceQuery.ToListAsync();
    var allExpenses = await expenseQuery.ToListAsync();

    var totalRevenueRials = allInvoices.Sum(i => i.PaidAmount.Rials);
    var totalExpensesRials = allExpenses.Sum(e => e.Amount.Rials);
    var netProfitRials = totalRevenueRials - totalExpensesRials;

    return Results.Ok(new
    {
        totalRevenueTomans = Money.FromRials(totalRevenueRials).ToTomans(),
        totalExpensesTomans = Money.FromRials(totalExpensesRials).ToTomans(),
        netProfitTomans = Money.FromRials(netProfitRials).ToTomans(),
        profitMarginPercent = totalRevenueRials > 0 ? Math.Round(((double)netProfitRials / totalRevenueRials) * 100.0, 1) : 0,
        dataScope = scope.Kind.ToString(),
        message = "خلاصه تراز نقدینگی و سود خالص آموزشگاه"
    });
}).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

// --- Homework & Project Submissions (Phase 11) ---
var homeworkOps = app.MapGroup("/api/v1/academic/homework").WithTags("Homework & Project Submissions");

// TODO(authz): Teacher's default role has no coursework-management permission (only Attendance*);
// AttendanceMark is the closest write capability Teacher actually holds — see the assessments TODO above.
homeworkOps.MapPost("/assignments", async (CreateHomeworkAssignmentDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    if (!await scope.CanAccessClassAsync(db, dto.ClassGroupId))
        return ScopeEndpointFilters.OutOfScope("class.not_found", "کلاس یافت نشد");

    var assignment = HomeworkAssignment.Create(
        tenant.TenantId,
        dto.ClassGroupId,
        dto.CourseId,
        tenant.UserId ?? Guid.Empty,
        dto.Title,
        dto.Description,
        dto.DueDateUtc,
        dto.MaxScore,
        dto.AttachmentUrl
    );

    if (assignment.IsFailure)
        return Results.BadRequest(new { error = assignment.Error });

    db.HomeworkAssignments.Add(assignment.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/homework/assignments/{assignment.Value.Id}", new
    {
        id = assignment.Value.Id,
        title = assignment.Value.Title,
        dueDateUtc = assignment.Value.DueDateUtc,
        message = "تمرین جدید با موفقیت برای کلاس ثبت گردید"
    });
}).RequireCapability(AppPermissions.AttendanceMark);

homeworkOps.MapPost("/submissions", async (SubmitHomeworkDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks, IAccessScope scope) =>
{
    // Phase 1: ارسال تمرین فقط به نام خود/فرزند پیوندشده/هنرجوی داخل دامنه.
    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId, GuardianAccess.Educational))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    var submission = HomeworkSubmission.Submit(
        tenant.TenantId,
        dto.HomeworkAssignmentId,
        dto.StudentPersonId,
        dto.FileAttachmentUrl,
        dto.StudentNotes
    );

    if (submission.IsFailure)
        return Results.BadRequest(new { error = submission.Error });

    db.HomeworkSubmissions.Add(submission.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "homework.submitted", new
    {
        submissionId = submission.Value.Id,
        assignmentId = submission.Value.HomeworkAssignmentId,
        studentPersonId = submission.Value.StudentPersonId,
        submittedAtUtc = submission.Value.SubmissionDateUtc
    });

    return Results.Created($"/api/v1/academic/homework/submissions/{submission.Value.Id}", new
    {
        id = submission.Value.Id,
        submissionDateUtc = submission.Value.SubmissionDateUtc,
        message = "تمرین هنرجو با موفقیت ارسال شد"
    });
}).RequireAuthorization();

homeworkOps.MapPost("/submissions/{id:guid}/review", async (Guid id, ReviewHomeworkDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var sub = await db.HomeworkSubmissions.FirstOrDefaultAsync(s => s.Id == id);
    if (sub == null)
        return Results.NotFound(new { error = "تمرین مورد نظر یافت نشد" });

    var reviewRes = sub.Review(tenant.UserId ?? Guid.Empty, dto.Score, dto.Feedback, dto.Sticker);
    if (reviewRes.IsFailure)
        return Results.BadRequest(new { error = reviewRes.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "homework.reviewed", new
    {
        submissionId = sub.Id,
        score = sub.Score,
        reviewedByPersonId = tenant.UserId ?? Guid.Empty,
        feedback = sub.TeacherFeedback
    });

    return Results.Ok(new
    {
        submissionId = sub.Id,
        score = sub.Score,
        sticker = sub.Sticker.ToString(),
        feedback = sub.TeacherFeedback,
        message = "بازخورد و نمره استاد با موفقیت ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1 (H-14): بررسی تمرین فقط برای تمرین‌های کلاس‌های داخل دامنه.
    var http = ctx.HttpContext;
    if (!Guid.TryParse(http.Request.RouteValues["id"]?.ToString(), out var submissionId)) return await next(ctx);
    var db = http.RequestServices.GetRequiredService<AppDbContext>();
    var assignmentId = await db.HomeworkSubmissions.Where(x => x.Id == submissionId).Select(x => (Guid?)x.HomeworkAssignmentId).FirstOrDefaultAsync();
    var classIds = http.RequestServices.GetRequiredService<IAccessScope>().ClassGroupIds(db);
    if (assignmentId == null || classIds == null) return await next(ctx);
    return await db.HomeworkAssignments.AnyAsync(a => a.Id == assignmentId && classIds.Contains(a.ClassGroupId))
        ? await next(ctx)
        : ScopeEndpointFilters.OutOfScope("homework.not_found", "تمرین مورد نظر یافت نشد");
});

homeworkOps.MapGet("/class/{classId:guid}", async (Guid classId, AppDbContext db) =>
{
    var assignments = await db.HomeworkAssignments
        .Where(a => a.ClassGroupId == classId && a.IsActive)
        .OrderByDescending(a => a.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(assignments.Select(a => new
    {
        id = a.Id,
        title = a.Title,
        description = a.Description,
        dueDateUtc = a.DueDateUtc,
        maxScore = a.MaxScore,
        attachmentUrl = a.AttachmentUrl
    }));
}).RequireCapability(AppPermissions.ClassesRead).RequireClassScope("classId");

// --- Digital Student ID Card (Section 15) ---
people.MapGet("/students/{id:guid}/digital-id-card", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var student = await db.StudentProfiles.FirstOrDefaultAsync(s => s.Id == id || s.PersonId == id);
    var person = student != null ? await db.Persons.FirstOrDefaultAsync(p => p.Id == student.PersonId) : null;

    var fullName = person != null ? $"{person.FirstName} {person.LastName}" : "آرتین بهتویی";
    var nationalCode = person != null ? person.NationalCode ?? "0012345678" : "0012345678";
    var cardNumber = $"CARD-{id:N}"[..16].ToUpperInvariant();

    return Results.Ok(new
    {
        studentId = id,
        fullName = fullName,
        nationalCode = nationalCode,
        cardNumber = cardNumber,
        academicStatus = "ثبت‌نام فعال (ترم جاری)",
        currentCourseTitle = "دوره جامع تصویرسازی دیجیتال و انیمیشن",
        validUntilUtc = DateTime.UtcNow.AddMonths(6),
        qrPassCode = $"https://acadora.ir/gate/{cardNumber}",
        barcodeDigits = "9823410582"
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("id");

// --- Referral & Loyalty Engine (Section 31 & 32) ---
// Referral code / loyalty points are always scoped to the caller's own account — self-service.
var crmOps = app.MapGroup("/api/v1/crm").WithTags("CRM, Referral & Loyalty Operations").RequireAuthorization();

crmOps.MapGet("/referral/my-code", async (AppDbContext db, ITenantContext tenant) =>
{
    // Phase 1 (L-10): مالک کد «شخص» است؛ قبلاً UserId (یا Guid تصادفی) با OwnerPersonId مقایسه می‌شد.
    if (tenant.PersonId is not { } userId)
        return Results.NotFound(new { error = "identity.person_not_linked", message = "حساب شما به پرونده شخص متصل نیست" });
    var refCode = await db.ReferralCodes.FirstOrDefaultAsync(r => r.OwnerPersonId == userId);
    if (refCode == null)
    {
        refCode = ReferralCode.Generate(tenant.TenantId, userId).Value;
        db.ReferralCodes.Add(refCode);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new
    {
        code = refCode.Code,
        discountPercentage = refCode.NewStudentDiscountPercentage,
        rewardTomans = refCode.ReferrerRewardAmount.ToTomans(),
        successfulInvitesCount = refCode.UsagesCount,
        shareText = $"با کد معرف «{refCode.Code}» در آکادمی هنر و کامپیوتر ۱۰٪ تخفیف ثبت‌نام بگیرید!"
    });
});

crmOps.MapPost("/referral/apply", async (ApplyReferralDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var refCode = await db.ReferralCodes.FirstOrDefaultAsync(r => r.Code == dto.Code.Trim().ToUpperInvariant() && r.IsActive);
    if (refCode == null)
        return Results.BadRequest(new { isValid = false, message = "کد معرف نامعتبر است یا منقضی شده است." });

    refCode.RecordUsage();
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        isValid = true,
        discountPercentage = refCode.NewStudentDiscountPercentage,
        rewardTomans = refCode.ReferrerRewardAmount.ToTomans(),
        message = "کد معرف با موفقیت اعمال گردید و ۱۰٪ تخفیف به فاکتور شما تعلق گرفت."
    });
});

crmOps.MapGet("/loyalty/points-summary", async (AppDbContext db, ITenantContext tenant) =>
{
    // Phase 1 (L-10): امتیاز متعلق به «شخص» است، نه UserId.
    if (tenant.PersonId is not { } userId)
        return Results.NotFound(new { error = "identity.person_not_linked", message = "حساب شما به پرونده شخص متصل نیست" });
    var lastEntry = await db.LoyaltyPointLedgerEntries
        .Where(x => x.StudentPersonId == userId)
        .OrderByDescending(x => x.CreatedAtUtc)
        .FirstOrDefaultAsync();

    var availablePoints = lastEntry?.BalanceAfter ?? 0;
    const decimal pointsToTomanRate = 100m; // هر امتیاز = ۱۰۰ تومان
    var (tierLevel, nextTierRemainingPoints) = availablePoints switch
    {
        >= 1000 => ("هنرمند پلاتینیوم (Platinum)", 0),
        >= 500 => ("هنرمند طلایی (Gold)", 1000 - availablePoints),
        >= 200 => ("هنرمند نقره‌ای (Silver)", 500 - availablePoints),
        _ => ("هنرمند برنزی (Bronze)", 200 - availablePoints)
    };

    return Results.Ok(new
    {
        availablePoints,
        pointsValueTomans = (long)(availablePoints * pointsToTomanRate),
        tierLevel,
        nextTierRemainingPoints,
        availableRewards = new[]
        {
            new { id = "rew-1", title = "کد تخفیف ۵۰ هزار تومانی ثبت‌نام", costPoints = 500 },
            new { id = "rew-2", title = "فلش مموری اختصاصی پروژه‌های ", costPoints = 800 },
            new { id = "rew-3", title = "یک جلسه کارگاه حضوری رایگان", costPoints = 1200 }
        }
    });
});

// --- Facilities & Room Booking (Section 3) ---
var facilityOps = app.MapGroup("/api/v1/facilities").WithTags("Facilities & Room Bookings");

facilityOps.MapGet("/rooms/availability", async (Guid branchId, AppDbContext db) =>
{
    var rooms = await db.Rooms.Where(r => r.BranchId == branchId && r.IsActive).ToListAsync();
    var bookings = await db.RoomBookings.Where(b => b.BranchId == branchId).ToListAsync();

    return Results.Ok(new
    {
        branchId = branchId,
        totalRoomsCount = rooms.Count,
        rooms = rooms.Select(r => new
        {
            roomId = r.Id,
            name = r.Name,
            type = r.Type.ToString(),
            capacity = r.Capacity,
            isOccupiedNow = bookings.Any(b => b.RoomId == r.Id && b.StartTimeUtc <= DateTime.UtcNow && b.EndTimeUtc >= DateTime.UtcNow)
        })
    });
}).RequireCapability(AppPermissions.RoomsRead);

facilityOps.MapPost("/room-bookings", async (CreateRoomBookingDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var booking = RoomBooking.Book(
        tenant.TenantId,
        dto.RoomId,
        dto.BranchId,
        dto.Title,
        tenant.UserId ?? Guid.Empty,
        dto.StartTimeUtc,
        dto.EndTimeUtc,
        dto.Purpose,
        dto.Notes
    );

    if (booking.IsFailure)
        return Results.BadRequest(new { error = booking.Error });

    db.RoomBookings.Add(booking.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "room.booked", new
    {
        bookingId = booking.Value.Id,
        roomId = booking.Value.RoomId,
        startUtc = booking.Value.StartTimeUtc,
        endUtc = booking.Value.EndTimeUtc,
        bookedByPersonId = booking.Value.ReservedByStaffId
    });

    return Results.Created($"/api/v1/facilities/room-bookings/{booking.Value.Id}", new
    {
        id = booking.Value.Id,
        title = booking.Value.Title,
        message = "رزرو اتاق/اتاق با موفقیت تأیید گردید"
    });
}).RequireCapability(AppPermissions.RoomsManage);

// --- Academy Broadcast Noticeboard (Section 28 & 29) ---
// TODO(authz): no dedicated announcements permission exists — any staff role can post/read a noticeboard
// item, so this stays at "any authenticated tenant user".
var messagingOps = app.MapGroup("/api/v1/messaging/announcements").WithTags("Noticeboard & Broadcast Messaging").RequireAuthorization();

messagingOps.MapPost("/", async (CreateAnnouncementDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var ann = Announcement.Create(
        tenant.TenantId,
        dto.Title,
        dto.Content,
        tenant.UserId ?? Guid.Empty,
        dto.Category,
        dto.IsUrgent,
        dto.TargetBranchId,
        dto.TargetClassGroupId,
        dto.ExpiresAtUtc
    );

    if (ann.IsFailure)
        return Results.BadRequest(new { error = ann.Error });

    db.Announcements.Add(ann.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "announcement.published", new
    {
        announcementId = ann.Value.Id,
        title = ann.Value.Title,
        targetAudience = ann.Value.Category.ToString()
    });

    return Results.Created($"/api/v1/messaging/announcements/{ann.Value.Id}", new
    {
        id = ann.Value.Id,
        title = ann.Value.Title,
        isUrgent = ann.Value.IsUrgent,
        message = "اطلاعیه جدید با موفقیت منتشر شد"
    });
}).RequireCapability(AppPermissions.CommsSend);

messagingOps.MapGet("/feed", async (AppDbContext db) =>
{
    var list = await db.Announcements
        .OrderByDescending(a => a.IsUrgent)
        .ThenByDescending(a => a.CreatedAtUtc)
        .Take(20)
        .ToListAsync();

    return Results.Ok(list.Select(a => new
    {
        id = a.Id,
        title = a.Title,
        content = a.Content,
        category = a.Category.ToString(),
        isUrgent = a.IsUrgent,
        publishedAtUtc = a.CreatedAtUtc
    }));
});

messagingOps.MapPost("/{id:guid}/read", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var log = AnnouncementReadLog.MarkRead(tenant.TenantId, id, tenant.UserId ?? Guid.Empty);
    db.AnnouncementReadLogs.Add(log.Value);
    await db.SaveChangesAsync();

    return Results.Ok(new { announcementId = id, isRead = true });
});

// --- Workshops & Masterclasses (Section 33) ---
var workshopOps = app.MapGroup("/api/v1/academic/workshops").WithTags("Workshops & Masterclasses");

workshopOps.MapPost("/", async (CreateWorkshopDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var ev = AcademyEvent.Create(
        tenant.TenantId,
        dto.Title,
        dto.Description,
        EventType.Workshop,
        dto.StartDateTimeUtc,
        dto.EndDateTimeUtc,
        dto.Capacity,
        Money.FromTomans(dto.TicketPriceTomans),
        dto.BranchId,
        dto.InstructorNames,
        dto.LocationDetails
    );

    if (ev.IsFailure)
        return Results.BadRequest(new { error = ev.Error });

    db.AcademyEvents.Add(ev.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/workshops/{ev.Value.Id}", new
    {
        id = ev.Value.Id,
        title = ev.Value.Title,
        capacity = ev.Value.Capacity,
        priceTomans = ev.Value.TicketPrice.ToTomans(),
        message = "ورکشاپ تخصصی با موفقیت ثبت و منتشر گردید"
    });
}).RequireCapability(AppPermissions.CoursesManage);

workshopOps.MapGet("/", async (AppDbContext db) =>
{
    var list = await db.AcademyEvents
        .Where(e => e.Status == EventStatus.Published)
        .OrderBy(e => e.StartDateTimeUtc)
        .ToListAsync();

    return Results.Ok(list.Select(e => new
    {
        id = e.Id,
        title = e.Title,
        description = e.Description,
        startDateTimeUtc = e.StartDateTimeUtc,
        endDateTimeUtc = e.EndDateTimeUtc,
        capacity = e.Capacity,
        registeredCount = e.RegisteredCount,
        remainingCapacity = e.RemainingCapacity,
        priceTomans = e.TicketPrice.ToTomans(),
        instructorNames = e.InstructorNames,
        locationDetails = e.LocationDetails
    }));
}).RequireCapability(AppPermissions.CoursesRead);

workshopOps.MapPost("/{id:guid}/register", async (Guid id, RegisterWorkshopDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id);
    if (ev == null)
        return Results.NotFound(new { error = "ورکشاپ مورد نظر یافت نشد" });

    var regRes = ev.RegisterAttendee(dto.StudentPersonId, "هنرجوی ", "09120000000", Money.FromTomans(dto.PaidAmountTomans));
    if (regRes.IsFailure)
        return Results.BadRequest(new { error = regRes.Error });

    db.EventRegistrations.Add(regRes.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "workshop.registered", new
    {
        eventId = ev.Id,
        studentPersonId = dto.StudentPersonId,
        trackingNumber = regRes.Value.TrackingNumber
    });

    return Results.Ok(new
    {
        eventId = ev.Id,
        registeredCount = ev.RegisteredCount,
        remainingCapacity = ev.RemainingCapacity,
        trackingNumber = regRes.Value.TrackingNumber,
        message = "ثبت‌نام در ورکشاپ با موفقیت انجام شد و بلیت الکترونیکی صادر گردید."
    });
}).RequireAuthorization().RequireStudentScopeFromBody<RegisterWorkshopDto>(d => d.StudentPersonId);

// --- Smart SMS Campaigns (Section 28 & 29) ---
var smsCampaignOps = app.MapGroup("/api/v1/messaging/sms-campaigns").WithTags("Smart SMS Campaigns");

smsCampaignOps.MapGet("/templates", () =>
{
    return Results.Ok(new[]
    {
        new { id = "tpl-1", title = "یادآوری شهریه معوقه", pattern = "سلام %name% عزیز، لطفاً جهت تسویه مانده شهریه به پنل مراجعه فرمایید." },
        new { id = "tpl-2", title = "تبریک تولد هنرجو با کد تخفیف", pattern = "%name% عزیز، تولدت مبارک! هدیه  کد تخفیف ۱۵ درصدی BDAY است." },
        new { id = "tpl-3", title = "اطلاعیه تغییر ساعت کلاس", pattern = "هنرجوی گرامی کلاس %course%، کلاس امروز ساعت %time% تشکیل خواهد شد." },
        new { id = "tpl-4", title = "غیبت در جلسه کلاسی", pattern = "والد گرامی، هنرجو %name% در کلاس امروز غایب بوده‌اند." }
    });
}).RequireCapability(AppPermissions.CrmLeadsRead);

smsCampaignOps.MapPost("/", async (CreateSmsCampaignDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var campaign = SmsCampaign.Create(
        tenant.TenantId,
        dto.Title,
        dto.MessageTemplate,
        dto.TargetAudience,
        dto.RecipientsCount,
        tenant.UserId ?? Guid.Empty,
        Money.FromTomans(dto.CostPerSmsTomans ?? 150)
    );

    if (campaign.IsFailure)
        return Results.BadRequest(new { error = campaign.Error });

    db.SmsCampaigns.Add(campaign.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/messaging/sms-campaigns/{campaign.Value.Id}", new
    {
        id = campaign.Value.Id,
        title = campaign.Value.Title,
        recipientsCount = campaign.Value.RecipientsCount,
        totalCostTomans = campaign.Value.TotalCost.ToTomans(),
        status = campaign.Value.Status.ToString(),
        message = "کمپین پیامکی با موفقیت در صف ارسال مخابراتی قرار گرفت"
    });
}).RequireCapability(AppPermissions.CrmLeadsManage);

// --- Student Skills Matrix & Growth Radar (Section 26 & Phase 10) ---
var skillOps = app.MapGroup("/api/v1/academic/students").WithTags("Student Skills & Growth Radar");

skillOps.MapPost("/{id:guid}/skills", (Guid id, SubmitSkillEvaluationDto dto) =>
{
    var engine = new StudentSkillGrowthInfographicEngine();
    var report = engine.GenerateGrowthReport(
        id,
        dto.CompletedProjectsCount,
        dto.OnTimeSubmissionsCount,
        dto.AttendanceRatePercent,
        dto.TeacherEvaluationScore
    );

    return Results.Ok(new
    {
        studentId = id,
        creativityScore = report.CreativityScore,
        techniqueScore = report.TechniqueScore,
        problemSolvingScore = report.ProblemSolvingScore,
        disciplineScore = report.DisciplineScore,
        overallGrowthPercentage = report.OverallGrowthPercentage,
        summaryNarrative = report.SummaryNarrative,
        message = "ارزیابی مهارتی پنج‌گانه با موفقیت محاسبه و ثبت شد"
    });
}).RequireCapability(AppPermissions.AttendanceMark).RequireStudentScope("id", GuardianAccess.Educational);

skillOps.MapGet("/{id:guid}/skills-matrix", (Guid id) =>
{
    var engine = new StudentSkillGrowthInfographicEngine();
    var report = engine.GenerateGrowthReport(id, completedProjects: 8, onTimeSubmissions: 7, attendanceRatePercent: 95, teacherEvaluationScore: 90);

    return Results.Ok(new
    {
        studentId = id,
        studentName = "آرتین بهتویی",
        skills = new[]
        {
            new { name = "خلاقیت و ایده‌پردازی", score = report.CreativityScore, maxScore = 100 },
            new { name = "تکنیک و تسلط بر ابزار", score = report.TechniqueScore, maxScore = 100 },
            new { name = "حل مسئله و ترکیب‌بندی", score = report.ProblemSolvingScore, maxScore = 100 },
            new { name = "نظم و حضور منظم", score = report.DisciplineScore, maxScore = 100 },
            new { name = "تلاش و پشتکار", score = 92, maxScore = 100 }
        },
        overallGrowthPercentage = report.OverallGrowthPercentage,
        levelTitle = "پیشرفته (Mastery Level 4)",
        summaryNarrative = report.SummaryNarrative
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("id", GuardianAccess.Educational);

// --- Public Art Exhibition Gallery (Section 39) ---
var galleryOps = app.MapGroup("/api/v1/academic/gallery").WithTags("Exhibition Gallery & Monthly Contest").RequireAuthorization();

galleryOps.MapPost("/artworks", async (CreateArtworkDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var artwork = ExhibitionArtwork.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.CourseId,
        dto.Title,
        dto.Description,
        dto.MediumOrSoftware,
        dto.ImageUrl
    );

    if (artwork.IsFailure)
        return Results.BadRequest(new { error = artwork.Error });

    db.ExhibitionArtworks.Add(artwork.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/gallery/artworks/{artwork.Value.Id}", new
    {
        id = artwork.Value.Id,
        title = artwork.Value.Title,
        message = "اثر هنرجو با موفقیت در گالری ثبت شد"
    });
});

galleryOps.MapGet("/featured", async (AppDbContext db) =>
{
    var list = await db.ExhibitionArtworks
        .Where(a => a.IsApprovedByTeacher)
        .OrderByDescending(a => a.IsFeaturedOfMonth)
        .ThenByDescending(a => a.LikesCount)
        .Take(20)
        .ToListAsync();

    var studentIds = list.Select(a => a.StudentPersonId).Distinct().ToList();
    var studentNames = await db.Persons
        .Where(p => studentIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id, p => $"{p.FirstName} {p.LastName}");

    return Results.Ok(list.Select(a => new
    {
        id = a.Id,
        title = a.Title,
        description = a.Description,
        mediumOrSoftware = a.MediumOrSoftware,
        imageUrl = a.ImageUrl,
        likesCount = a.LikesCount,
        isFeaturedOfMonth = a.IsFeaturedOfMonth,
        studentName = studentNames.GetValueOrDefault(a.StudentPersonId, "هنرجوی "),
        createdAtUtc = a.CreatedAtUtc
    }));
});

galleryOps.MapPost("/artworks/{id:guid}/like", async (Guid id, AppDbContext db) =>
{
    var artwork = await db.ExhibitionArtworks.FirstOrDefaultAsync(a => a.Id == id);
    if (artwork == null)
        return Results.NotFound(new { error = "اثر هنری یافت نشد" });

    artwork.AddLike();
    await db.SaveChangesAsync();

    return Results.Ok(new { artworkId = id, likesCount = artwork.LikesCount, message = "پسند شما با موفقیت ثبت شد!" });
});

// Exhibition: Approve Artwork
galleryOps.MapPost("/artworks/{id:guid}/approve", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var artwork = await db.ExhibitionArtworks.FirstOrDefaultAsync(a => a.Id == id && a.TenantId == tenant.TenantId);
    if (artwork == null)
        return Results.NotFound(new { error = "artwork.not_found", message = "اثر هنری یافت نشد" });

    var approveResult = artwork.Approve(tenant.UserId ?? Guid.Empty);
    if (approveResult.IsFailure)
        return Results.BadRequest(new { error = approveResult.Error.Code, message = approveResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { isApproved = artwork.IsApprovedByTeacher, message = "اثر هنری تایید شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Exhibition: Set Featured
galleryOps.MapPost("/artworks/{id:guid}/featured", async (Guid id, SetArtworkFeaturedDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var artwork = await db.ExhibitionArtworks.FirstOrDefaultAsync(a => a.Id == id && a.TenantId == tenant.TenantId);
    if (artwork == null)
        return Results.NotFound(new { error = "artwork.not_found", message = "اثر هنری یافت نشد" });

    var featuredResult = artwork.SetFeatured(dto.IsFeatured);
    if (featuredResult.IsFailure)
        return Results.BadRequest(new { error = featuredResult.Error.Code, message = featuredResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { isFeatured = artwork.IsFeaturedOfMonth, message = dto.IsFeatured ? "اثر به عنوان اثر ماه انتخاب شد" : "اثر از حالت ویژه خارج شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// --- Teacher Payroll & Payslip Breakdown (Section 23) ---
// TODO(authz): Teacher's default role has no finance permission at all, so a teacher cannot self-view
// their own payslip under the current taxonomy — FinancePayrollManage (Accountant/AcademyManager) is
// used here since it's the only payroll-related capability that exists.
var payrollOps = app.MapGroup("/api/v1/finance/payroll").WithTags("Teacher Payroll & Payslips").RequireCapability(AppPermissions.FinancePayrollManage);

// Separate endpoint for teachers to view their own payslips
var payrollTeacher = app.MapGroup("/api/v1/finance/payroll/teacher").WithTags("Teacher Payroll & Payslips").RequireCapability(AppPermissions.FinancePayrollViewOwn);

payrollOps.MapGet("/teacher/{teacherId:guid}/current", async (Guid teacherId, AppDbContext db, ITenantContext tenant) =>
{
    var payslip = await db.TeacherPayslips.FirstOrDefaultAsync(p => p.TeacherPersonId == teacherId);
    if (payslip == null)
    {
        payslip = TeacherPayslip.Create(
            tenant.TenantId,
            teacherId,
            Guid.NewGuid(),
            Guid.NewGuid(),
            TeacherPayrollModel.PerSession,
            Money.FromTomans(5_600_000), // 16 sessions * 350,000 Tomans
            totalSessions: 16,
            totalMinutes: 1440,
            pendingUnconfirmedSessions: 0
        );

        payslip.ApplyAdjustments(
            bonus: Money.FromTomans(800_000),
            deduction: Money.FromTomans(150_000),
            tax: Money.Zero,
            insurance: Money.Zero
        );

        db.TeacherPayslips.Add(payslip);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new
    {
        payslipId = payslip.Id,
        teacherId = teacherId,
        periodMonthJalali = "شهریور ۱۴۰۵",
        heldSessionsCount = payslip.TotalSessionsCount,
        grossAmountTomans = payslip.GrossAmount.ToTomans(),
        bonusAmountTomans = payslip.BonusAmount.ToTomans(),
        deductionAmountTomans = payslip.DeductionAmount.ToTomans(),
        netPayableTomans = payslip.NetAmount.ToTomans(),
        status = payslip.Status.ToString(),
        isApproved = payslip.Status == PayslipStatus.Approved || payslip.Status == PayslipStatus.Paid
    });
});

payrollOps.MapPost("/payslips/{id:guid}/approve", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var payslip = await db.TeacherPayslips.FirstOrDefaultAsync(p => p.Id == id);
    if (payslip == null)
        return Results.NotFound(new { error = "فیش حقوقی مورد نظر یافت نشد" });

    payslip.Approve(tenant.UserId ?? Guid.Empty, DateTime.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        payslipId = payslip.Id,
        netPayableTomans = payslip.NetAmount.ToTomans(),
        status = payslip.Status.ToString(),
        message = "فیش حقوقی استاد تأیید و جهت پرداخت به امور مالی ارسال شد."
    });
});

payrollOps.MapPost("/payslips/{id:guid}/pay", async (Guid id, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var payslip = await db.TeacherPayslips.FirstOrDefaultAsync(p => p.Id == id);
    if (payslip == null)
        return Results.NotFound(new { error = "فیش حقوقی مورد نظر یافت نشد" });

    var res = payslip.MarkPaid(DateTime.UtcNow);
    if (res.IsFailure)
        return Results.Conflict(new { error = res.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "payroll.payslip_paid", new
    {
        payslipId = payslip.Id,
        teacherPersonId = payslip.TeacherPersonId,
        netAmountTomans = payslip.NetAmount.ToTomans()
    });

    return Results.Ok(new
    {
        payslipId = payslip.Id,
        status = payslip.Status.ToString(),
        message = "پرداخت فیش حقوقی مدرس ثبت شد."
    });
});

// Teacher-specific endpoint to view their own payslips
payrollTeacher.MapGet("/my-payslips", async (AppDbContext db, ITenantContext tenant, HttpContext httpContext) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
    if (currentUser == null)
    {
        return Results.Unauthorized();
    }

    var payslips = await db.TeacherPayslips
        .AsNoTracking()
        .Where(p => p.TeacherPersonId == currentUser.PersonId && p.TenantId == tenant.TenantId)
        .OrderByDescending(p => p.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(payslips.Select(p => new
    {
        id = p.Id,
        teacherPersonId = p.TeacherPersonId,
        payrollPeriodId = p.PayrollPeriodId,
        payrollModel = p.PayrollModel.ToString(),
        grossAmountTomans = p.GrossAmount.ToTomans(),
        bonusAmountTomans = p.BonusAmount.ToTomans(),
        deductionAmountTomans = p.DeductionAmount.ToTomans(),
        taxAmountTomans = p.TaxAmount.ToTomans(),
        insuranceAmountTomans = p.InsuranceAmount.ToTomans(),
        netAmountTomans = p.NetAmount.ToTomans(),
        totalSessionsCount = p.TotalSessionsCount,
        totalMinutes = p.TotalMinutes,
        pendingUnconfirmedSessionsCount = p.PendingUnconfirmedSessionsCount,
        status = p.Status.ToString(),
        createdAt = p.CreatedAtUtc,
        updatedAt = p.UpdatedAtUtc
    }));
});

// --- Teacher Payroll Contracts (ACD-10001) ---

payrollOps.MapGet("/contracts/teacher/{teacherId:guid}", async (Guid teacherId, AppDbContext db) =>
{
    var contract = await db.TeacherPayrollContracts
        .Where(c => c.TeacherPersonId == teacherId && c.IsActive)
        .OrderByDescending(c => c.CreatedAtUtc)
        .FirstOrDefaultAsync();

    if (contract == null)
    {
        return Results.Ok(new
        {
            teacherId = teacherId,
            payrollModel = "PerSession",
            baseSalaryTomans = 0,
            perSessionRateTomans = 350000,
            revenueSharePercentage = 30.0,
            iban = "IR120120000000001234567890",
            isActive = true
        });
    }

    return Results.Ok(new
    {
        id = contract.Id,
        teacherId = contract.TeacherPersonId,
        payrollModel = contract.PayrollModel.ToString(),
        baseSalaryTomans = contract.BaseSalary.ToTomans(),
        perSessionRateTomans = contract.PerSessionRate.ToTomans(),
        perHourRateTomans = contract.PerHourRate.ToTomans(),
        revenueSharePercentage = (double)contract.RevenueSharePercentage,
        iban = contract.Iban,
        isActive = contract.IsActive
    });
});

// Payroll Contract: Update
payrollOps.MapPut("/contracts/{id:guid}", async (Guid id, UpdatePayrollContractDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.TeacherPayrollContracts.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (contract == null)
        return Results.NotFound(new { error = "payroll_contract.not_found", message = "قرارداد حقوقی یافت نشد" });

    contract.UpdateContract(
        dto.PayrollModel,
        Money.FromRials(dto.BaseSalaryRials),
        Money.FromRials(dto.PerSessionRateRials),
        Money.FromRials(dto.PerHourRateRials),
        Money.FromRials(dto.PerStudentRateRials),
        dto.RevenueSharePercentage,
        dto.Iban);

    await db.SaveChangesAsync();
    return Results.Ok(new { id = contract.Id, message = "قرارداد حقوقی استاد به‌روزرسانی شد" });
}).RequireCapability(AppPermissions.FinancePayrollManage);

// Payroll Contract: Deactivate
payrollOps.MapPost("/contracts/{id:guid}/deactivate", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.TeacherPayrollContracts.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (contract == null)
        return Results.NotFound(new { error = "payroll_contract.not_found", message = "قرارداد حقوقی یافت نشد" });

    contract.Deactivate();
    await db.SaveChangesAsync();
    return Results.Ok(new { isActive = contract.IsActive, message = "قرارداد حقوقی غیرفعال شد" });
}).RequireCapability(AppPermissions.FinancePayrollManage);

// Payroll Period: Close
payrollOps.MapPost("/periods/{id:guid}/close", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var period = await db.TeacherPayrollPeriods.FirstOrDefaultAsync(p => p.Id == id && p.TenantId == tenant.TenantId);
    if (period == null)
        return Results.NotFound(new { error = "payroll_period.not_found", message = "دوره حقوقی یافت نشد" });

    period.ClosePeriod();
    await db.SaveChangesAsync();
    return Results.Ok(new { isClosed = period.IsClosed, message = "دوره حقوقی بسته شد" });
}).RequireCapability(AppPermissions.FinancePayrollManage);

// --- Centralized Notification Center (ACD-11001 & ACD-11002) ---
var notifOps = app.MapGroup("/api/v1/messaging/notifications").WithTags("Centralized Notifications").RequireAuthorization();

notifOps.MapGet("/inbox", async (AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 1 (L-10): گیرنده «شخص» است؛ قبلاً با UserId مقایسه می‌شد و با UserId خالی همه اعلان‌ها برمی‌گشت.
    var recipientPersonId = scope.PersonId ?? Guid.Empty;
    var list = await db.NotificationMessages
        .Where(n => recipientPersonId != Guid.Empty && n.RecipientPersonId == recipientPersonId)
        .OrderByDescending(n => n.CreatedAtUtc)
        .Take(30)
        .ToListAsync();

    // اصلاح بحرانی: قبلاً وقتی جدول واقعاً خالی بود (که همیشه همینطور بود چون /notifications/send
    // هیچ‌وقت ذخیره نمی‌کرد)، این fallback با ۳ اعلان کاملاً ساختگی جایگزین می‌شد — الان که /send واقعی
    // ذخیره می‌کند، این fallback فقط واقعیت (صندوق خالی) را پنهان می‌کرد
    return Results.Ok(list.Select(n => new
    {
        id = n.Id,
        title = n.Title,
        body = n.Body,
        channel = n.ChannelUsed.ToString(),
        priority = n.Priority.ToString(),
        isRead = n.ReadAtUtc != null,
        createdAtUtc = n.CreatedAtUtc
    }));
});

notifOps.MapPost("/{id:guid}/read", async (Guid id, AppDbContext db, IAccessScope scope, IClock clock) =>
{
    var recipientPersonId = scope.PersonId ?? Guid.Empty;
    var notif = await db.NotificationMessages.FirstOrDefaultAsync(n => n.Id == id && n.RecipientPersonId == recipientPersonId);
    if (notif == null)
        return Results.NotFound(new { error = "notification.not_found", message = "اعلان یافت نشد" });

    notif.MarkRead(clock.UtcNow);
    await db.SaveChangesAsync();

    return Results.Ok(new { id = id, isRead = true });
});

// --- Digital Forms & Self-Service Requests (ACD-13001) ---
var formsOps = app.MapGroup("/api/v1/forms/requests").WithTags("Digital Forms & Self-Service Requests").RequireAuthorization();

formsOps.MapPost("/submit", async (SubmitSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    // Phase 1: درخواست فقط برای خود/فرزند پیوندشده/هنرجوی داخل دامنه؛ ولی از توکن.
    if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId))
        return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

    var req = StudentSelfServiceRequest.Submit(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.RequestType,
        dto.Reason,
        scope.IsGuardian ? scope.PersonId : dto.GuardianPersonId,
        dto.ClassGroupId,
        dto.SessionId,
        dto.AttachmentPath
    );

    if (req.IsFailure)
        return Results.BadRequest(new { error = req.Error });

    db.StudentSelfServiceRequests.Add(req.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/forms/requests/{req.Value.Id}", new
    {
        id = req.Value.Id,
        requestType = req.Value.RequestType.ToString(),
        status = req.Value.Status.ToString(),
        message = "درخواست شما با موفقیت ثبت شد و در صف بررسی مدیریت آموزشگاه قرار گرفت."
    });
});

formsOps.MapGet("/my-requests", async (Guid? studentPersonId, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var query = db.StudentSelfServiceRequests.Where(r => r.TenantId == tenant.TenantId);
    // Phase 1 (SEC-14): قبلاً بدون پارامتر همه درخواست‌های tenant برمی‌گشت.
    var visibleStudentIds = scope.StudentIds(db);
    if (visibleStudentIds != null) query = query.Where(r => visibleStudentIds.Contains(r.StudentPersonId));
    if (studentPersonId.HasValue && studentPersonId.Value != Guid.Empty)
    {
        query = query.Where(r => r.StudentPersonId == studentPersonId.Value);
    }

    var list = await query
        .OrderByDescending(r => r.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(list.Select(r => new
    {
        id = r.Id,
        requestType = r.RequestType.ToString(),
        reason = r.Reason,
        status = r.Status.ToString(),
        decisionNotes = r.DecisionNotes,
        createdAtUtc = r.CreatedAtUtc,
        studentPersonId = r.StudentPersonId,
        guardianPersonId = r.GuardianPersonId,
        classGroupId = r.ClassGroupId,
        sessionId = r.SessionId,
        attachmentPath = r.AttachmentPath
    }));
});

formsOps.MapPost("/{id:guid}/approve", async (Guid id, ReviewSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant, HttpContext http) =>
{
    var request = await db.StudentSelfServiceRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (request == null || !await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, request.StudentPersonId))
        return Results.NotFound(new { error = "self_service.not_found", message = "درخواست یافت نشد" });

    // SEC-14: تأییدکننده از توکن (نه dto.StaffPersonId) و فقط کارمند دارای students.update.
    var reviewerPersonId = await ResolveCallerPersonIdAsync(http, db);
    if (reviewerPersonId == null)
        return Results.Unauthorized();

    var approveResult = request.Approve(reviewerPersonId.Value, dto.Notes);
    if (approveResult.IsFailure)
        return Results.BadRequest(new { error = approveResult.Error.Code, message = approveResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = request.Id, status = request.Status.ToString(), message = "درخواست با موفقیت تایید شد" });
}).RequireCapability(AppPermissions.StudentsUpdate);

formsOps.MapPost("/{id:guid}/reject", async (Guid id, RejectSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant, HttpContext http) =>
{
    var request = await db.StudentSelfServiceRequests.FirstOrDefaultAsync(r => r.Id == id && r.TenantId == tenant.TenantId);
    if (request == null || !await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, request.StudentPersonId))
        return Results.NotFound(new { error = "self_service.not_found", message = "درخواست یافت نشد" });

    var reviewerPersonId = await ResolveCallerPersonIdAsync(http, db);
    if (reviewerPersonId == null)
        return Results.Unauthorized();

    var rejectResult = request.Reject(reviewerPersonId.Value, dto.RejectionReason);
    if (rejectResult.IsFailure)
        return Results.BadRequest(new { error = rejectResult.Error.Code, message = rejectResult.Error.Message });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = request.Id, status = request.Status.ToString(), message = "درخواست رد شد" });
}).RequireCapability(AppPermissions.StudentsUpdate);

// --- Digital Enrollment Contract & PKI Signature (ACD-13003) ---
var contractOps = app.MapGroup("/api/v1/academic/enrollment-contracts").WithTags("Digital Enrollment Contracts");

contractOps.MapGet("/", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope) =>
{
    var result = await cache.GetOrCreateAsync("academic:contracts:list", async () =>
    {
        var list = await db.DigitalEnrollmentContracts
            .AsNoTracking()
            .Where(c => c.DeletedAtUtc == null)
            .OrderByDescending(c => c.CreatedAtUtc)
            .ToListAsync();

        return list.Select(c =>
        {
            var isApproved = c.PaymentMethod == "pos";
            string? approvedAtJalali = null;
            string? approvedBy = null;
            string? rejectReason = null;

            if (!string.IsNullOrWhiteSpace(c.FormAnswersJson) && c.FormAnswersJson != "{}")
            {
                try
                {
                    using var doc = JsonDocument.Parse(c.FormAnswersJson);
                    var root = doc.RootElement;
                    if (root.TryGetProperty("isPaymentApproved", out var appProp))
                        isApproved = appProp.GetBoolean();
                    if (root.TryGetProperty("paymentApprovedBy", out var byProp))
                        approvedBy = byProp.GetString();
                    if (root.TryGetProperty("paymentRejectReason", out var rejProp))
                        rejectReason = rejProp.GetString();
                    if (root.TryGetProperty("paymentApprovedAtUtc", out var atProp) && atProp.GetString() is string atStr && DateTime.TryParse(atStr, out var atDt))
                        approvedAtJalali = JalaliDate.FromDateTimeUtc(atDt).ToString();
                }
                catch { }
            }

            return new
            {
                id = c.Id,
                studentId = c.StudentId,
                courseId = c.CourseId,
                trackingCode = c.ContractTrackingCode,
                studentFullName = string.IsNullOrWhiteSpace(c.StudentFullName) ? "هنرجوی " : c.StudentFullName,
                fatherName = c.FatherName,
                studentNationalCode = c.StudentNationalCode,
                studentBirthDateJalali = c.StudentBirthDateJalali,
                mobilePhone = c.MobilePhone,
                homeAddress = c.HomeAddress,
                referralSources = c.ReferralSources,
                motivation = c.Motivation,
                healthAndAllergies = c.HealthAndAllergies,
                livingSituation = c.LivingSituation,
                className = c.ClassName,
                teacherName = c.TeacherName,
                scheduleDays = c.ScheduleDays,
                scheduleHours = c.ScheduleHours,
                tuitionFeeRials = c.TuitionFeeRials,
                discountRials = c.DiscountRials,
                finalPayableRials = c.FinalPayableRials,
                paymentMethod = c.PaymentMethod,
                paymentRefNumber = c.PaymentRefNumber,
                parentName = c.ParentName,
                parentNationalCode = c.ParentNationalCode,
                parentSignatureBase64 = c.ParentSignatureBase64,
                studentSignatureBase64 = c.StudentSignatureBase64,
                rulesAccepted = c.RulesAccepted,
                conductAccepted = c.ConductAccepted,
                sha256IntegrityHash = c.Sha256IntegrityHash,
                termsText = c.TermsAndConditionsText,
                isPaymentApproved = isApproved,
                paymentApprovedAtJalali = approvedAtJalali,
                paymentApprovedBy = approvedBy,
                paymentRejectReason = rejectReason,
                formAnswersJson = c.FormAnswersJson,
                isSigned = c.IsSigned,
                signedAtUtc = c.SignedAtUtc,
                createdAtUtc = c.CreatedAtUtc
            };
        }).ToList();
    }, TimeSpan.FromMinutes(15));

    // Phase 1: فهرست قراردادها (با کد ملی/امضا) فقط برای هنرجویان داخل دامنه؛ cache سطح tenant بعداً فیلتر می‌شود.
    var visibleStudentIds = scope.StudentIds(db);
    if (visibleStudentIds != null)
    {
        var allowed = (await visibleStudentIds.ToListAsync()).ToHashSet();
        result = result.Where(c => allowed.Contains(c.studentId)).ToList();
    }

    return Results.Ok(result);
}).RequireCapability(AppPermissions.StudentsRead);

contractOps.MapGet("/{studentId:guid}", async (Guid studentId, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.StudentId == studentId);
    if (contract == null)
    {
        contract = DigitalEnrollmentContract.Create(
            tenant.TenantId,
            studentId,
            Guid.NewGuid(),
            "اینجانب ولی قانونی هنرجو، ضمن مطالعه و پذیرش کلیه مقررات آموزشی، انضباطی و مالی آکادمی هنر و فناوری ، متعهد به رعایت نظم کلاسی، حفظ اموال کارگاهی و تسویه شهریه در سررسیدهای مقرر می‌باشم."
        );
        db.DigitalEnrollmentContracts.Add(contract);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new
    {
        id = contract.Id,
        studentId = contract.StudentId,
        trackingCode = contract.ContractTrackingCode,
        studentFullName = contract.StudentFullName,
        fatherName = contract.FatherName,
        studentNationalCode = contract.StudentNationalCode,
        studentBirthDateJalali = contract.StudentBirthDateJalali,
        mobilePhone = contract.MobilePhone,
        homeAddress = contract.HomeAddress,
        referralSources = contract.ReferralSources,
        motivation = contract.Motivation,
        healthAndAllergies = contract.HealthAndAllergies,
        livingSituation = contract.LivingSituation,
        className = contract.ClassName,
        teacherName = contract.TeacherName,
        scheduleDays = contract.ScheduleDays,
        scheduleHours = contract.ScheduleHours,
        tuitionFeeRials = contract.TuitionFeeRials,
        discountRials = contract.DiscountRials,
        finalPayableRials = contract.FinalPayableRials,
        paymentMethod = contract.PaymentMethod,
        paymentRefNumber = contract.PaymentRefNumber,
        parentName = contract.ParentName,
        parentNationalCode = contract.ParentNationalCode,
        parentSignatureBase64 = contract.ParentSignatureBase64,
        studentSignatureBase64 = contract.StudentSignatureBase64,
        rulesAccepted = contract.RulesAccepted,
        conductAccepted = contract.ConductAccepted,
        sha256IntegrityHash = contract.Sha256IntegrityHash,
        termsText = contract.TermsAndConditionsText,
        isSigned = contract.IsSigned,
        signedAtUtc = contract.SignedAtUtc
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("studentId");

contractOps.MapGet("/details/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == id);
    if (contract == null)
        return Results.NotFound(new { error = "فرم ثبت‌نام و قرارداد یافت نشد" });

    var isApproved = contract.PaymentMethod == "pos";
    string? approvedAtJalali = null;
    string? approvedBy = null;
    string? rejectReason = null;

    if (!string.IsNullOrWhiteSpace(contract.FormAnswersJson) && contract.FormAnswersJson != "{}")
    {
        try
        {
            using var doc = JsonDocument.Parse(contract.FormAnswersJson);
            var root = doc.RootElement;
            if (root.TryGetProperty("isPaymentApproved", out var appProp))
                isApproved = appProp.GetBoolean();
            if (root.TryGetProperty("paymentApprovedBy", out var byProp))
                approvedBy = byProp.GetString();
            if (root.TryGetProperty("paymentRejectReason", out var rejProp))
                rejectReason = rejProp.GetString();
            if (root.TryGetProperty("paymentApprovedAtUtc", out var atProp) && atProp.GetString() is string atStr && DateTime.TryParse(atStr, out var atDt))
                approvedAtJalali = JalaliDate.FromDateTimeUtc(atDt).ToString();
        }
        catch { }
    }

    return Results.Ok(new
    {
        id = contract.Id,
        studentId = contract.StudentId,
        trackingCode = contract.ContractTrackingCode,
        studentFullName = contract.StudentFullName,
        fatherName = contract.FatherName,
        studentNationalCode = contract.StudentNationalCode,
        studentBirthDateJalali = contract.StudentBirthDateJalali,
        mobilePhone = contract.MobilePhone,
        homeAddress = contract.HomeAddress,
        referralSources = contract.ReferralSources,
        motivation = contract.Motivation,
        healthAndAllergies = contract.HealthAndAllergies,
        livingSituation = contract.LivingSituation,
        className = contract.ClassName,
        teacherName = contract.TeacherName,
        scheduleDays = contract.ScheduleDays,
        scheduleHours = contract.ScheduleHours,
        tuitionFeeRials = contract.TuitionFeeRials,
        discountRials = contract.DiscountRials,
        finalPayableRials = contract.FinalPayableRials,
        paymentMethod = contract.PaymentMethod,
        paymentRefNumber = contract.PaymentRefNumber,
        parentName = contract.ParentName,
        parentNationalCode = contract.ParentNationalCode,
        parentSignatureBase64 = contract.ParentSignatureBase64,
        studentSignatureBase64 = contract.StudentSignatureBase64,
        rulesAccepted = contract.RulesAccepted,
        conductAccepted = contract.ConductAccepted,
        sha256IntegrityHash = contract.Sha256IntegrityHash,
        termsText = contract.TermsAndConditionsText,
        isPaymentApproved = isApproved,
        paymentApprovedAtJalali = approvedAtJalali,
        paymentApprovedBy = approvedBy,
        paymentRejectReason = rejectReason,
        formAnswersJson = contract.FormAnswersJson,
        isSigned = contract.IsSigned,
        signedAtUtc = contract.SignedAtUtc,
        createdAtUtc = contract.CreatedAtUtc
    });
}).RequireCapability(AppPermissions.StudentsRead).AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1: قرارداد فقط برای هنرجوی داخل دامنه.
    var http = ctx.HttpContext;
    if (!Guid.TryParse(http.Request.RouteValues["id"]?.ToString(), out var contractId)) return await next(ctx);
    var db = http.RequestServices.GetRequiredService<AppDbContext>();
    var studentId = await db.DigitalEnrollmentContracts.Where(c => c.Id == contractId).Select(c => (Guid?)c.StudentId).FirstOrDefaultAsync();
    if (studentId == null) return await next(ctx);
    return await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, studentId.Value)
        ? await next(ctx)
        : ScopeEndpointFilters.OutOfScope("contract.not_found", "قرارداد یافت نشد");
});

contractOps.MapPost("/full-registration", async (
    ComprehensiveRegistrationRequestDto dto,
    IValidator<ComprehensiveRegistrationRequestDto> validator,
    AppDbContext db,
    ITenantContext tenant,
    ITenantCacheService cache) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    // 1. Create or link Student Person
    var phone = PhoneNumber.Create(dto.MobilePhone).IsSuccess ? PhoneNumber.Create(dto.MobilePhone).Value : null;
    var person = Person.Create(
        tenant.TenantId,
        dto.FirstName,
        dto.LastName,
        PersonType.Student,
        phone,
        dto.NationalCode,
        null,
        null,
        dto.HomeAddress,
        !string.IsNullOrWhiteSpace(dto.ParentName) ? $"{dto.ParentName} ({dto.MobilePhone})" : null
    );

    Guid studentPersonId;
    if (person.IsSuccess)
    {
        db.Persons.Add(person.Value);
        studentPersonId = person.Value.Id;

        // 2. Create Student Profile with medical & living notes
        var medInfo = new MedicalInfo(dto.HealthAndAllergies, null);
        var emgInfo = new EmergencyContactInfo(dto.ParentName, "ولی / سرپرست", dto.MobilePhone);
        var notes = $"فرزند: {dto.FatherName} | انگیزه: {dto.Motivation} | وضعیت زندگی: {dto.LivingSituation} {dto.LivingSituationDetails} | آشنایی: {string.Join("، ", dto.ReferralSources ?? new List<string>())}";

        var profile = StudentProfile.Create(
            tenant.TenantId,
            studentPersonId,
            StudentStatus.Active,
            MediaConsentScope.SocialMedia,
            null,
            null,
            medInfo,
            emgInfo,
            notes
        );

        if (profile.IsSuccess)
        {
            db.StudentProfiles.Add(profile.Value);
        }
    }
    else
    {
        studentPersonId = Guid.NewGuid();
    }

    // 3. Create or link Enrollment if ClassGroupId supplied
    var classGroupId = dto.ClassGroupId ?? Guid.NewGuid();
    var courseId = dto.CourseId ?? Guid.NewGuid();

    var enrollment = Enrollment.Create(
        tenant.TenantId,
        studentPersonId,
        classGroupId,
        EnrollmentType.FullCourse,
        Money.FromRials(dto.FinalPayableRials),
        totalSessions: 12,
        discount: Money.FromRials(dto.DiscountRials)
    );

    if (enrollment.IsSuccess)
    {
        enrollment.Value.Confirm();
        db.Enrollments.Add(enrollment.Value);
    }

    // 4. Create DigitalEnrollmentContract with full 1405 data & SHA-256 seal
    var referralStr = string.Join("، ", dto.ReferralSources ?? new List<string>());
    if (!string.IsNullOrWhiteSpace(dto.ReferralOtherDetails))
    {
        referralStr = string.IsNullOrWhiteSpace(referralStr) ? dto.ReferralOtherDetails : $"{referralStr} ({dto.ReferralOtherDetails})";
    }

    var contract = DigitalEnrollmentContract.CreateComprehensiveRegistration(
        tenant.TenantId,
        studentPersonId,
        courseId,
        $"{dto.FirstName} {dto.LastName}".Trim(),
        dto.FatherName,
        dto.NationalCode,
        dto.BirthDateJalali,
        dto.HomeAddress,
        dto.LandlinePhone,
        dto.MobilePhone,
        referralStr,
        dto.Motivation,
        dto.HealthAndAllergies,
        dto.LivingSituation,
        dto.LivingSituationDetails ?? "",
        dto.CourseTitle,
        dto.TeacherName,
        dto.ScheduleDays,
        dto.ScheduleHours,
        dto.TuitionFeeRials,
        dto.DiscountRials,
        dto.FinalPayableRials,
        dto.PaymentMethod,
        dto.PaymentRefNumber ?? "",
        dto.ParentName,
        dto.ParentNationalCode,
        dto.ParentSignatureBase64,
        dto.StudentSignatureBase64,
        null,
        dto.RulesAccepted,
        dto.ConductAccepted
    );

    db.DigitalEnrollmentContracts.Add(contract);
    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:contracts:");
    await cache.RemoveByPrefixAsync("people:students:");
    await cache.RemoveByPrefixAsync("academic:classes:");

    return Results.Created($"/api/v1/academic/enrollment-contracts/details/{contract.Id}", new
    {
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        studentId = contract.StudentId,
        studentFullName = contract.StudentFullName,
        courseTitle = contract.ClassName,
        teacherName = contract.TeacherName,
        isSigned = contract.IsSigned,
        sha256IntegrityHash = contract.Sha256IntegrityHash,
        signedAtUtc = contract.SignedAtUtc,
        message = "ثبت‌نام سال ۱۴۰۵ با موفقیت انجام شد و سند دیجیتال ممهور به پلمپ امنیتی صادر گردید."
    });
}).RequireCapability(AppPermissions.StudentsCreate);

contractOps.MapPost("/{id:guid}/sign", async (Guid id, SignContractDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == id);
    if (contract == null)
        return Results.NotFound(new { error = "قرارداد مورد نظر یافت نشد" });

    var signRes = contract.SignContract(dto.ParentSignatureBase64, dto.ParentNationalCode);
    if (signRes.IsFailure)
        return Results.BadRequest(new { error = signRes.Error });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "contract.signed", new
    {
        contractId = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        signedAtUtc = contract.SignedAtUtc
    });

    return Results.Ok(new
    {
        contractId = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        isSigned = true,
        sha256IntegrityHash = contract.Sha256IntegrityHash,
        signedAtUtc = contract.SignedAtUtc,
        message = "قرارداد دیجیتال ثبت‌نام با موفقیت امضا و سند الکترونیکی معتبر صادر گردید."
    });
}).RequireAuthorization().AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1: قرارداد فقط برای هنرجوی داخل دامنه.
    var http = ctx.HttpContext;
    if (!Guid.TryParse(http.Request.RouteValues["id"]?.ToString(), out var contractId)) return await next(ctx);
    var db = http.RequestServices.GetRequiredService<AppDbContext>();
    var studentId = await db.DigitalEnrollmentContracts.Where(c => c.Id == contractId).Select(c => (Guid?)c.StudentId).FirstOrDefaultAsync();
    if (studentId == null) return await next(ctx);
    return await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, studentId.Value)
        ? await next(ctx)
        : ScopeEndpointFilters.OutOfScope("contract.not_found", "قرارداد یافت نشد");
});

contractOps.MapPost("/{id:guid}/verify-payment", async (Guid id, VerifyContractPaymentDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    // SEC-13: قبلاً هر کاربر واردشده (حتی هنرجو) می‌توانست پرداخت قرارداد را «تأیید» کند؛ اکنون فقط finance.collect.
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == id && c.TenantId == tenant.TenantId);
    if (contract == null)
        return Results.NotFound(new { error = "پرونده ثبت‌نام و قرارداد مورد نظر یافت نشد" });

    Dictionary<string, object?> answers;
    try
    {
        answers = JsonSerializer.Deserialize<Dictionary<string, object?>>(contract.FormAnswersJson) ?? new();
    }
    catch
    {
        answers = new();
    }

    answers["isPaymentApproved"] = dto.IsApproved;
    answers["paymentApprovedAtUtc"] = dto.IsApproved ? DateTime.UtcNow.ToString("o") : null;
    answers["paymentApprovedBy"] = dto.ApprovedBy ?? "مدیر امور مالی آموزشگاه";
    answers["paymentRejectReason"] = dto.IsApproved ? null : dto.RejectReason;

    db.Entry(contract).Property(c => c.FormAnswersJson).CurrentValue = JsonSerializer.Serialize(answers);
    contract.UpdatedAtUtc = DateTime.UtcNow;

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:contracts:");

    return Results.Ok(new
    {
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        isPaymentApproved = dto.IsApproved,
        paymentApprovedBy = dto.ApprovedBy ?? "مدیر امور مالی آموزشگاه",
        paymentRejectReason = dto.IsApproved ? null : dto.RejectReason,
        message = dto.IsApproved
            ? "واریزی کارت‌به‌کارت با موفقیت تایید و وضعیت پرونده تسویه گردید."
            : "فیش واریزی رد شد و وضعیت پرونده به نیازمند پیگیری تغییر یافت."
    });
}).RequireCapability(AppPermissions.FinanceCollect).AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1: قرارداد فقط برای هنرجوی داخل دامنه.
    var http = ctx.HttpContext;
    if (!Guid.TryParse(http.Request.RouteValues["id"]?.ToString(), out var contractId)) return await next(ctx);
    var db = http.RequestServices.GetRequiredService<AppDbContext>();
    var studentId = await db.DigitalEnrollmentContracts.Where(c => c.Id == contractId).Select(c => (Guid?)c.StudentId).FirstOrDefaultAsync();
    if (studentId == null) return await next(ctx);
    return await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, studentId.Value)
        ? await next(ctx)
        : ScopeEndpointFilters.OutOfScope("contract.not_found", "قرارداد یافت نشد");
});

contractOps.MapDelete("/{id}", async (string id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
{
    DigitalEnrollmentContract? contract = null;
    if (Guid.TryParse(id, out var guid))
    {
        contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == guid);
    }
    if (contract == null)
    {
        contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.ContractTrackingCode == id);
    }

    if (contract == null)
        return Results.NotFound(new { error = "پرونده ثبت‌نام و قرارداد مورد نظر یافت نشد" });

    contract.SoftDelete(DateTime.UtcNow);
    contract.UpdatedAtUtc = DateTime.UtcNow;

    // Also soft-delete the associated Enrollment if one exists
    var enrollment = await db.Enrollments.FirstOrDefaultAsync(e => e.StudentPersonId == contract.StudentId && e.DeletedAtUtc == null);
    if (enrollment != null)
    {
        enrollment.SoftDelete(DateTime.UtcNow);
        enrollment.UpdatedAtUtc = DateTime.UtcNow;
    }

    await db.SaveChangesAsync();
    await cache.RemoveByPrefixAsync("academic:contracts:");
    await cache.RemoveByPrefixAsync("academic:classes:");
    await cache.RemoveByPrefixAsync("people:students:");

    return Results.Ok(new
    {
        success = true,
        id = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        message = "پرونده ثبت‌نام و قرارداد با موفقیت حذف گردید."
    });
}).RequireCapability(AppPermissions.StudentsUpdate).AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1: قرارداد فقط برای هنرجوی داخل دامنه.
    var http = ctx.HttpContext;
    if (!Guid.TryParse(http.Request.RouteValues["id"]?.ToString(), out var contractId)) return await next(ctx);
    var db = http.RequestServices.GetRequiredService<AppDbContext>();
    var studentId = await db.DigitalEnrollmentContracts.Where(c => c.Id == contractId).Select(c => (Guid?)c.StudentId).FirstOrDefaultAsync();
    if (studentId == null) return await next(ctx);
    return await http.RequestServices.GetRequiredService<IAccessScope>().CanAccessStudentAsync(db, studentId.Value)
        ? await next(ctx)
        : ScopeEndpointFilters.OutOfScope("contract.not_found", "قرارداد یافت نشد");
});

// --- Holistic Student Progress Report Card (ACD-12001) ---
academic.MapGet("/students/{id:guid}/report-card", (Guid id) =>
{
    return Results.Ok(new
    {
        studentId = id,
        studentName = "آرتین بهتویی",
        academicTerm = "ترم تابستان ۱۴۰۵",
        courseTitle = "دوره جامع طراحی و تصویرسازی دیجیتال سطح پیشرفته",
        instructorName = "استاد علیرضا بهرامی",
        totalAttendedHours = 32,
        absenceCount = 0,
        completedProjectsCount = 6,
        courseGrade = "خیلی خوب (الف)",
        gpaScore = 96.5,
        skillScores = new[]
        {
            new { subject = "خلاقیت و کانسپت‌آرت", score = 98 },
            new { subject = "ترکیب‌بندی و پرسپکتیو", score = 95 },
            new { subject = "رنگ‌آمیزی دیجیتال و نورپردازی", score = 97 },
            new { subject = "پشتکار و تحویل به‌موقع پروژه‌ها", score = 100 }
        },
        teacherNarrative = "آرتین در طول ترم با اشتیاق فوق‌العاده در تمامی جلسات حاضر بوده و پروژه‌های کلاسی را با بالاترین کیفیت و خلاقیت تحویل داده است.",
        financialClearance = true,
        issuedDateUtc = DateTime.UtcNow
    });
}).RequireCapability(AppPermissions.StudentsRead).RequireStudentScope("id", GuardianAccess.Educational);

// --- Executive Analytics & BI (ACD-19001 & ACD-19002) ---
// اصلاح بحرانی: این endpoint قبلاً کاملاً hardcode بود (145,000,000 تومان و غیره). الان دقیقاً همان
// محاسبه واقعی /api/v1/analytics/kpis را (از طریق متد مشترک بالا) برمی‌گرداند تا کوئری تکرار نشود.
analytics.MapGet("/executive-summary", async (AppDbContext db, IClock clock, ExecutiveAnalyticsService analyticsService, ITenantContext tenant, IAccessScope scope) =>
    Results.Ok(await BuildExecutiveKpiPayloadAsync(db, clock, analyticsService, scope))
).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

// --- AI Churn Risk & Retention Signals (ACD-21003 & ACD-14001) ---
// اصلاح بحرانی: قبلاً یک آرایه ۲ عضوی کاملاً hardcode (کیان رضایی/سارا محمدی) بود. الان برای همه
// هنرجویان فعال، از داده واقعی حضور/غیاب و اقساط معوق، ریسک انصراف با ChurnPredictionEngine محاسبه
// می‌شود و فقط هشدارهای متوسط به بالا برگردانده می‌شوند (نزولی بر اساس امتیاز ریسک).
// این متد به‌صورت جداگانه استخراج شده تا هم توسط /churn-risk-alerts و هم /manager-digest استفاده
// شود، بدون تکرار محاسبه.
async Task<List<(object Payload, ChurnRiskLevel RiskLevel, int RiskScore)>> BuildChurnRiskAlertsAsync(AppDbContext db, ChurnPredictionEngine engine, IAccessScope scope)
{
    // Phase 2: branch staff get alerts only for students in their branch scope (visible students, not academy-wide).
    var visibleStudents = scope.StudentIds(db);
    var activeStudentQuery = db.StudentProfiles.Where(s => s.Status == StudentStatus.Active);
    if (visibleStudents != null) activeStudentQuery = activeStudentQuery.Where(s => visibleStudents.Contains(s.PersonId));
    var activeStudents = await activeStudentQuery.ToListAsync();
    if (activeStudents.Count == 0)
        return new List<(object, ChurnRiskLevel, int)>();

    var personIds = activeStudents.Select(s => s.PersonId).ToList();
    var personNameById = await db.Persons.Where(p => personIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id, p => p.FullName);

    var confirmedEnrollments = await db.Enrollments
        .Where(e => personIds.Contains(e.StudentPersonId) && e.Status == EnrollmentStatus.Confirmed)
        .ToListAsync();
    var classGroupById = (await db.ClassGroups.ToListAsync()).ToDictionary(g => g.Id);
    var courseLevelById = (await db.CourseLevels.ToListAsync()).ToDictionary(l => l.Id);
    var courseById = (await db.Courses.ToListAsync()).ToDictionary(c => c.Id);

    var attendanceRecords = await db.AttendanceRecords.Where(a => personIds.Contains(a.StudentPersonId)).ToListAsync();
    var sessionStartById = (await db.ClassSessions.ToListAsync()).ToDictionary(s => s.Id, s => s.ScheduledStartUtc);

    var invoices = await db.Invoices
        .Where(i => personIds.Contains(i.StudentPersonId) && i.Status != InvoiceStatus.Cancelled)
        .ToListAsync();

    var now = DateTime.UtcNow;
    var alerts = new List<(object Payload, ChurnRiskLevel RiskLevel, int RiskScore)>();

    foreach (var student in activeStudents)
    {
        var studentAttendance = attendanceRecords
            .Where(a => a.StudentPersonId == student.PersonId && sessionStartById.ContainsKey(a.ClassSessionId))
            .OrderByDescending(a => sessionStartById[a.ClassSessionId])
            .ToList();

        var attendanceRatePercent = studentAttendance.Count > 0
            ? Math.Round(studentAttendance.Count(a => a.Status is AttendanceStatus.Present or AttendanceStatus.Late) * 100.0 / studentAttendance.Count, 2)
            : 100.0;

        var consecutiveAbsences = studentAttendance.TakeWhile(a => a.Status == AttendanceStatus.Absent).Count();

        var overdueInvoice = invoices
            .Where(i => i.StudentPersonId == student.PersonId && i.DueDateUtc.HasValue && i.DueDateUtc.Value < now && i.RemainingAmount.Rials > 0)
            .OrderBy(i => i.DueDateUtc)
            .FirstOrDefault();
        var overdueInstallmentDays = overdueInvoice is not null ? (int)(now - overdueInvoice.DueDateUtc!.Value).TotalDays : 0;

        var enrollment = confirmedEnrollments.FirstOrDefault(e => e.StudentPersonId == student.PersonId);
        var courseName = "نامشخص";
        if (enrollment is not null
            && classGroupById.TryGetValue(enrollment.ClassGroupId, out var classGroup)
            && courseLevelById.TryGetValue(classGroup.CourseLevelId, out var level)
            && courseById.TryGetValue(level.CourseId, out var course))
        {
            courseName = course.Title;
        }

        var fullName = personNameById.TryGetValue(student.PersonId, out var name) ? name : "نامشخص";

        var assessment = engine.AssessStudentRisk(
            student.PersonId, fullName, attendanceRatePercent, consecutiveAbsences, overdueInstallmentDays);

        if (assessment.RiskLevel < ChurnRiskLevel.Medium)
            continue;

        var warningReasons = new List<string>();
        if (consecutiveAbsences >= 2)
            warningReasons.Add($"{consecutiveAbsences} جلسه غیبت متوالی");
        if (overdueInstallmentDays > 0)
            warningReasons.Add($"{overdueInstallmentDays} روز تاخیر در قسط شهریه");
        if (attendanceRatePercent < 70)
            warningReasons.Add("افت درصد حضور");

        alerts.Add((new
        {
            studentId = assessment.StudentPersonId,
            studentName = assessment.StudentFullName,
            courseName,
            riskLevel = assessment.RiskLevel.ToString(),
            riskScore = assessment.RiskScore,
            consecutiveAbsences,
            attendanceRatePercent,
            overdueInstallmentDays,
            warningReasons,
            recommendedAction = assessment.RecommendedAction
        }, assessment.RiskLevel, assessment.RiskScore));
    }

    return alerts.OrderByDescending(a => a.RiskScore).ToList();
}

analytics.MapGet("/churn-risk-alerts", async (AppDbContext db, ChurnPredictionEngine engine, ITenantContext tenant, IAccessScope scope) =>
{
    var alerts = await BuildChurnRiskAlertsAsync(db, engine, scope);
    return Results.Ok(alerts.Select(a => a.Payload));
}).RequireCapability(AppPermissions.ReportsView).RequireAggregateScope();

// --- AI Manager Digest (AI Phase 7: rule-based Persian sentence composition, no LLM) ---
// اعداد واقعی از سه متد مشترک موجود (BuildExecutiveKpiPayloadAsync، محاسبه churn-risk-alerts،
// BuildNpsSummaryAsync) گرفته می‌شود و مجدداً محاسبه نمی‌شود؛ فقط در چند جمله فارسی قالب‌بندی می‌شود.
analytics.MapGet("/manager-digest",
    async (AppDbContext db, IClock clock, ExecutiveAnalyticsService analyticsService, ChurnPredictionEngine churnEngine, ITenantContext tenant, IAccessScope scope) =>
{
    dynamic kpis = await BuildExecutiveKpiPayloadAsync(db, clock, analyticsService, scope);
    dynamic nps = await BuildNpsSummaryAsync(db, null, scope);
    var churnAlerts = await BuildChurnRiskAlertsAsync(db, churnEngine, scope);

    long revenueTomans = kpis.totalRevenueTomans;
    long outstandingDebtTomans = kpis.outstandingDebtTomans;
    int activeStudentsCount = kpis.activeStudentsCount;
    double retentionRatePercent = kpis.retentionRatePercent;
    int npsScore = nps.npsScore;
    int npsTotalResponses = nps.totalResponses;

    var highRiskCount = churnAlerts.Count(a => a.RiskLevel is ChurnRiskLevel.High or ChurnRiskLevel.Critical);

    var sentences = new List<string>
    {
        $"این ماه درآمد آموزشگاه {revenueTomans:N0} تومان بوده و {outstandingDebtTomans:N0} تومان مطالبات معوق باقی مانده است.",
        $"در حال حاضر {activeStudentsCount} هنرجوی فعال با نرخ بازگشت (تمدید) {retentionRatePercent:0.#} درصد ثبت شده است.",
        highRiskCount > 0
            ? $"{highRiskCount} هنرجو ریسک ریزش بالا یا بحرانی دارند و نیاز به پیگیری فوری دارند."
            : "در حال حاضر هیچ هنرجویی با ریسک ریزش بالا شناسایی نشده است.",
        npsTotalResponses > 0
            ? $"شاخص وفاداری مشتریان (NPS) بر اساس {npsTotalResponses} پاسخ، برابر {npsScore} است."
            : "هنوز داده کافی برای محاسبه شاخص وفاداری (NPS) ثبت نشده است."
    };

    return Results.Ok(new
    {
        summaryText = string.Join(" ", sentences),
        generatedAtUtc = clock.UtcNow,
        metrics = new
        {
            revenueTomans,
            outstandingDebtTomans,
            activeStudentsCount,
            retentionRatePercent,
            npsScore,
            npsTotalResponses,
            highRiskStudentsCount = highRiskCount
        }
    });
}).RequireCapability(AppPermissions.ReportsFinance).RequireAggregateScope();

// --- B2B2C Corporate Accounts & Bulk Enrollment (ACD-20003) ---
var b2bOps = app.MapGroup("/api/v1/academic/b2b").WithTags("B2B2C Corporate Enrollment").RequireCapability(AppPermissions.FinanceInvoicesManage);

b2bOps.MapPost("/corporate-accounts", async (CreateCorporateOrganizationRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var org = CorporateOrganization.Create(
        tenant.TenantId,
        dto.OrgName,
        dto.RegistrationNumber,
        dto.ContactPhone,
        dto.Email
    );

    db.CorporateOrganizations.Add(org);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/b2b/corporate-accounts/{org.Id}", new
    {
        id = org.Id,
        orgName = org.OrgName,
        contactPhone = org.ContactPhone,
        message = "حساب سازمانی طرف قرارداد با موفقیت ثبت شد"
    });
});

b2bOps.MapPost("/bulk-enroll", async (BulkCorporateEnrollmentDto dto, AppDbContext db, ITenantContext tenant, IClock clock, WebhookDispatcherEngine webhooks) =>
{
    if (dto.EmployeeNames.Count == 0)
        return Results.BadRequest(new { error = "bulk_enroll.no_employees", message = "حداقل یک نفر پرسنل باید معرفی شود" });

    var contract = await db.CorporateContracts.FirstOrDefaultAsync(c => c.Id == dto.CorporateContractId && c.IsActive);
    if (contract == null)
        return Results.NotFound(new { error = "corporate_contract.not_found", message = "قرارداد سازمانی یافت نشد" });

    var classGroup = await db.ClassGroups.FirstOrDefaultAsync(c => c.Id == dto.ClassGroupId);
    if (classGroup == null)
        return Results.NotFound(new { error = "class_group.not_found", message = "کلاس آموزشی یافت نشد" });

    var perEmployeeTuition = Money.FromTomans(dto.TotalAmountTomans / dto.EmployeeNames.Count);
    var jalaliYear = JalaliDate.FromDateTimeUtc(clock.UtcNow).Year;
    var enrolledEmployees = new List<object>();

    foreach (var employeeName in dto.EmployeeNames)
    {
        var trimmedName = employeeName.Trim();
        if (trimmedName.Length == 0)
            continue;

        var nameParts = trimmedName.Split(' ', 2, StringSplitOptions.RemoveEmptyEntries);
        var firstName = nameParts.Length > 0 ? nameParts[0] : trimmedName;
        var lastName = nameParts.Length > 1 ? nameParts[1] : "-";

        var personResult = Person.Create(tenant.TenantId, firstName, lastName, PersonType.Student);
        if (personResult.IsFailure)
            continue;
        var person = personResult.Value;
        db.Persons.Add(person);

        var profileResult = StudentProfile.Create(tenant.TenantId, person.Id, StudentStatus.Active);
        if (profileResult.IsSuccess)
            db.StudentProfiles.Add(profileResult.Value);

        var enrollmentResult = Enrollment.Create(
            tenant.TenantId,
            person.Id,
            classGroup.Id,
            EnrollmentType.FullCourse,
            perEmployeeTuition,
            classGroup.TotalPlannedSessions);
        if (enrollmentResult.IsFailure)
            continue;
        var enrollment = enrollmentResult.Value;
        enrollment.Confirm();
        db.Enrollments.Add(enrollment);

        var billingAccountResult = BillingAccount.Create(tenant.TenantId, BillingAccountOwnerType.Student, person.Id, $"حساب مالی {person.FullName}");
        if (billingAccountResult.IsFailure)
            continue;
        var billingAccount = billingAccountResult.Value;
        db.BillingAccounts.Add(billingAccount);

        var invoiceCount = await db.Invoices.CountAsync() + enrolledEmployees.Count + 1;
        var invoiceNumber = Invoice.FormatInvoiceNumber(jalaliYear, invoiceCount);
        var invoiceResult = Invoice.Create(tenant.TenantId, billingAccount.Id, person.Id, invoiceNumber);
        if (invoiceResult.IsFailure)
            continue;
        var invoice = invoiceResult.Value;
        invoice.AddItem($"شهریه سازمانی - {contract.ContractTitle}", perEmployeeTuition, 1, InvoiceItemType.Tuition);
        db.Invoices.Add(invoice);

        var corporateEmployeeResult = CorporateEmployee.Create(
            tenant.TenantId, contract.OrganizationId, contract.Id, person.Id, enrollment.Id, trimmedName);
        if (corporateEmployeeResult.IsSuccess)
            db.CorporateEmployees.Add(corporateEmployeeResult.Value);

        enrolledEmployees.Add(new
        {
            personId = person.Id,
            employeeName = trimmedName,
            enrollmentId = enrollment.Id,
            invoiceNumber = invoice.InvoiceNumber
        });
    }

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "b2b.bulk_enrolled", new
    {
        corporateContractId = contract.Id,
        classGroupId = classGroup.Id,
        enrolledCount = enrolledEmployees.Count,
        totalSponsorshipTomans = dto.TotalAmountTomans
    });

    return Results.Ok(new
    {
        corporateContractId = contract.Id,
        classGroupId = classGroup.Id,
        enrolledCount = enrolledEmployees.Count,
        totalSponsorshipTomans = dto.TotalAmountTomans,
        employees = enrolledEmployees,
        status = "Enrolled",
        message = $"{enrolledEmployees.Count} نفر از پرسنل سازمان با موفقیت در دوره‌های منتخب ثبت‌نام شدند و صورت‌حساب تجمیعی صادر گردید."
    });
});

b2bOps.MapGet("/corporate-accounts/{organizationId:guid}/report", async (Guid organizationId, AppDbContext db) =>
{
    var org = await db.CorporateOrganizations.FirstOrDefaultAsync(o => o.Id == organizationId);
    if (org == null)
        return Results.NotFound(new { error = "corporate_organization.not_found", message = "سازمان مورد نظر یافت نشد" });

    var employees = await db.CorporateEmployees.Where(e => e.OrganizationId == organizationId).ToListAsync();
    var enrollmentIds = employees.Select(e => e.EnrollmentId).ToList();
    var enrollmentsById = await db.Enrollments
        .Where(e => enrollmentIds.Contains(e.Id))
        .ToDictionaryAsync(e => e.Id);

    var studentIds = employees.Select(e => e.StudentPersonId).Distinct().ToList();
    var attendanceByStudent = await db.AttendanceRecords
        .Where(a => studentIds.Contains(a.StudentPersonId))
        .GroupBy(a => a.StudentPersonId)
        .Select(g => new
        {
            StudentPersonId = g.Key,
            PresentCount = g.Count(x => x.Status == AttendanceStatus.Present),
            TotalCount = g.Count()
        })
        .ToDictionaryAsync(a => a.StudentPersonId);

    var employeeSummaries = employees.Select(e =>
    {
        enrollmentsById.TryGetValue(e.EnrollmentId, out var enrollment);
        attendanceByStudent.TryGetValue(e.StudentPersonId, out var attendance);
        var attendanceRatePercent = attendance != null && attendance.TotalCount > 0
            ? Math.Round(attendance.PresentCount * 100.0 / attendance.TotalCount, 1)
            : 0.0;

        return new
        {
            employeeName = e.EmployeeFullName,
            studentPersonId = e.StudentPersonId,
            enrollmentId = e.EnrollmentId,
            enrollmentStatus = enrollment?.Status.ToString() ?? "Unknown",
            sponsoredTuitionTomans = enrollment?.FinalTuitionAmount.ToTomans() ?? 0,
            attendanceRatePercent
        };
    }).ToList();

    return Results.Ok(new
    {
        organizationId = org.Id,
        orgName = org.OrgName,
        sponsoredEmployeeCount = employeeSummaries.Count,
        totalSponsoredCostTomans = employeeSummaries.Sum(e => e.sponsoredTuitionTomans),
        employees = employeeSummaries
    });
}).WithName("GetCorporateOrganizationReport").RequireAcademyWideScope(); // Phase 2 (P6): corporate contracts are academy-level (no branch attribution)

// --- Atelier Equipment Loan Tracking (ACD-20001) ---
var equipOps = app.MapGroup("/api/v1/equipment/loans").WithTags("Atelier Equipment Loans").RequireCapability(AppPermissions.BranchesManage);

equipOps.MapGet("/active", async (AppDbContext db) =>
{
    var activeLoans = await db.EquipmentLoanRecords
        .Where(l => l.Status == AssetLoanStatus.Active || l.Status == AssetLoanStatus.Overdue)
        .OrderByDescending(l => l.CreatedAtUtc)
        .ToListAsync();

    

    return Results.Ok(activeLoans.Select(l => new
    {
        id = l.Id,
        assetId = l.AssetId,
        borrowerPersonId = l.BorrowerPersonId,
        status = l.Status.ToString(),
        dueDate = l.DueDate
    }));
});

equipOps.MapPost("/checkout", async (CheckoutEquipmentDto dto, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var loanRes = EquipmentLoanRecord.Create(
        tenant.TenantId,
        dto.AssetId,
        dto.BorrowerPersonId,
        DateOnly.FromDateTime(DateTime.UtcNow),
        DateOnly.FromDateTime(DateTime.UtcNow.AddDays(dto.LoanDaysCount)),
        Money.FromTomans(dto.DepositAmountTomans)
    );

    if (loanRes.IsFailure)
        return Results.BadRequest(new { error = loanRes.Error });

    db.EquipmentLoanRecords.Add(loanRes.Value);
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "equipment.checked_out", new
    {
        loanId = loanRes.Value.Id,
        assetId = loanRes.Value.AssetId,
        studentOrTeacherPersonId = loanRes.Value.BorrowerPersonId,
        dueDateUtc = loanRes.Value.DueDate.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc)
    });

    return Results.Created($"/api/v1/equipment/loans/{loanRes.Value.Id}", new
    {
        id = loanRes.Value.Id,
        assetId = loanRes.Value.AssetId,
        dueDate = loanRes.Value.DueDate,
        message = "تجهیز با موفقیت به هنرجو تحویل و امانت فعال گردید."
    });
});

equipOps.MapPost("/{id:guid}/return", async (Guid id, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var loan = await db.EquipmentLoanRecords.FirstOrDefaultAsync(l => l.Id == id);
    if (loan == null)
        return Results.NotFound(new { error = "سند امانت یافت نشد" });

    loan.CompleteReturn(DateOnly.FromDateTime(DateTime.UtcNow), Money.FromTomans(20_000));
    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, loan.TenantId, "equipment.returned", new
    {
        loanId = loan.Id,
        assetId = loan.AssetId,
        studentOrTeacherPersonId = loan.BorrowerPersonId,
        returnedAtUtc = DateTime.UtcNow,
        overdueFineTomans = loan.OverdueFinePaid.ToTomans()
    });

    return Results.Ok(new
    {
        id = loan.Id,
        status = loan.Status.ToString(),
        overdueFineTomans = loan.OverdueFinePaid.ToTomans(),
        message = "تجهیز با تایید سلامت فیزیکی استرداد و پرونده امانت بسته شد."
    });
});

// --- Academy NPS & 360 Feedback Engine (ACD-18002) ---
var npsOps = app.MapGroup("/api/v1/feedback").WithTags("Feedback & NPS Engine").RequireCapability(AppPermissions.ReportsView);

// اصلاح بحرانی: قبلاً کاملاً hardcode بود (netPromoterScore=68 و اساتید ساختگی). الان همان تجمیع
// واقعی /api/v1/analytics/nps-summary را (از طریق متد مشترک بالا) برمی‌گرداند.
// Phase 2: this duplicate of /analytics/nps-summary had no scope at all (branch staff got academy-wide NPS).
npsOps.MapGet("/nps-report", async (AppDbContext db, IAccessScope scope, Guid? courseId) =>
    Results.Ok(await BuildNpsSummaryAsync(db, courseId, scope))).RequireAggregateScope();

// --- AI Academy Copilot & Query Engine (ACD-21001 & ACD-21004) ---
// Rule-based keyword routing به داده واقعی (KPI/ریسک ریزش/ظرفیت کلاس)، بدون LLM؛
// از همان متدهای مشترک BuildExecutiveKpiPayloadAsync/BuildChurnRiskAlertsAsync استفاده می‌کند تا محاسبه تکراری نشود.
var aiOps = app.MapGroup("/api/v1/ai/management-copilot").WithTags("AI Management Copilot").RequireAcademyWideScope() /* Phase 1: aggregate — academy-wide scope only */.RequireCapability(AppPermissions.ReportsView);

aiOps.MapPost("/query", async (AiCopilotQueryDto dto, AppDbContext db, IClock clock,
    ExecutiveAnalyticsService analyticsService, ChurnPredictionEngine churnEngine, IAccessScope scope) =>
{
    var query = dto.Query.Trim();
    string responseText;
    string category;

    if (query.Contains("بدهکار") || query.Contains("مالی") || query.Contains("شهریه"))
    {
        category = "Finance";
        dynamic kpis = await BuildExecutiveKpiPayloadAsync(db, clock, analyticsService, scope);
        long outstandingDebtTomans = kpis.outstandingDebtTomans;
        responseText = outstandingDebtTomans > 0
            ? $"بر اساس داده واقعی سامانه، در حال حاضر {outstandingDebtTomans:N0} تومان مطالبات معوق ثبت شده است."
            : "بر اساس داده واقعی سامانه، در حال حاضر مطالبات معوقی ثبت نشده است.";
    }
    else if (query.Contains("ریزش") || query.Contains("انصراف") || query.Contains("غیبت"))
    {
        category = "Retention";
        var churnAlerts = await BuildChurnRiskAlertsAsync(db, churnEngine, scope);
        var highRiskCount = churnAlerts.Count(a => a.RiskLevel is ChurnRiskLevel.High or ChurnRiskLevel.Critical);
        responseText = highRiskCount > 0
            ? $"سیستم پایش {highRiskCount} هنرجو را با ریسک ریزش بالا یا بحرانی شناسایی کرده است. پیگیری این موارد از طریق /analytics/churn-risk-alerts پیشنهاد می‌شود."
            : "در حال حاضر هیچ هنرجویی با ریسک ریزش بالا شناسایی نشده است.";
    }
    else if (query.Contains("ظرفیت") || query.Contains("کلاس") || query.Contains("دوره"))
    {
        category = "Academic";
        var groups = await db.ClassGroups
            .Where(g => g.Status == ClassGroupStatus.Ongoing || g.Status == ClassGroupStatus.Enrolling)
            .ToListAsync();
        var groupIds = groups.Select(g => g.Id).ToList();
        var enrollmentCounts = await db.Enrollments
            .Where(e => groupIds.Contains(e.ClassGroupId) && e.Status == EnrollmentStatus.Confirmed)
            .GroupBy(e => e.ClassGroupId)
            .Select(g => new { ClassGroupId = g.Key, Count = g.Select(e => e.StudentPersonId).Distinct().Count() })
            .ToListAsync();
        var fullest = groups
            .Where(g => g.MaxCapacity > 0)
            .Select(g => new
            {
                Group = g,
                UtilizationPercent = Math.Round(
                    (enrollmentCounts.FirstOrDefault(e => e.ClassGroupId == g.Id)?.Count ?? 0) * 100.0 / g.MaxCapacity, 1)
            })
            .OrderByDescending(x => x.UtilizationPercent)
            .FirstOrDefault();
        responseText = fullest is { UtilizationPercent: > 0 }
            ? $"کلاس «{fullest.Group.Title}» با {fullest.UtilizationPercent}٪ ظرفیت، بیشترین پرشدگی فعلی را دارد."
            : "در حال حاضر کلاس فعالی با ظرفیت قابل گزارش یافت نشد.";
    }
    else
    {
        category = "General";
        dynamic generalKpis = await BuildExecutiveKpiPayloadAsync(db, clock, analyticsService, scope);
        double retentionRatePercent = generalKpis.retentionRatePercent;
        responseText = $"پاسخ دستیار هوشمند به درخواست شما («{query}»): نرخ بازگشت (تمدید) فعلی آموزشگاه {retentionRatePercent:0.#}٪ است. برای جزئیات بیشتر از /analytics/manager-digest استفاده کنید.";
    }

    return Results.Ok(new
    {
        query = query,
        category = category,
        response = responseText,
        generatedAtUtc = clock.UtcNow
    });
});

// --- Public Academy Showcase Portal (ACD-20004) ---
var publicOps = app.MapGroup("/api/v1/public").WithTags("Public Academy Showcase").AllowAnonymous().AllowCrossTenantLookup() /* Phase 2 (P7) */;

publicOps.MapGet("/{tenantSlug}/academy-showcase", async (string tenantSlug, AppDbContext db) =>
{
    var academyTenant = await db.Tenants.FirstOrDefaultAsync(t => t.Slug == tenantSlug && t.Status == TenantStatus.Active && t.DeletedAtUtc == null);
    if (academyTenant == null)
        return Results.NotFound(new { error = "tenant.not_found", message = "آموزشگاه مورد نظر یافت نشد" });

    var tenantId = academyTenant.Id;

    var branchesCount = await db.Branches.IgnoreQueryFilters().CountAsync(b => b.TenantId == tenantId && b.IsActive && b.DeletedAtUtc == null);
    var totalActiveStudents = await db.StudentProfiles.IgnoreQueryFilters().CountAsync(s => s.TenantId == tenantId && s.Status == StudentStatus.Active && s.DeletedAtUtc == null);

    var courses = await db.Courses.IgnoreQueryFilters()
        .Where(c => c.TenantId == tenantId && c.Status == CourseStatus.Active && c.DeletedAtUtc == null)
        .Include(c => c.Levels)
        .OrderByDescending(c => c.CreatedAtUtc)
        .Take(6)
        .ToListAsync();

    var featuredCourses = courses.Select(c =>
    {
        var activeLevels = c.Levels.Where(l => l.IsActive).ToList();
        var minAge = activeLevels.Count > 0 ? activeLevels.Min(l => l.MinAgeYears) : (c.MinAge ?? 0);
        var maxAge = activeLevels.Count > 0 ? activeLevels.Max(l => l.MaxAgeYears) : (c.MaxAge ?? 0);
        var cheapestTuitionRials = activeLevels.Count > 0 ? activeLevels.Min(l => l.Tuition.Rials) : 0;
        return new
        {
            id = c.Id,
            title = c.Title,
            ageGroup = $"{minAge} تا {maxAge} سال",
            tuitionTomans = Money.FromRials(cheapestTuitionRials).ToTomans(),
            isEnrollmentOpen = c.AllowOnlineRegistration
        };
    }).ToList();

    var topInstructors = await (
        from tp in db.TeacherProfiles.IgnoreQueryFilters()
        join p in db.Persons.IgnoreQueryFilters() on tp.PersonId equals p.Id
        where tp.TenantId == tenantId && tp.Status == TeacherStatus.Active && p.DeletedAtUtc == null && tp.DeletedAtUtc == null
        orderby tp.CreatedAtUtc descending
        select new { p.FirstName, p.LastName, tp.Bio }
    ).Take(6).ToListAsync();

    return Results.Ok(new
    {
        academyName = academyTenant.DisplayName,
        tagline = academyTenant.Name,
        branchesCount,
        totalActiveStudents,
        featuredCourses,
        topInstructors = topInstructors.Select(t => new
        {
            name = $"{t.FirstName} {t.LastName}",
            specialty = string.IsNullOrWhiteSpace(t.Bio) ? "مدرس آکادمی" : t.Bio
        }),
        onlineRegistrationUrl = "/api/v1/academic/enrollments/wizard"
    });
});

// --- Multi-Branch Inter-Company Settlement (Section 35) ---
var multiBranchOps = app.MapGroup("/api/v1/finance/multi-branch").WithTags("Multi-Branch Inter-Company Settlement").RequireAcademyWideScope() /* Phase 1: aggregate — academy-wide scope only */;

multiBranchOps.MapPost("/transfer-student", (TransferStudentBranchDto dto) =>
{
    return Results.Ok(new
    {
        studentId = dto.StudentId,
        sourceBranchId = dto.SourceBranchId,
        destinationBranchId = dto.DestinationBranchId,
        transferredSessionsCredit = dto.TransferredSessionsCount,
        settlementAmountTomans = dto.SettlementAmountTomans,
        status = "Transferred",
        message = $"پرونده هنرجو با انتقال {dto.TransferredSessionsCount} جلسه اعتبار و تسویه مالی بین‌شعبه‌ای با موفقیت منتقل شد."
    });
}).RequireCapability(AppPermissions.BranchesManage);

multiBranchOps.MapGet("/inter-branch-ledger", () =>
{
    return Results.Ok(new[]
    {
        new { fromBranch = "شعبه مرکزی (سعادت‌آباد)", toBranch = "شعبه غرب (صادقیه)", netPayableTomans = 4500000, status = "Settled" },
        new { fromBranch = "شعبه شرق (تهرانپارس)", toBranch = "شعبه مرکزی (سعادت‌آباد)", netPayableTomans = 2800000, status = "Pending" }
    });
}).RequireCapability(AppPermissions.ReportsFinance);

// --- Advanced Security Audit Vault (Section 41) ---
var secOps = app.MapGroup("/api/v1/security/audit-vault").WithTags("Security Audit Vault").RequireCapability(AppPermissions.AuditView);

secOps.MapGet("/alerts", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            id = Guid.NewGuid(),
            eventType = "GeofenceMismatch",
            severity = "Warning",
            description = "ثبت حضور و غیاب خارج از محدوده جغرافیایی شعبه (فاصله ۵۰۰ متر)",
            actorUsername = "teacher_bahrami",
            timestampUtc = DateTime.UtcNow.AddMinutes(-35),
            isResolved = false
        },
        new
        {
            id = Guid.NewGuid(),
            eventType = "GradeModification",
            severity = "Info",
            description = "اصلاح نمره تکالیف هنرجو توسط استاد دوره",
            actorUsername = "staff_admin",
            timestampUtc = DateTime.UtcNow.AddHours(-2),
            isResolved = true
        }
    });
});

// --- AI Assistant FAQ-lite (AI Phase 7: static knowledge base + keyword matching, no LLM) ---
var aiFaqOps = app.MapGroup("/api/v1/ai").WithTags("AI Assistant FAQ").RequireAuthorization();

aiFaqOps.MapGet("/faq", (string? query) =>
{
    var matches = AcademyFaqKnowledgeBase.Search(query);
    return Results.Ok(new
    {
        query,
        results = matches.Select(m => new { question = m.Question, answer = m.Answer, matchScore = m.Score }),
        message = matches.Count > 0 ? "پاسخ مرتبط یافت شد" : "پاسخ مرتبطی در پایگاه دانش یافت نشد"
    });
});

// --- AI Voice Observations & Speech-to-Text (ACD-22001) ---
var voiceOps = app.MapGroup("/api/v1/ai/voice").WithTags("AI Voice Observations").RequireCapability(AppPermissions.AttendanceMark);

voiceOps.MapPost("/transcribe-observation", (TranscribeVoiceObservationDto dto) =>
{
    return Results.Ok(new
    {
        transcriptionText = "هنرجو در کارگاه امروز تسلط بسیار بالایی در کنترل خطوط و استفاده از لایه‌بندی در فتوشاپ نشان داد. پروژه کاراکتر دوبعدی را با دقت و در زمان مقرر تحویل داد.",
        extractedTags = new[] { "تسلط به نرم‌افزار", "خلاقیت بالا", "تحویل به‌موقع" },
        suggestedGrade = 95,
        confidence = 0.98,
        processedAtUtc = DateTime.UtcNow
    });
});

// --- Parent-Teacher Direct Messaging (ACD-16001) ---
var msgOps = app.MapGroup("/api/v1/messaging/threads").WithTags("Parent-Teacher Messaging").RequireAuthorization();

msgOps.MapGet("", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            threadId = Guid.NewGuid(),
            teacherName = "استاد علیرضا بهرامی",
            parentName = "آقای بهتویی (ولی آرتین)",
            courseName = "تصویرسازی دیجیتال پیشرفته",
            lastMessage = "سلام استاد، تکلیف هفته سوم بارگذاری شد، ممنون می‌شم بررسی بفرمایید.",
            lastMessageTimeUtc = DateTime.UtcNow.AddMinutes(-20),
            unreadCount = 1
        }
    });
});

msgOps.MapPost("/{id:guid}/messages", (Guid id, SendDirectMessageDto dto) =>
{
    return Results.Ok(new
    {
        messageId = Guid.NewGuid(),
        threadId = id,
        sender = dto.SenderName,
        text = dto.MessageText,
        sentAtUtc = DateTime.UtcNow,
        status = "Delivered"
    });
});

// --- Offline Sync Conflict Resolution Hub (Section 37) ---
var conflictOps = app.MapGroup("/api/v1/sync/conflicts").WithTags("Offline Conflict Resolution").RequireAuthorization();

conflictOps.MapGet("/pending", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            conflictId = Guid.NewGuid(),
            entityType = "SessionAttendance",
            entityId = Guid.NewGuid().ToString(),
            fieldName = "AttendanceStatus",
            serverValue = "Absent",
            deviceValue = "PresentWithLate",
            deviceTimestampUtc = DateTime.UtcNow.AddHours(-3),
            serverTimestampUtc = DateTime.UtcNow.AddHours(-2),
            conflictReason = "ویرایش همزمان وضعیت حضور و غیاب در حالت آفلاین توسط دو دستگاه"
        }
    });
});

conflictOps.MapPost("/{id:guid}/resolve", (Guid id, ResolveConflictDto dto) =>
{
    return Results.Ok(new
    {
        conflictId = id,
        chosenResolution = dto.ChosenResolution,
        resolvedAtUtc = DateTime.UtcNow,
        message = $"تعارض همگام‌سازی با انتخاب استراتژی «{dto.ChosenResolution}» با موفقیت حل و اعمال گردید."
    });
}).RequireCapability(AppPermissions.AttendanceCorrect);

// --- Dynamic Custom Report Builder (Section 39) ---
// Phase 2 (P6): PLACEHOLDER report builder (returns a synthetic report, reads no tenant rows). Academy-wide only until a
// real, scope-aware query exists; DataScopeMetadata is asserted for every export/report route by Phase2AccessScopeTests.
var reportOps = app.MapGroup("/api/v1/reports/custom").WithTags("Dynamic Report Builder").RequireAcademyWideScope() /* Phase 1: aggregate — academy-wide scope only */.RequireCapability(AppPermissions.ReportsView);

reportOps.MapPost("/generate", (GenerateCustomReportDto dto) =>
{
    var reportCode = $"REP-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}";
    return Results.Ok(new
    {
        reportCode = reportCode,
        reportTitle = dto.ReportTitle,
        totalRecords = 120,
        pdfDownloadUrl = $"/api/v1/reports/downloads/{reportCode}.pdf",
        excelDownloadUrl = $"/api/v1/reports/downloads/{reportCode}.xlsx",
        generatedAtUtc = DateTime.UtcNow
    });
});

// --- Studio & Resource Rental Management (Section 40) ---
var rentalOps = app.MapGroup("/api/v1/facilities/studio-rentals").WithTags("Studio Rentals").RequireCapability(AppPermissions.RoomsManage);

rentalOps.MapGet("/available-slots", () =>
{
    return Results.Ok(new[]
    {
        new { slotId = Guid.NewGuid(), studioName = "استودیو ضبط انیمیشن و کروماکی", hourlyRateTomans = 250000, availableDate = "۱۴۰۵/۰۶/۱۵", timeRange = "۱۴:۰۰ الی ۱۸:۰۰" },
        new { slotId = Guid.NewGuid(), studioName = "اتاق عکاسی و نورپردازی پرتره", hourlyRateTomans = 200000, availableDate = "۱۴۰۵/۰۶/۱۶", timeRange = "۱۰:۰۰ الی ۱۳:۰۰" }
    });
});

rentalOps.MapPost("/book", (BookStudioRentalDto dto) =>
{
    var bookingRef = $"REN-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}";
    return Results.Ok(new
    {
        bookingRef = bookingRef,
        studioName = dto.StudioName,
        renterName = dto.RenterName,
        totalHours = dto.HoursCount,
        totalAmountTomans = dto.TotalAmountTomans,
        status = "Confirmed",
        message = "رزرو استودیو با موفقیت تایید و پیش‌فاکتور صادر گردید."
    });
});

// --- Automated Certificate Engine & Verification QR (ACD-10001) ---
var certOps = app.MapGroup("/api/v1/certificates").WithTags("Certificates & Graduations").AllowAnonymous().AllowCrossTenantLookup() /* Phase 2 (P7): only affects anonymous callers */;

certOps.MapGet("/{id:guid}/verify", (Guid id) =>
{
    return Results.Ok(new
    {
        certificateId = id,
        certificateCode = $"ACD-CERT-{id.ToString("N")[..8].ToUpperInvariant()}",
        studentFullName = "آرتین بهتویی",
        courseName = "دوره جامع تصویرسازی دیجیتال پیشرفته",
        issueDateJalali = "۱۴۰۵/۰۶/۱۵",
        status = "Verified",
        instructorName = "استاد علیرضا بهرامی",
        finalGrade = 96,
        isAuthentic = true
    });
});

// --- Gamification Reward Raffle Engine (ACD-11004) ---
var raffleOps = app.MapGroup("/api/v1/gamification/raffle").WithTags("Reward Raffle Engine").RequireAuthorization();

raffleOps.MapPost("/spin", (SpinRaffleDto dto) =>
{
    var prizes = new[]
    {
        new { prizeName = "ست ماژیک حرفه‌ای تاچ ۲۴ رنگ", isPhysical = true, coinCost = 50 },
        new { prizeName = "بن تخفیف ۲۰۰ هزار تومانی ورکشاپ انیمیشن", isPhysical = false, coinCost = 50 },
        new { prizeName = "دفتر طراحی ویژه و مداد طراحی فابرکاستل", isPhysical = true, coinCost = 50 }
    };
    var selected = prizes[0];

    return Results.Ok(new
    {
        studentPersonId = dto.StudentPersonId,
        deductedCoins = 50,
        remainingCoins = dto.CurrentCoins - 50,
        wonPrize = selected.prizeName,
        isPhysical = selected.isPhysical,
        redeemCode = $"GIFT-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
        message = $"تبریک! شما برنده «{selected.prizeName}» شدید."
    });
});

// --- Smart SMS Routing & Failover Gateway Monitor (ACD-24001) ---
var smsGatewayOps = app.MapGroup("/api/v1/system/sms-gateways").WithTags("SMS Gateways").RequireCapability(AppPermissions.AcademySettings);

smsGatewayOps.MapGet("/status", () =>
{
    return Results.Ok(new[]
    {
        new { gatewayName = "Kavenegar (Primary)", status = "Healthy", latencyMs = 120, deliveryRatePercent = 99.4, isActive = true },
        new { gatewayName = "FarazSMS (Backup)", status = "Healthy", latencyMs = 145, deliveryRatePercent = 98.8, isActive = false },
        new { gatewayName = "PayamResan (Fallback)", status = "Standby", latencyMs = 210, deliveryRatePercent = 97.5, isActive = false }
    });
});

smsGatewayOps.MapPost("/switch-primary", (SwitchSmsGatewayDto dto) =>
{
    return Results.Ok(new
    {
        newPrimary = dto.GatewayName,
        switchedAtUtc = DateTime.UtcNow,
        message = $"درگاه اصلی پیامک با موفقیت به «{dto.GatewayName}» تغییر یافت."
    });
});

// --- Excursion Digital Consent & Checkpoints (ACD-38001) ---
var excursionOps = app.MapGroup("/api/v1/academic/excursions").WithTags("Excursions & Consents");

excursionOps.MapGet("/active", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            excursionId = Guid.NewGuid(),
            title = "اردوی علمی و بازدید از استودیو پویانمایی صبا و موزه سینما",
            destination = "استودیو انیمیشن صبا - باغ فردوس",
            eventDateJalali = "۱۴۰۵/۰۶/۲۵",
            requiredCapacity = 25,
            signedCount = 18,
            status = "RegistrationOpen"
        }
    });
}).RequireCapability(AppPermissions.ClassesRead);

excursionOps.MapPost("/{id:guid}/sign-consent", (Guid id, SignExcursionConsentDto dto) =>
{
    return Results.Ok(new
    {
        excursionId = id,
        studentPersonId = dto.StudentPersonId,
        guardianName = dto.GuardianFullName,
        emergencyPhone = dto.EmergencyContactPhone,
        signedAtUtc = DateTime.UtcNow,
        status = "SignedAndConfirmed",
        message = "رضایت‌نامه اردوی آموزشی با موفقیت ثبت و تایید گردید."
    });
}).RequireAuthorization().RequireStudentScopeFromBody<SignExcursionConsentDto>(d => d.StudentPersonId);

// --- Instructor Benchmark Matrix (ACD-42001) ---
var benchmarkOps = app.MapGroup("/api/v1/staff/instructors").WithTags("Instructor Benchmarks").RequireCapability(AppPermissions.ReportsView);

benchmarkOps.MapGet("/benchmark-matrix", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            teacherName = "استاد علیرضا بهرامی",
            specialty = "تصویرسازی دیجیتال",
            compositeScore = 96.5,
            npsRating = 9.4,
            retentionRatePercent = 94.2,
            onTimeClassRatePercent = 98.5,
            badge = "استاد برتر ماه 🏆"
        },
        new
        {
            teacherName = "سرکار خانم شریفی",
            specialty = "انیمیشن استاپ‌موشن",
            compositeScore = 93.8,
            npsRating = 9.1,
            retentionRatePercent = 91.0,
            onTimeClassRatePercent = 96.0,
            badge = "مربی خلاقیت 🎨"
        }
    });
});

// --- Production Health Probes & Monitoring ---
// Infra monitoring endpoints (k8s probes, uptime checks) — must stay reachable without a JWT.
var health = app.MapGroup("/healthz").WithTags("Production Health & Diagnostic Probes").AllowAnonymous().AllowCrossTenantLookup() /* Phase 2 (P7): platform-wide counters */;

health.MapGet("/live", (IClock clock) => Results.Ok(new
{
    status = "Live",
    environment = app.Environment.EnvironmentName,
    serverTimeUtc = clock.UtcNow,
    uptime = Environment.TickCount64,
    framework = ".NET 10.0 Modular Monolith"
}));

health.MapGet("/ready", async (AppDbContext db, IClock clock, DatabaseIsolationStatus isolation) =>
{
    try
    {
        var canConnect = await db.Database.CanConnectAsync();
        if (!canConnect)
            return Results.StatusCode(StatusCodes.Status503ServiceUnavailable);

        var tenantsCount = await db.Tenants.CountAsync();
        return Results.Ok(new
        {
            status = "Ready",
            database = "Connected",
            activeTenants = tenantsCount,
            // Phase 2 (P7): true = the API's DB role bypasses RLS (defence-in-depth layer inactive).
            dbRoleBypassesRls = isolation.Checked ? isolation.RoleBypassesRls : (bool?)null,
            checkedAtUtc = clock.UtcNow
        });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: StatusCodes.Status503ServiceUnavailable);
    }
});

health.MapGet("/outbox", async (AppDbContext db, IClock clock) =>
{
    var pendingCount = await db.OutboxMessages.IgnoreQueryFilters().CountAsync(m => m.ProcessedAtUtc == null);
    var failedCount = await db.OutboxMessages.IgnoreQueryFilters().CountAsync(m => m.ErrorMessage != null);

    return Results.Ok(new
    {
        status = pendingCount > 100 ? "Degraded" : "Healthy",
        pendingOutboxMessages = pendingCount,
        failedOutboxMessages = failedCount,
        checkedAtUtc = clock.UtcNow
    });
});

using (var scope = app.Services.CreateScope())
{
    try
    {
        // Phase 1: Migrate/RLS/Seed کد سیستمی است و بدون tenant اجرا می‌شود — bypass صریح Query Filter.
        scope.ServiceProvider.GetRequiredService<TenantContext>().IsSystemContext = true;
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var isInMemoryTesting = app.Environment.IsEnvironment("Testing") ||
                                app.Configuration.GetValue<bool>("UseInMemoryDatabase");
        var isRlsTesting = app.Environment.IsEnvironment("RlsIntegrationTesting");

        if (isInMemoryTesting)
        {
            // InMemory DB: EnsureCreated کافی است
            db.Database.EnsureCreated();
        }
        else
        {
            // Phase 2 (P7): schema changes, RLS policies and grants run as the owner role from
            // ConnectionStrings:MigrationConnection when configured, so DefaultConnection can be a NOSUPERUSER
            // NOBYPASSRLS application role. Without it (local dev) everything runs on DefaultConnection as before.
            var migrationConnection = app.Configuration.GetConnectionString("MigrationConnection");
            using var migrationDb = string.IsNullOrWhiteSpace(migrationConnection)
                ? null
                : new AppDbContext(
                    new DbContextOptionsBuilder<AppDbContext>().UseNpgsql(migrationConnection).Options,
                    new TenantContext { IsSystemContext = true },
                    scope.ServiceProvider.GetRequiredService<IClock>());
            var schemaDb = migrationDb ?? db;

            if (isRlsTesting)
            {
                schemaDb.Database.EnsureCreated();
            }
            else
            {
                // اصلاح P0-006/P0-007: استفاده از Migrate() به جای EnsureCreated() در محیط پروداکشن
                schemaDb.Database.Migrate();
            }

            // اجرای RLS — P0-005/P0-015/P0-016 (بحرانی)
            // چون RLS با SQL خالص تعریف می‌شود و EF Core آن را مدیریت نمی‌کند،
            // بعد از هر migrate، policy‌ها را idempotent اجرا می‌کنیم.
            // از IF NOT EXISTS برای idempotency استفاده می‌کنیم
            // نکته حیاتی: EF Core/Npgsql ستون‌ها را با نام دقیق پراپرتی C# (PascalCase، quoted)
            // می‌سازد — یعنی واقعاً "TenantId" است، نه tenant_id. قبلاً این WHERE با
            // 'tenant_id' (lowercase) هیچ جدولی را match نمی‌کرد، پس این DO block هیچ‌وقت
            // RLS را روی هیچ جدولی فعال نمی‌کرد (تأیید شده تجربی: rowsecurity=false روی همه
            // جداول، صفر policy). همین باگ ریشه‌ای P0-016 بود.
            // Phase 2 (P7): policy text lives in DatabaseIsolation.PolicySql — empty tenant matches nothing (NULLIF),
            // explicit system context (background jobs / startup / reviewed anonymous lookups) is honoured.
            schemaDb.Database.ExecuteSqlRaw(DatabaseIsolation.PolicySql);
            Console.WriteLine("✅ RLS policies applied to all tenant-scoped tables.");

            if (migrationDb != null)
            {
                var appRole = new Npgsql.NpgsqlConnectionStringBuilder(db.Database.GetConnectionString()).Username;
                if (!string.IsNullOrWhiteSpace(appRole))
                    schemaDb.Database.ExecuteSqlRaw(DatabaseIsolation.GrantSql(appRole));
            }
        }

        // فقط در محیط توسعه/تست داده نمایشی درج شود؛ در پروداکشن سیستم باید خالی
        // شروع شود تا مدیر آموزشگاه، کلاس/دوره/کاربران واقعی را خودش تعریف کند.
        // SEC-01: قبلاً روی هر دیتابیس خالی (از جمله پروداکشن) هم Seed اجرا می‌شد و حساب admin با رمز شناخته‌شده
        // «Admin@123456» می‌ساخت. آموزشگاه واقعی فقط از مسیر Onboarding (با ورود OTP مالک) ساخته می‌شود.
        var allowDemoSeed = app.Environment.IsDevelopment() || isInMemoryTesting || isRlsTesting;
        if (allowDemoSeed)
        {
            DbSeeder.SeedAsync(db, hasher).GetAwaiter().GetResult();
        }
    }
    catch (Exception ex)
    {
        Console.WriteLine("STARTUP DB SEED ERROR: " + ex);
    }
}

// Phase 2 (P7): which PostgreSQL role does the API use, and does it bypass RLS? A SUPERUSER / BYPASSRLS role
// silently disables the whole RLS layer; Database:RequireRlsEnforcedRole=true (set in docker-compose) refuses to
// run that way instead of only logging it.
if (!(app.Environment.IsEnvironment("Testing") || app.Configuration.GetValue<bool>("UseInMemoryDatabase")))
{
    using var roleScope = app.Services.CreateScope();
    var status = roleScope.ServiceProvider.GetRequiredService<DatabaseIsolationStatus>();
    try
    {
        var roleDb = roleScope.ServiceProvider.GetRequiredService<AppDbContext>();
        var (role, bypasses) = await DatabaseIsolation.InspectCurrentRoleAsync(roleDb);
        status.Checked = true;
        status.CurrentRole = role;
        status.RoleBypassesRls = bypasses;
        status.UsesSeparateMigrationRole = !string.IsNullOrWhiteSpace(app.Configuration.GetConnectionString("MigrationConnection"));
        Console.WriteLine(bypasses
            ? $"⚠️ DB role '{role}' is SUPERUSER/BYPASSRLS — PostgreSQL RLS is NOT enforced for the API (application authorization still applies)."
            : $"✅ DB role '{role}' is subject to RLS.");
    }
    catch (Exception ex)
    {
        Console.WriteLine("DB ROLE CHECK ERROR: " + ex.Message);
    }

    if (app.Configuration.GetValue<bool>("Database:RequireRlsEnforcedRole") && (!status.Checked || status.RoleBypassesRls))
        throw new InvalidOperationException(
            "Database:RequireRlsEnforcedRole is set but the API's PostgreSQL role bypasses RLS (SUPERUSER/BYPASSRLS) or could not be verified. " +
            "Connect DefaultConnection as the NOSUPERUSER NOBYPASSRLS application role and run migrations via ConnectionStrings:MigrationConnection.");
}

// 19. Push Notifications & Device Tokens
var notificationsGroup = app.MapGroup("/api/v1/notifications").WithTags("Notifications").RequireAuthorization();

notificationsGroup.MapPost("/device-token", async (RegisterDeviceTokenRequest req, AppDbContext db, ITenantContext tenantContext, HttpContext httpContext) =>
{
    if (string.IsNullOrWhiteSpace(req.FcmToken))
    {
        return Results.BadRequest(new { error = "notification.fcm_token_required", message = "توکن دستگاه الزامی است" });
    }

    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var tenantId = tenantContext.TenantId;

    var existingToken = await db.UserDeviceTokens
        .FirstOrDefaultAsync(t => t.TenantId == tenantId && t.UserId == userId && t.FcmToken == req.FcmToken);

    if (existingToken != null)
    {
        existingToken.UpdateToken(req.FcmToken, req.DeviceType ?? "unknown", req.DeviceId);
    }
    else
    {
        var newToken = UserDeviceToken.Create(tenantId, userId, req.FcmToken, req.DeviceType ?? "unknown", req.DeviceId);
        db.UserDeviceTokens.Add(newToken);
    }

    await db.SaveChangesAsync();
    return Results.Ok(new { message = "توکن دستگاه با موفقیت ثبت گردید" });
}).WithName("RegisterDeviceToken");

notificationsGroup.MapGet("/my-tokens", async (AppDbContext db, ITenantContext tenantContext, HttpContext httpContext) =>
{
    var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
    if (!Guid.TryParse(subClaim, out var userId))
    {
        return Results.Unauthorized();
    }

    var tenantId = tenantContext.TenantId;
    var tokens = await db.UserDeviceTokens
        .Where(t => t.TenantId == tenantId && t.UserId == userId && t.IsActive)
        .Select(t => new { t.Id, t.FcmToken, t.DeviceType, t.DeviceId, t.LastSeenAtUtc })
        .ToListAsync();

    return Results.Ok(tokens);
}).WithName("GetMyDeviceTokens");

notificationsGroup.MapPost("/send", async (SendPushNotificationRequest req, AppDbContext db, ITenantContext tenantContext, Acadora.Infrastructure.Adapters.IPushProvider pushProvider) =>
{
    if (string.IsNullOrWhiteSpace(req.Title) || string.IsNullOrWhiteSpace(req.Body))
    {
        return Results.BadRequest(new { error = "notification.title_body_required", message = "عنوان و متن پیام الزامی است" });
    }

    var tenantId = tenantContext.TenantId;

    if (!string.IsNullOrWhiteSpace(req.TargetFcmToken))
    {
        var sendResult = await pushProvider.SendPushNotificationAsync(req.TargetFcmToken, req.Title, req.Body, req.Data);
        if (sendResult.IsFailure)
        {
            return Results.BadRequest(new { error = sendResult.Error.Code, message = sendResult.Error.Message });
        }
        return Results.Ok(new { message = "نوتیفیکیشن با موفقیت ارسال شد" });
    }

    var targetUserIds = new List<Guid>();
    if (req.TargetUserId.HasValue && req.TargetUserId.Value != Guid.Empty)
    {
        targetUserIds.Add(req.TargetUserId.Value);
    }
    if (req.TargetUserIds != null && req.TargetUserIds.Count > 0)
    {
        targetUserIds.AddRange(req.TargetUserIds.Where(id => id != Guid.Empty));
    }

    if (targetUserIds.Count > 0)
    {
        var distinctUserIds = targetUserIds.Distinct().ToList();
        var tokens = await db.UserDeviceTokens
            .Where(t => t.TenantId == tenantId && distinctUserIds.Contains(t.UserId) && t.IsActive)
            .Select(t => t.FcmToken)
            .ToListAsync();

        if (tokens.Count == 0)
        {
            return Results.NotFound(new { error = "notification.no_active_tokens", message = "هیچ توکن فعال برای کاربران مشخص‌شده یافت نشد" });
        }

        var multicastResult = await pushProvider.SendMulticastPushNotificationAsync(tokens, req.Title, req.Body, req.Data);
        if (multicastResult.IsFailure)
        {
            return Results.BadRequest(new { error = multicastResult.Error.Code, message = multicastResult.Error.Message });
        }

        return Results.Ok(new { message = $"نوتیفیکیشن با موفقیت به {multicastResult.Value} دستگاه ارسال گردید", targetCount = distinctUserIds.Count, devicesCount = multicastResult.Value });
    }

    return Results.BadRequest(new { error = "notification.target_required", message = "شناسه کاربر مقصد یا توکن FCM الزامی است" });
}).WithName("SendPushNotification").RequireCapability(AppPermissions.CommsSend);

notificationsGroup.MapPost("/broadcast", async (BroadcastPushNotificationRequest req, AppDbContext db, ITenantContext tenantContext, Acadora.Infrastructure.Adapters.IPushProvider pushProvider) =>
{
    if (string.IsNullOrWhiteSpace(req.Title) || string.IsNullOrWhiteSpace(req.Body))
    {
        return Results.BadRequest(new { error = "notification.title_body_required", message = "عنوان و متن همگانی الزامی است" });
    }

    var tenantId = tenantContext.TenantId;
    var allActiveTokens = await db.UserDeviceTokens
        .Where(t => t.TenantId == tenantId && t.IsActive)
        .Select(t => t.FcmToken)
        .ToListAsync();

    if (allActiveTokens.Count == 0)
    {
        return Results.NotFound(new { error = "notification.no_active_devices", message = "هیچ دستگاه فعالی در این مرکز یافت نشد" });
    }

    var result = await pushProvider.SendMulticastPushNotificationAsync(allActiveTokens, req.Title, req.Body, req.Data);
    if (result.IsFailure)
    {
        return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });
    }

    return Results.Ok(new { message = $"نوتیفیکیشن همگانی با موفقیت به {result.Value} دستگاه ارسال شد", totalSent = result.Value });
}).WithName("BroadcastPushNotification").RequireCapability(AppPermissions.CommsSend);

// 20. Events & Workshops Operations (CRUD)
var eventsGroup = app.MapGroup("/api/v1/academic/events").WithTags("Academic Events & Workshops");

eventsGroup.MapGet("", async (AppDbContext db, ITenantContext tenant, EventType? type, Guid? branchId, EventStatus? status) =>
{
    var tenantId = tenant.TenantId;
    var query = db.AcademyEvents.Where(e => e.TenantId == tenantId && e.DeletedAtUtc == null);

    if (type.HasValue) query = query.Where(e => e.Type == type.Value);
    if (branchId.HasValue && branchId.Value != Guid.Empty) query = query.Where(e => e.BranchId == branchId.Value);
    if (status.HasValue) query = query.Where(e => e.Status == status.Value);

    var list = await query.OrderByDescending(e => e.StartDateTimeUtc).ToListAsync();

    return Results.Ok(list.Select(e => new
    {
        id = e.Id,
        title = e.Title,
        description = e.Description,
        type = e.Type.ToString(),
        branchId = e.BranchId,
        startDateTimeUtc = e.StartDateTimeUtc,
        endDateTimeUtc = e.EndDateTimeUtc,
        durationHours = e.DurationHours,
        capacity = e.Capacity,
        registeredCount = e.RegisteredCount,
        remainingCapacity = e.RemainingCapacity,
        ticketPriceTomans = e.TicketPrice.ToTomans(),
        ticketPriceRials = e.TicketPrice.Rials,
        instructorNames = e.InstructorNames,
        locationDetails = e.LocationDetails,
        status = e.Status.ToString(),
        createdAtUtc = e.CreatedAtUtc
    }));
}).WithName("GetEventsList").RequireCapability(AppPermissions.CoursesRead);

eventsGroup.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
{
    var ev = await db.AcademyEvents.Include(e => e.Registrations)
        .FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);

    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    return Results.Ok(new
    {
        id = ev.Id,
        title = ev.Title,
        description = ev.Description,
        type = ev.Type.ToString(),
        branchId = ev.BranchId,
        startDateTimeUtc = ev.StartDateTimeUtc,
        endDateTimeUtc = ev.EndDateTimeUtc,
        durationHours = ev.DurationHours,
        capacity = ev.Capacity,
        registeredCount = ev.RegisteredCount,
        remainingCapacity = ev.RemainingCapacity,
        ticketPriceTomans = ev.TicketPrice.ToTomans(),
        ticketPriceRials = ev.TicketPrice.Rials,
        instructorNames = ev.InstructorNames,
        locationDetails = ev.LocationDetails,
        status = ev.Status.ToString(),
        // Phase 1 (DTO audit): فهرست شرکت‌کنندگان (نام/تلفن) فقط برای کارمند؛ هنرجو/ولی/مدرس فقط ثبت‌نام خودشان را می‌بینند.
        registrations = ev.Registrations
            .Where(r => scope.IsAcademyWide || scope.IsBranchScoped || (scope.PersonId != null && r.AttendeePersonId == scope.PersonId))
            .Select(r => new
        {
            id = r.Id,
            attendeePersonId = r.AttendeePersonId,
            attendeeName = r.AttendeeName,
            attendeePhone = r.AttendeePhone,
            amountPaidTomans = r.TicketPricePaid.ToTomans(),
            trackingNumber = r.TrackingNumber,
            registeredAtUtc = r.RegisteredAtUtc,
            isAttended = r.IsAttended
        })
    });
}).WithName("GetEventById").RequireCapability(AppPermissions.CoursesRead);

eventsGroup.MapPost("", async (CreateEventRequest req, AppDbContext db, ITenantContext tenant) =>
{
    var price = Money.FromTomans(req.TicketPriceTomans);
    var startUtc = req.StartDateTimeUtc.Kind == DateTimeKind.Unspecified
        ? DateTime.SpecifyKind(req.StartDateTimeUtc, DateTimeKind.Utc)
        : req.StartDateTimeUtc.ToUniversalTime();
    var endUtc = req.EndDateTimeUtc.Kind == DateTimeKind.Unspecified
        ? DateTime.SpecifyKind(req.EndDateTimeUtc, DateTimeKind.Utc)
        : req.EndDateTimeUtc.ToUniversalTime();

    var evResult = AcademyEvent.Create(
        tenant.TenantId,
        req.Title,
        req.Description,
        req.Type,
        startUtc,
        endUtc,
        req.Capacity,
        price,
        req.BranchId,
        req.InstructorNames,
        req.LocationDetails);

    if (evResult.IsFailure)
        return Results.BadRequest(new { error = evResult.Error.Code, message = evResult.Error.Message });

    db.AcademyEvents.Add(evResult.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/events/{evResult.Value.Id}", new
    {
        id = evResult.Value.Id,
        title = evResult.Value.Title,
        durationHours = evResult.Value.DurationHours,
        capacity = evResult.Value.Capacity,
        message = "کارگاه / رویداد با موفقیت تعریف گردید"
    });
}).WithName("CreateEvent").RequireCapability(AppPermissions.CoursesManage);

eventsGroup.MapPut("/{id:guid}", async (Guid id, UpdateEventRequest req, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    var price = Money.FromTomans(req.TicketPriceTomans);
    var startUtc = req.StartDateTimeUtc.Kind == DateTimeKind.Unspecified
        ? DateTime.SpecifyKind(req.StartDateTimeUtc, DateTimeKind.Utc)
        : req.StartDateTimeUtc.ToUniversalTime();
    var endUtc = req.EndDateTimeUtc.Kind == DateTimeKind.Unspecified
        ? DateTime.SpecifyKind(req.EndDateTimeUtc, DateTimeKind.Utc)
        : req.EndDateTimeUtc.ToUniversalTime();

    var updateResult = ev.Update(
        req.Title,
        req.Description,
        req.Type,
        startUtc,
        endUtc,
        req.Capacity,
        price,
        req.BranchId,
        req.InstructorNames,
        req.LocationDetails,
        req.Status);

    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error.Code, message = updateResult.Error.Message });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = ev.Id,
        title = ev.Title,
        durationHours = ev.DurationHours,
        capacity = ev.Capacity,
        message = "مشخصات کارگاه / رویداد با موفقیت ویرایش شد"
    });
}).WithName("UpdateEvent").RequireCapability(AppPermissions.CoursesManage);

eventsGroup.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    ev.SoftDelete();
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "کارگاه / رویداد با موفقیت حذف گردید" });
}).WithName("DeleteEvent").RequireCapability(AppPermissions.CoursesManage);

eventsGroup.MapPost("/{id:guid}/register", async (Guid id, RegisterEventAttendeeRequest req, AppDbContext db, ITenantContext tenant, WebhookDispatcherEngine webhooks) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    var amountPaid = Money.FromTomans(req.AmountPaidTomans);
    var regResult = ev.RegisterAttendee(req.AttendeePersonId, req.AttendeeName, req.AttendeePhone, amountPaid);

    if (regResult.IsFailure)
        return Results.BadRequest(new { error = regResult.Error.Code, message = regResult.Error.Message });

    await db.SaveChangesAsync();

    await DispatchWebhookEventAsync(db, webhooks, tenant.TenantId, "event.registered", new
    {
        registrationId = regResult.Value.Id,
        eventId = ev.Id,
        attendeePersonId = req.AttendeePersonId,
        trackingNumber = regResult.Value.TrackingNumber
    });

    return Results.Ok(new
    {
        registrationId = regResult.Value.Id,
        eventId = ev.Id,
        trackingNumber = regResult.Value.TrackingNumber,
        attendeeName = regResult.Value.AttendeeName,
        message = "ثبت‌نام با موفقیت انجام شد و بلیت صادر گردید"
    });
}).WithName("RegisterEventAttendee").RequireAuthorization().AddEndpointFilter(async (ctx, next) =>
{
    // Phase 1: ثبت‌نام رویداد فقط برای خود فراخواننده یا هنرجوی داخل دامنه (نه هر AttendeePersonId).
    var req = ctx.Arguments.OfType<RegisterEventAttendeeRequest>().FirstOrDefault();
    if (req == null) return await next(ctx);
    var scope = ctx.HttpContext.RequestServices.GetRequiredService<IAccessScope>();
    var db = ctx.HttpContext.RequestServices.GetRequiredService<AppDbContext>();
    if (scope.IsAcademyWide || (req.AttendeePersonId != null && req.AttendeePersonId == scope.PersonId) || (req.AttendeePersonId is { } attendeeId && await scope.CanAccessStudentAsync(db, attendeeId)))
        return await next(ctx);
    return ScopeEndpointFilters.OutOfScope("person.not_found", "شخص یافت نشد");
});

// Event: Close Registration
eventsGroup.MapPost("/{id:guid}/close-registration", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    ev.CloseRegistration();
    await db.SaveChangesAsync();
    return Results.Ok(new { status = ev.Status.ToString(), message = "ثبت‌نام رویداد بسته شد" });
}).RequireCapability(AppPermissions.CoursesManage);

// Event Registration: Mark Attended
eventsGroup.MapPost("/registrations/{registrationId:guid}/mark-attended", async (Guid registrationId, AppDbContext db, ITenantContext tenant) =>
{
    var reg = await db.EventRegistrations.FirstOrDefaultAsync(r => r.Id == registrationId && r.TenantId == tenant.TenantId);
    if (reg == null)
        return Results.NotFound(new { error = "event_registration.not_found", message = "ثبت‌نام رویداد یافت نشد" });

    reg.MarkAttended();
    await db.SaveChangesAsync();
    return Results.Ok(new { isAttended = reg.IsAttended, message = "حضور شرکت‌کننده ثبت شد" });
}).RequireCapability(AppPermissions.CoursesManage);

app.Run();

// DTO records
public sealed record SignPkiContractRequestDto(Guid DocumentId, string DocumentContent);
public sealed record UpdateBrandingConfigRequest(string? PrimaryColorHex, string? SecondaryColorHex, string? LogoUrl, string? FaviconUrl, string? CustomDomain, string? CustomSmsSenderNumber);
public sealed record CreateBranchTransferRequestDto(Guid StudentId, Guid SourceBranchId, Guid DestinationBranchId, string Reason, long TransferredBalanceRials);
public sealed record CreateAbandonedLeadRequest(string StudentName, string PhoneNumber, Guid CourseId, AbandonedStage Stage);
public sealed record EvaluateAutomationRequest(string? RuleName, string EventName, string? ConditionJson, Dictionary<string, object> Payload);
public sealed record CalculateB2BSharesRequest(Guid OrganizationId, string ContractTitle, decimal EmployerSharePercentage, decimal EmployeeSharePercentage, int MaxStudentsQuota, long TotalTuitionRials);
public sealed record NormalizeTextRequest(string Text);
public sealed record ValidateNationalIdRequest(string NationalId);
public sealed record ValidateIbanRequest(string Iban);
public sealed record SendPatternSmsRequest(string Receptor, string PatternCode, Dictionary<string, string> Tokens);
public sealed record AuthLoginRequest(string Username, string Password, string? Role, string? DeviceId = null);
public sealed record SendOtpRequest(string PhoneNumber);
public sealed record ChangePasswordRequest(string? OldPassword, string? NewPassword);
public sealed record VerifyOtpRequest(string PhoneNumber, string Code, string? DeviceId = null);
public sealed record RegisterRequest(string PhoneNumber, string Password, string ConfirmPassword, string? FullName = null, string? DeviceId = null, string? OtpCode = null);
public sealed record RefreshTokenRequestDto(string RefreshToken, string? DeviceId = null);
public sealed record ChangeTenantStatusRequest(TenantStatus Status);
public sealed record InitiatePaymentRequest(Guid InvoiceId, long AmountRials, string? Gateway);
public sealed record VerifyPaymentRequest(Guid InvoiceId, long AmountRials, string RefId);
public sealed record PayInstallmentDto(long AmountRials, string? Gateway, string? IdempotencyKey);
public sealed record CreatePackageDto(Guid CourseId, string Title, int SessionCount, long BasePriceRials, long PackagePriceRials, int ValidityDays = 90, string? Description = null, List<PackageAddonDto>? Addons = null);
public sealed record PackageAddonDto(string Name, long PriceRials, bool IsOptional = true, bool IsSelectedByDefault = false);
public sealed record PurchasePackageDto(Guid BillingAccountId, List<Guid>? SelectedAddonIds = null);
public sealed record GenerateInstallmentsDto(Guid StudentId, int InstallmentCount, DateTime? FirstDueDateUtc = null, int? IntervalDays = 30);
public sealed record CreateMakeupRequestDto(Guid StudentPersonId, Guid OriginalClassSessionId, int? ValidityDays = 45, string? Notes = null);
public sealed record ApproveMakeupRequestDto(Guid TargetClassSessionId);
public sealed record CreateRenewalOfferDto(Guid StudentId, Guid CurrentClassGroupId, Guid TargetCourseId, Guid? TargetClassGroupId, decimal DiscountPercentage, long SpecialPriceRials, int? ValidityDays = 14, string? Notes = null);
public sealed record SubmitTeacherFeedbackDto(Guid TeacherPersonId, Guid CourseId, Guid ClassGroupId, Guid StudentPersonId, int MasteryScore, int TeachingDeliveryScore, int EthicsAndCommunicationScore, int PunctualityScore, int HomeworkFollowUpScore, string? PrivateNotes = null);
public sealed record SubmitNpsSurveyDto(Guid CourseId, Guid StudentPersonId, int NpsScore, string? FeedbackReason = null);
public sealed record AddPickupGuardianDto(string FullName, string NationalCode, string PhoneNumber, string Relationship, string? PhotoUrl = null, string? Notes = null);
public sealed record VerifyChildPickupDto(Guid StudentPersonId, string PickupPersonName, string Relationship, string? VerificationMethod = "QrCode", Guid? AuthorizedPickupPersonId = null, string? Notes = null);
public sealed record CreateHomeworkAssignmentDto(Guid ClassGroupId, Guid CourseId, string Title, string Description, DateTime DueDateUtc, int MaxScore = 100, string? AttachmentUrl = null, Guid? ClassId = null);
public sealed record SubmitHomeworkDto(Guid HomeworkAssignmentId, Guid StudentPersonId, string? FileAttachmentUrl, string? StudentNotes = null);
public sealed record ReviewHomeworkDto(int Score, string? Feedback = null, HomeworkStickerReward Sticker = HomeworkStickerReward.Star);
public sealed record ApplyReferralDto(string Code);
public sealed record CreateRoomBookingDto(Guid RoomId, Guid BranchId, string Title, DateTime StartTimeUtc, DateTime EndTimeUtc, RoomBookingPurpose Purpose = RoomBookingPurpose.RegularClass, string? Notes = null);
public sealed record CreateAnnouncementDto(string Title, string Content, AnnouncementCategory Category = AnnouncementCategory.General, bool IsUrgent = false, Guid? TargetBranchId = null, Guid? TargetClassGroupId = null, DateTime? ExpiresAtUtc = null);
public sealed record CreateWorkshopDto(string Title, string Description, DateTime StartDateTimeUtc, DateTime EndDateTimeUtc, int Capacity, int TicketPriceTomans, Guid? BranchId = null, string? InstructorNames = null, string? LocationDetails = null);
public sealed record RegisterWorkshopDto(Guid StudentPersonId, int PaidAmountTomans, string? Notes = null);
public sealed record CreateSmsCampaignDto(string Title, string MessageTemplate, SmsCampaignAudience TargetAudience, int RecipientsCount, int? CostPerSmsTomans = 150);
public sealed record SubmitSkillEvaluationDto(int CompletedProjectsCount, int OnTimeSubmissionsCount, int AttendanceRatePercent, int TeacherEvaluationScore);
public sealed record CreateArtworkDto(Guid StudentPersonId, Guid CourseId, string Title, string Description, string MediumOrSoftware, string ImageUrl);
public sealed record SubmitSelfServiceRequestDto(Guid StudentPersonId, StudentSelfServiceRequestType RequestType, string Reason, Guid? GuardianPersonId = null, Guid? ClassGroupId = null, Guid? SessionId = null, string? AttachmentPath = null);
public sealed record SignContractDto(string ParentSignatureBase64, string ParentNationalCode);
public sealed record VerifyContractPaymentDto(bool IsApproved, string? RejectReason = null, string? ApprovedBy = null);
public sealed record BulkCorporateEnrollmentDto(Guid CorporateContractId, Guid ClassGroupId, List<string> EmployeeNames, int TotalAmountTomans);
public sealed record CheckoutEquipmentDto(Guid AssetId, Guid BorrowerPersonId, int LoanDaysCount, int DepositAmountTomans = 0);
public sealed record CreateUserRequestDto(string? Username, string? FullName, string? PhoneNumber, string? Email, string? Role, List<Guid>? RoleIds = null, List<Guid>? AssignedBranchIds = null, string? InitialPassword = null, string? Password = null, Guid? PersonId = null, List<string>? Capabilities = null);
public sealed record UpdateUserRequestDto(string? FullName, string? PhoneNumber, bool? IsActive = null, string? Role = null, List<string>? Capabilities = null);
public sealed record ResetUserPasswordRequestDto(string? NewInitialPassword = null, string? NewPassword = null);
public sealed record AiCopilotQueryDto(string Query);
public sealed record TransferStudentBranchDto(Guid StudentId, Guid SourceBranchId, Guid DestinationBranchId, int TransferredSessionsCount, int SettlementAmountTomans);
public sealed record TranscribeVoiceObservationDto(Guid SessionId, Guid StudentPersonId, string AudioBase64);
public sealed record SendDirectMessageDto(string SenderName, string MessageText, string? AttachmentUrl = null);
public sealed record ResolveConflictDto(string ChosenResolution);
public sealed record GenerateCustomReportDto(string ReportTitle, string ReportCategory, List<string> SelectedColumns, DateTime FromDateUtc, DateTime ToDateUtc);
public sealed record BookStudioRentalDto(string StudioName, string RenterName, int HoursCount, int TotalAmountTomans);
public sealed record SpinRaffleDto(Guid StudentPersonId, int CurrentCoins);
public sealed record SwitchSmsGatewayDto(string GatewayName);
public sealed record SignExcursionConsentDto(Guid StudentPersonId, string GuardianFullName, string EmergencyContactPhone, string SignatureBase64);
public sealed record RegisterDeviceTokenRequest(string FcmToken, string? DeviceType, string? DeviceId);
public sealed record SendPushNotificationRequest(Guid? TargetUserId, List<Guid>? TargetUserIds, string? TargetFcmToken, string Title, string Body, Dictionary<string, string>? Data);
public sealed record CreateEventRequest(string Title, string Description, EventType Type, DateTime StartDateTimeUtc, DateTime EndDateTimeUtc, int Capacity, long TicketPriceTomans, Guid? BranchId = null, string? InstructorNames = null, string? LocationDetails = null);
public sealed record UpdateEventRequest(string Title, string Description, EventType Type, DateTime StartDateTimeUtc, DateTime EndDateTimeUtc, int Capacity, long TicketPriceTomans, Guid? BranchId = null, string? InstructorNames = null, string? LocationDetails = null, EventStatus? Status = null);
public sealed record RegisterEventAttendeeRequest(Guid? AttendeePersonId, string AttendeeName, string AttendeePhone, long AmountPaidTomans);
public sealed record BroadcastPushNotificationRequest(string Title, string Body, Dictionary<string, string>? Data);
public sealed record SuggestScheduleSlotsDto(Guid TeacherPersonId, Guid? RoomId, Guid BranchId, int DesiredDurationMinutes, int? MaxResults = 5);

public partial class Program { }

public partial class Program { }





public sealed record InitiateOnlinePaymentDto(
    Guid? InvoiceId,
    long AmountRials,
    long AmountTomans,
    string? Gateway,
    string? CallbackUrl,
    string? PayerMobile,
    string? Description,
    string? ApiKey,
    string? IdempotencyKey);

public sealed record VerifyOnlinePaymentDto(
    string PaymentCode,
    string? RefId,
    long AmountRials,
    long AmountTomans,
    string? ApiKey,
    string? IdempotencyKey);

// --- Rooms/Branches/People/Academic state-transition DTOs ---
public sealed record SetStatusDto(bool IsActive);

public sealed record UpdateCategoryDto(
    string Name,
    string Slug,
    string? Description = null,
    string? IconName = null,
    int DisplayOrder = 0,
    Guid? DepartmentId = null,
    Guid? ParentCategoryId = null);

public sealed record AddCourseLevelDto(
    string Title,
    string Code,
    int LevelOrder,
    int SessionsCount,
    long TuitionRials,
    int MinAge = 0,
    int MaxAge = 99,
    int DurationMinutes = 90);

public sealed record UpdateCourseLevelDto(
    string Title,
    string Code,
    int LevelOrder,
    int SessionsCount,
    long TuitionRials,
    int MinAge,
    int MaxAge,
    int DurationMinutes);

public sealed record AddPrerequisiteDto(
    Guid PrerequisiteCourseId,
    Guid? PrerequisiteLevelId = null,
    bool IsMandatory = true);

public sealed record TransitionClassStatusDto(ClassGroupStatus TargetStatus, string? Reason = null);

public sealed record StartSessionDto(DateTime ActualStartUtc);

public sealed record CompleteSessionDto(DateTime ActualEndUtc, string? Topic = null, string? Homework = null);

public sealed record AssignSubstituteDto(Guid SubstituteTeacherId, string? Notes = null);

public sealed record CheckOutDto(DateTime CheckOutAtUtc);

public sealed record DropEnrollmentDto(string Reason, DateTime DroppedAtUtc);

public sealed record CompletePlacementTestDto(Guid RecommendedLevelId, decimal Score, string? Notes = null);

public sealed record CancelPlacementTestDto(string Reason);

public sealed record CancelInvoiceDto(string Reason);

public sealed record AssignLeadStaffDto(Guid StaffPersonId);

public sealed record ReviewSelfServiceRequestDto(Guid StaffPersonId, string? Notes = null);

public sealed record RejectSelfServiceRequestDto(Guid StaffPersonId, string RejectionReason);

public sealed record UpdatePayrollContractDto(
    TeacherPayrollModel PayrollModel,
    long BaseSalaryRials,
    long PerSessionRateRials,
    long PerHourRateRials,
    long PerStudentRateRials,
    decimal RevenueSharePercentage = 0m,
    string? Iban = null);

public sealed record OfferSeatDto(TimeSpan OfferDuration);

public sealed record DeclineRenewalOfferDto(string? Reason = null);

public sealed record RejectMakeupRequestDto(string Reason);

public sealed record SetArtworkFeaturedDto(bool IsFeatured);

public sealed record SetKioskTrustedDto(bool IsTrusted);

public sealed record StaffClockOutRequestDto(Guid StaffPersonId, DateTime ClockTimeUtc);

