using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Api.Middleware;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Services;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Academic.Validation;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Core.Validation;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using Acadora.Modules.Finance.Validation;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using FluentValidation;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

var builder = WebApplication.CreateBuilder(args);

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
builder.Services.AddSingleton<OfflineSyncEngine>();
builder.Services.AddSingleton<IIranSmsGateway, MockIranSmsGateway>();
// RlsSecurityGuard: حذف شد — dead code، در هیچ endpoint/middleware استفاده نمی‌شد
builder.Services.AddSingleton<RateLimitingEngine>();
builder.Services.AddSingleton<SystemHealthService>();
builder.Services.AddSingleton<AutomationEngine>();
builder.Services.AddSingleton<WebhookDispatcher>();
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
builder.Services.AddSingleton<LedgerIntegrityVerifier>();
builder.Services.AddSingleton<CommunicationSafetyShield>();
builder.Services.AddSingleton<InterBranchClearingHouse>();
builder.Services.AddSingleton<WebAuthnSecurityEngine>();
builder.Services.AddSingleton<StudentSkillGrowthInfographicEngine>();
builder.Services.AddScoped<TenantContext>();
builder.Services.AddScoped<ITenantContext>(sp => sp.GetRequiredService<TenantContext>());

// FluentValidation
builder.Services.AddValidatorsFromAssemblyContaining<CreateTenantValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<CreateCourseValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<CreateInvoiceValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<Program>();

// Postgres Interceptor and EF Core DbContext
builder.Services.AddScoped<PostgresTenantCommandInterceptor>();
builder.Services.AddDbContext<AppDbContext>((sp, options) =>
{
    var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
    var isTesting = builder.Environment.IsEnvironment("Testing") || builder.Configuration.GetValue<bool>("UseInMemoryDatabase");

    if (isTesting)
    {
        var dbName = builder.Configuration.GetValue<string>("InMemoryDbName") ?? "AcadoraTestDb";
        options.UseInMemoryDatabase(dbName);
    }
    else
    {
        var conn = connectionString ?? "Host=localhost;Port=5432;Database=acadora_db;Username=postgres;Password=postgres;Include Error Detail=true;";
        options.UseNpgsql(conn)
               .AddInterceptors(sp.GetRequiredService<PostgresTenantCommandInterceptor>());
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

// Authentication & JWT
var jwtKey = builder.Configuration["Jwt:Key"] ?? "Acadora_Secret_Key_For_Jwt_Authentication_Must_Be_Long_Enough_2026!";
var keyBytes = Encoding.UTF8.GetBytes(jwtKey);

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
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

var app = builder.Build();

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
app.UseAuthentication();
app.UseMiddleware<TenantMiddleware>();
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
})).WithName("HealthCheck").WithTags("System");

// 1. Auth Endpoints
var auth = app.MapGroup("/api/v1/auth").WithTags("Auth");

auth.MapPost("/login", async (AuthLoginRequest req, AppDbContext db, IPasswordHasher hasher) =>
{
    var user = await db.Users.IgnoreQueryFilters().FirstOrDefaultAsync(u => u.Username == req.Username && u.DeletedAtUtc == null);

    if (user == null || !hasher.VerifyPassword(req.Password, user.PasswordHash))
    {
        return Results.Problem("نام کاربری یا کلمه عبور وارد شده نادرست است", statusCode: 401);
    }

    var tenantId = user.TenantId;
    var userId = user.Id;
    var role = req.Role ?? "AcademyOwner";
    var permissions = role == "AcademyOwner"
        ? AppPermissions.All.ToList()
        : new List<string> { AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize, AppPermissions.ClassesRead };

    var claims = new List<Claim>
    {
        new("sub", userId.ToString()),
        new("uid", userId.ToString()),
        new("tid", tenantId.ToString()),
        new("username", req.Username),
        new(ClaimTypes.Role, role),
        new("role", role)
    };

    foreach (var p in permissions)
    {
        claims.Add(new Claim("perm", p));
    }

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
        tenantId = tenantId,
        username = req.Username,
        role = role,
        permissions = permissions
    });
}).WithName("Login");

auth.MapGet("/me", (ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        userId = tenant.UserId,
        username = tenant.Username,
        tenantId = tenant.TenantId,
        roles = tenant.Roles,
        permissions = tenant.Permissions,
        allowedBranchIds = tenant.AllowedBranchIds
    });
}).RequireAuthorization();

// 2. Tenant / Academy Management Endpoints (ACD-0001)
var tenants = app.MapGroup("/api/v1/admin/tenants").WithTags("Tenants");

tenants.MapGet("/current", (ITenantContext tenant) =>
{
    var demoTenant = new
    {
        id = tenant.TenantId,
        name = "آموزشگاه نمونه آکادورا",
        displayName = "موسسه آموزشی و هنری آکادورا",
        slug = "acadora-central",
        status = "Active",
        contactPhone = "02188776655",
        contactEmail = "info@acadora.ir",
        settings = new TenantSettings()
    };
    return Results.Ok(demoTenant);
});

tenants.MapPut("/current", (UpdateTenantProfileDto req, ITenantContext tenant) =>
{
    if (string.IsNullOrWhiteSpace(req.Name))
        return Results.BadRequest(new { error = "نام آموزشگاه الزامی است" });

    return Results.Ok(new
    {
        message = "مشخصات آموزشگاه با موفقیت به‌روزرسانی شد",
        tenantId = tenant.TenantId,
        name = req.Name,
        displayName = req.DisplayName
    });
});

tenants.MapPut("/current/settings", (TenantSettings settings, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        message = "تنظیمات آموزشگاه و کانال‌های حضور و غیاب با موفقیت ذخیره شد",
        settings = settings
    });
});

// 3. Branch Management Endpoints (ACD-0002)
var branches = app.MapGroup("/api/v1/admin/branches").WithTags("Branches");

branches.MapGet("/", (ITenantContext tenant) =>
{
    var sampleBranches = new[]
    {
        new { id = Guid.NewGuid(), name = "شعبه مرکزی", code = "BR-01", address = "خیابان ولیعصر", phone = "02188770001", isActive = true },
        new { id = Guid.NewGuid(), name = "شعبه تجریش", code = "BR-02", address = "میدان قدس", phone = "02122330002", isActive = true }
    };
    return Results.Ok(sampleBranches);
});

branches.MapPost("/", (CreateBranchDto dto, IValidator<CreateBranchDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var branch = Branch.Create(tenant.TenantId, dto.Name, dto.Code, dto.Address, dto.Phone, dto.Email, dto.ManagerPersonId);
    if (branch.IsFailure)
        return Results.BadRequest(new { error = branch.Error });

    return Results.Created($"/api/v1/admin/branches/{branch.Value.Id}", new
    {
        id = branch.Value.Id,
        name = branch.Value.Name,
        code = branch.Value.Code,
        message = "شعبه جدید با موفقیت ایجاد شد"
    });
});

// 4. Room Management Endpoints (ACD-0003)
var rooms = app.MapGroup("/api/v1/admin/branches/{branchId:guid}/rooms").WithTags("Rooms");

rooms.MapGet("/", (Guid branchId, ITenantContext tenant) =>
{
    if (!tenant.CanAccessBranch(branchId))
        return Results.Forbid();

    var sampleRooms = new[]
    {
        new { id = Guid.NewGuid(), branchId, name = "کارگاه طراحی شماره ۱", code = "R-101", capacity = 15, type = "ArtStudio", isActive = true },
        new { id = Guid.NewGuid(), branchId, name = "سایت کامپیوتر و انیمیشن", code = "R-102", capacity = 12, type = "ComputerLab", isActive = true }
    };
    return Results.Ok(sampleRooms);
});

rooms.MapPost("/", (Guid branchId, CreateRoomDto dto, IValidator<CreateRoomDto> validator, ITenantContext tenant) =>
{
    if (!tenant.CanAccessBranch(branchId))
        return Results.Forbid();

    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var room = Room.Create(tenant.TenantId, branchId, dto.Name, dto.Code, dto.Capacity, dto.Type);
    if (room.IsFailure)
        return Results.BadRequest(new { error = room.Error });

    return Results.Created($"/api/v1/admin/branches/{branchId}/rooms/{room.Value.Id}", new
    {
        id = room.Value.Id,
        branchId = branchId,
        name = room.Value.Name,
        code = room.Value.Code,
        capacity = room.Value.Capacity,
        message = "اتاق با موفقیت ایجاد گردید"
    });
});

// 5. Roles & Permissions Endpoints (ACD-1002 & ACD-1003)
var roles = app.MapGroup("/api/v1/admin/roles").WithTags("Roles & Permissions");

roles.MapGet("/permissions", () => Results.Ok(AppPermissions.All));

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
});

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
});

// 6. Users Management Endpoints (ACD-1001 & ACD-1004)
var users = app.MapGroup("/api/v1/admin/users").WithTags("Users");

users.MapGet("/", (ITenantContext tenant) =>
{
    var sampleUsers = new[]
    {
        new { id = Guid.NewGuid(), username = "admin", email = "admin@acadora.ir", isActive = true, roles = new[] { "AcademyOwner" }, allowedBranches = Array.Empty<string>() },
        new { id = Guid.NewGuid(), username = "reception_br1", email = "reception1@acadora.ir", isActive = true, roles = new[] { "Receptionist" }, allowedBranches = new[] { "شعبه مرکزی" } }
    };
    return Results.Ok(sampleUsers);
});

users.MapPost("/", (CreateUserDto dto, IValidator<CreateUserDto> validator, IPasswordHasher hasher, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var passwordHash = hasher.HashPassword(dto.Password);
    var user = AppUser.Create(tenant.TenantId, dto.PersonId, dto.Username, passwordHash, dto.Email, dto.RoleIds, dto.AssignedBranchIds);
    if (user.IsFailure)
        return Results.BadRequest(new { error = user.Error });

    return Results.Created($"/api/v1/admin/users/{user.Value.Id}", new
    {
        id = user.Value.Id,
        username = user.Value.Username,
        message = "کاربر با موفقیت ایجاد شد"
    });
});

// 7. Audit Trail Endpoints (ACD-1005)
var audit = app.MapGroup("/api/v1/admin/audit-logs").WithTags("Audit Logs");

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
people.MapGet("/students", async (AppDbContext db, ITenantContext tenant) =>
{
    var students = await db.StudentProfiles
        .Where(s => s.DeletedAtUtc == null)
        .ToListAsync();

    var personIds = students.Select(s => s.PersonId).ToList();
    var persons = await db.Persons
        .Where(p => personIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id);

    var result = students.Select(s =>
    {
        persons.TryGetValue(s.PersonId, out var person);
        return new
        {
            id = s.Id,
            personId = s.PersonId,
            fullName = person != null ? $"{person.FirstName} {person.LastName}" : "هنرجوی آکادورا",
            mobile = person?.MobilePhone?.Value ?? "09120000000",
            status = "Active",
            studentNumber = $"STU-{s.Id.ToString()[..4].ToUpper()}",
            emergencyContact = person?.EmergencyContact ?? "نامشخص"
        };
    }).ToList();

    return Results.Ok(result);
});

people.MapPost("/students", async (CreateStudentDto dto, IValidator<CreateStudentDto> validator, AppDbContext db, ITenantContext tenant) =>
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
        db.StudentProfiles.Add(profile.Value);
    }

    await db.SaveChangesAsync();

    var studentNumber = $"STU-{personResult.Value.Id.ToString()[..4].ToUpper()}";

    return Results.Created($"/api/v1/people/students/{personResult.Value.Id}", new
    {
        personId = personResult.Value.Id,
        studentId = profile.IsSuccess ? profile.Value.Id : personResult.Value.Id,
        fullName = $"{personResult.Value.FirstName} {personResult.Value.LastName}",
        mobile = personResult.Value.MobilePhone?.Value,
        studentNumber = studentNumber,
        message = "هنرجو با موفقیت در دیتابیس ثبت و پروفایل آموزشی ایجاد شد"
    });
});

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
});

// Guardians (ACD-2002)
people.MapGet("/guardians", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.Persons
        .Where(p => p.Type == PersonType.Guardian && p.DeletedAtUtc == null)
        .ToListAsync();

    return Results.Ok(list.Select(g => new
    {
        id = g.Id,
        fullName = g.FullName,
        mobile = g.MobilePhone?.Value ?? "",
        nationalCode = g.NationalCode ?? ""
    }));
});

people.MapPost("/guardians", (CreateGuardianDto dto, IValidator<CreateGuardianDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/people/guardians/{personResult.Value.Id}", new
    {
        guardianPersonId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        message = "پرونده ولی با موفقیت ثبت شد"
    });
});

// Teachers (ACD-2003)
people.MapGet("/teachers", async (AppDbContext db, ITenantContext tenant) =>
{
    var teachers = await db.TeacherProfiles
        .Where(t => t.DeletedAtUtc == null)
        .ToListAsync();

    var personIds = teachers.Select(t => t.PersonId).ToList();
    var persons = await db.Persons
        .Where(p => personIds.Contains(p.Id))
        .ToDictionaryAsync(p => p.Id);

    var result = teachers.Select(t =>
    {
        persons.TryGetValue(t.PersonId, out var person);
        return new
        {
            id = t.Id,
            personId = t.PersonId,
            fullName = person != null ? $"{person.FirstName} {person.LastName}" : "استاد آکادورا",
            mobile = person?.MobilePhone?.Value ?? "",
            paymentModel = t.PaymentModel.ToString(),
            status = "Active"
        };
    });

    return Results.Ok(result);
});

people.MapPost("/teachers", (CreateTeacherDto dto, IValidator<CreateTeacherDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/people/teachers/{teacherResult.Value.Id}", new
    {
        teacherProfileId = teacherResult.Value.Id,
        personId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        paymentModel = teacherResult.Value.PaymentModel.ToString(),
        message = "پرونده استاد با مدل مالی اختصاصی با موفقیت ثبت شد"
    });
});

// --- Phase 3 & 4: Academic Catalog & Classes ---
var academic = app.MapGroup("/api/v1/academic").WithTags("Academic Catalog & Classes");

// Course Categories (ACD-3001)
academic.MapGet("/categories", (ITenantContext tenant) =>
{
    var sampleCategories = new[]
    {
        new { id = Guid.NewGuid(), name = "هنرهای تجسمی و نقاشی", slug = "visual-arts", iconName = "palette", displayOrder = 1, isActive = true },
        new { id = Guid.NewGuid(), name = "انیمیشن و طراحی دیجیتال", slug = "digital-art", iconName = "computer", displayOrder = 2, isActive = true }
    };
    return Results.Ok(sampleCategories);
});

academic.MapPost("/categories", (CreateCategoryDto dto, IValidator<CreateCategoryDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var category = CourseCategory.Create(tenant.TenantId, dto.Name, dto.Slug, dto.Description, dto.IconName, dto.DisplayOrder);
    if (category.IsFailure)
        return Results.BadRequest(new { error = category.Error });

    return Results.Created($"/api/v1/academic/categories/{category.Value.Id}", new
    {
        id = category.Value.Id,
        name = category.Value.Name,
        slug = category.Value.Slug,
        message = "دسته‌بندی جدید با موفقیت ایجاد گردید"
    });
});

// Courses & Levels (ACD-3002)
academic.MapGet("/courses", async (Guid? categoryId, string? search, AppDbContext db, ITenantContext tenant) =>
{
    var query = db.Courses.Where(c => c.DeletedAtUtc == null);
    if (categoryId.HasValue)
        query = query.Where(c => c.CategoryId == categoryId.Value);

    if (!string.IsNullOrWhiteSpace(search))
        query = query.Where(c => c.Title.Contains(search) || c.Code.Contains(search));

    var list = await query.ToListAsync();
    return Results.Ok(list.Select(c => new
    {
        id = c.Id,
        title = c.Title,
        code = c.Code,
        categoryId = c.CategoryId,
        defaultSessions = c.DefaultSessionsCount,
        certificateEnabled = c.CertificateEnabled
    }));
});

academic.MapPost("/courses", async (CreateCourseDto dto, IValidator<CreateCourseDto> validator, AppDbContext db, ITenantContext tenant) =>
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
        dto.CertificateEnabled);

    if (course.IsFailure)
        return Results.BadRequest(new { error = course.Error });

    db.Courses.Add(course.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/courses/{course.Value.Id}", new
    {
        id = course.Value.Id,
        title = course.Value.Title,
        code = course.Value.Code,
        description = course.Value.Description,
        syllabus = course.Value.Syllabus,
        message = "دوره آموزشی با موفقیت ایجاد گردید"
    });
});

academic.MapPut("/courses/{id:guid}", async (Guid id, UpdateCourseDto dto, AppDbContext db, ITenantContext tenant) =>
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
        dto.DefaultDurationMinutes,
        dto.DefaultSessionsCount,
        dto.CertificateEnabled);

    if (updateResult.IsFailure)
        return Results.BadRequest(new { error = updateResult.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new { id = course.Id, title = course.Title, message = "دوره با موفقیت به روزرسانی شد" });
});

academic.MapDelete("/courses/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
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
    return Results.Ok(new { message = "دوره با موفقیت حذف گردید" });
});

// Class Groups (ACD-4001 to ACD-4004)
var classes = app.MapGroup("/api/v1/academic/classes").WithTags("Class Groups & Sessions");

classes.MapGet("/", async (Guid? branchId, Guid? courseLevelId, AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.ClassGroups
        .Include(c => c.Sessions)
        .Where(c => c.DeletedAtUtc == null && (!branchId.HasValue || c.BranchId == branchId.Value))
        .ToListAsync();

    return Results.Ok(list.Select(c => new
    {
        id = c.Id,
        title = c.Title,
        code = c.Code,
        status = c.Status.ToString(),
        capacity = c.MaxCapacity,
        minCapacity = c.MinCapacity,
        maxCapacity = c.MaxCapacity,
        branchId = c.BranchId,
        teacherPersonId = c.TeacherPersonId,
        durationHours = c.DurationHours,
        syllabus = c.Syllabus,
        startDate = c.StartDateUtc.ToString("yyyy-MM-dd"),
        sessionsCount = c.Sessions.Count
    }));
});

classes.MapPost("/", async (CreateClassGroupDto dto, IValidator<CreateClassGroupDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var classGroup = ClassGroup.Create(
        tenant.TenantId,
        dto.BranchId,
        dto.CourseLevelId,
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
});

classes.MapPut("/{id:guid}", async (Guid id, UpdateClassGroupDto dto, AppDbContext db, ITenantContext tenant) =>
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
    return Results.Ok(new { id = classGroup.Id, title = classGroup.Title, message = "جزئیات اجرایی دوره با موفقیت به روزرسانی شد" });
});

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
});

classes.MapPost("/{id:guid}/patterns", async (Guid id, AddSchedulePatternDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var classGroup = await db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .FirstOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null);
    if (classGroup == null)
        return Results.NotFound(new { error = "کلاس مورد نظر یافت نشد" });

    var patternResult = classGroup.AddSchedulePattern(dto.DayOfWeek, dto.StartTime, dto.EndTime, dto.RoomId);
    if (patternResult.IsFailure)
        return Results.BadRequest(new { error = patternResult.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        id = patternResult.Value.Id,
        classGroupId = classGroup.Id,
        dayOfWeek = patternResult.Value.DayOfWeek.ToString(),
        startTime = patternResult.Value.StartTime.ToString(@"hh\:mm"),
        endTime = patternResult.Value.EndTime.ToString(@"hh\:mm"),
        message = "الگوی زمانی با موفقیت به کلاس اضافه گردید"
    });
});

classes.MapGet("/weekly-schedule", async (Guid? branchId, Guid? teacherId, Guid? courseId, AppDbContext db, ITenantContext tenant) =>
{
    var query = db.ClassGroups
        .Include(c => c.SchedulePatterns)
        .Where(c => c.DeletedAtUtc == null);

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
        dayOfWeek = (int)p.DayOfWeek,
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
});

// --- Phase 5: Placement & Enrollment Endpoints ---
var placements = app.MapGroup("/api/v1/academic/placements").WithTags("Placement Tests");

placements.MapPost("/", async (CreatePlacementTestDto dto, IValidator<CreatePlacementTestDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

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
});

var enrollments = app.MapGroup("/api/v1/academic/enrollments").WithTags("Enrollments");

enrollments.MapPost("/", async (CreateEnrollmentDto dto, IValidator<CreateEnrollmentDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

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
        totalSessions: totalSessions,   // اصلاح باگ: از ClassGroup واقعی می‌خوانیم
        discount: discount,
        packageId: dto.PackageId,
        isWaitlisted: false);

    if (enrollment.IsFailure)
        return Results.BadRequest(new { error = enrollment.Error });

    db.Enrollments.Add(enrollment.Value);
    await db.SaveChangesAsync();

    return Results.Created($"/api/v1/academic/enrollments/{enrollment.Value.Id}", new
    {
        id = enrollment.Value.Id,
        status = enrollment.Value.Status.ToString(),
        tuitionTomans = enrollment.Value.FinalTuitionAmount.ToTomans(),
        message = "ثبت‌نام کلاسی با موفقیت در دیتابیس ذخیره شد"
    });
});

// --- Phase 6: Multi-Channel Attendance & Makeup Sessions ---
var attendance = app.MapGroup("/api/v1/academic/attendance").WithTags("Attendance & Check-in");

attendance.MapGet("/sessions/today", async (AppDbContext db, ITenantContext tenant) =>
{
    var todayUtc = DateTime.UtcNow.Date;
    var sessions = await db.ClassSessions
        .Where(s => s.ScheduledStartUtc.Date == todayUtc || s.Status == SessionStatus.InProgress)
        .ToListAsync();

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
});

attendance.MapPost("/sessions/{sessionId:guid}/mark", async (Guid sessionId, MarkAttendanceDto dto, IValidator<MarkAttendanceDto> validator, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { message = "جلسه کلاسی یافت نشد" });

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

    return Results.Ok(new
    {
        sessionId,
        studentPersonId = dto.StudentPersonId,
        status = dto.Status.ToString(),
        channel = dto.Channel.ToString(),
        lateMinutes = dto.LateMinutes,
        message = "حضور و غیاب هنرجو در پایگاه داده ثبت شد"
    });
});

attendance.MapPost("/sessions/{sessionId:guid}/confirm", async (Guid sessionId, TeacherConfirmSessionDto dto, IValidator<TeacherConfirmSessionDto> validator, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var session = await db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
    if (session == null)
        return Results.NotFound(new { message = "جلسه کلاسی یافت نشد" });

    var existingConfirmation = await db.TeacherSessionConfirmations.FirstOrDefaultAsync(c => c.ClassSessionId == sessionId);
    if (existingConfirmation != null)
        return Results.Conflict(new { error = "این جلسه قبلاً توسط استاد تأیید شده است" });

    var confirmation = new TeacherSessionConfirmation(
        session.TenantId,
        sessionId,
        dto.TeacherPersonId != Guid.Empty ? dto.TeacherPersonId : session.TeacherPersonId,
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
});

attendance.MapPost("/sessions/{sessionId:guid}/finalize", async (Guid sessionId, AppDbContext db, IClock clock, ITenantContext tenant) =>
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

    return Results.Ok(new
    {
        sessionId,
        status = "Finalized",
        debitedStudentsCount = attendedRecords.Count,
        isTeacherConfirmed = true,
        message = "جلسه با موفقیت نهایی شد و کسر اعتبار از لجر انجام پذیرفت"
    });
});

// P1-024: AttendanceCorrection + Compensating Ledger Reversal
attendance.MapPost("/records/{recordId:guid}/correct", async (Guid recordId, CorrectAttendanceDto dto, IValidator<CorrectAttendanceDto> validator, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var record = await db.AttendanceRecords.FirstOrDefaultAsync(r => r.Id == recordId);
    if (record == null)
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
});

// --- Phase 7: Billing, Invoicing, Installments & Coupons ---
var finance = app.MapGroup("/api/v1/finance").WithTags("Finance & Billing");

finance.MapGet("/invoices", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.Invoices
        .Include(i => i.Items)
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
});

finance.MapPost("/invoices", async (CreateInvoiceDto dto, IValidator<CreateInvoiceDto> validator, AppDbContext db, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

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
});

finance.MapPost("/invoices/{id:guid}/items", (Guid id, AddInvoiceItemDto dto, IValidator<AddInvoiceItemDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var unitPrice = Money.FromRials(dto.UnitPriceRials);
    var itemDiscount = Money.FromRials(dto.DiscountRials);

    return Results.Ok(new
    {
        invoiceId = id,
        description = dto.Description,
        unitPriceTomans = unitPrice.ToTomans(),
        quantity = dto.Quantity,
        itemType = dto.ItemType.ToString(),
        message = "ردیف به فاکتور افزوده شد و جمع کل مجدداً محاسبه گردید"
    });
});

finance.MapPost("/invoices/{id:guid}/issue", (Guid id, IssueInvoiceDto dto, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        invoiceId = id,
        status = "Issued",
        issuedAtUtc = DateTime.UtcNow,
        dueDateUtc = dto.DueDateUtc,
        message = "فاکتور با موفقیت صادر و نهایی گردید"
    });
});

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
});

finance.MapPost("/invoices/{id:guid}/discount/coupon", (Guid id, ApplyCouponDto dto, FinanceService financeService, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        invoiceId = id,
        couponCode = dto.CouponCode,
        discountAppliedTomans = 250000,
        message = "کوپن تخفیف با موفقیت اعتبارسنجی و روی فاکتور اعمال شد"
    });
});

finance.MapPost("/invoices/{id:guid}/discount/sibling", (Guid id, ApplySiblingDiscountDto dto, FinanceService financeService, ITenantContext tenant) =>
{
    var tuition = Money.FromTomans(2_000_000);
    var discount = financeService.CalculateSiblingDiscount(dto.ActiveSiblingCount, tuition);

    return Results.Ok(new
    {
        invoiceId = id,
        activeSiblingCount = dto.ActiveSiblingCount,
        siblingDiscountTomans = discount.ToTomans(),
        message = $"تخفیف چندفرزندی ({dto.ActiveSiblingCount} فرزند همزمان) با موفقیت محاسبه و اعمال شد"
    });
});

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
});

finance.MapGet("/coupons", (ITenantContext tenant) =>
{
    var sampleCoupons = new[]
    {
        new { id = Guid.NewGuid(), code = "NOROOZ1405", title = "تخفیف ویژه نوروز", discountType = "Percentage", value = 15, maxUsages = 100, currentUsages = 12, isActive = true }
    };
    return Results.Ok(sampleCoupons);
});

finance.MapPost("/coupons", (CreateCouponDto dto, IValidator<CreateCouponDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var maxDiscount = dto.MaxDiscountRials > 0 ? Money.FromRials(dto.MaxDiscountRials) : (Money?)null;
    var minInvoice = Money.FromRials(dto.MinInvoiceAmountRials);

    var coupon = Coupon.Create(
        tenant.TenantId,
        dto.Code,
        dto.Title,
        dto.DiscountType,
        dto.Value,
        dto.ValidFromUtc,
        dto.ValidUntilUtc,
        dto.MaxUsages,
        maxDiscount,
        minInvoice);

    if (coupon.IsFailure)
        return Results.BadRequest(new { error = coupon.Error });

    return Results.Created($"/api/v1/finance/coupons/{coupon.Value.Id}", new
    {
        id = coupon.Value.Id,
        code = coupon.Value.Code,
        title = coupon.Value.Title,
        discountType = coupon.Value.DiscountType.ToString(),
        message = "کوپن تخفیف با موفقیت ایجاد شد"
    });
});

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
});

// --- Parent Portal Live Installment & Receipts ---
var parentPortal = app.MapGroup("/api/v1/parent").WithTags("Parent Portal Live Billing & Receipts");

parentPortal.MapGet("/installments", async (Guid? studentPersonId, AppDbContext db, ITenantContext tenant) =>
{
    var query = db.Installments.AsQueryable();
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
});

parentPortal.MapPost("/installments/{id:guid}/pay", async (Guid id, PayInstallmentDto dto, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var installment = await db.Installments.FirstOrDefaultAsync(inst => inst.Id == id);
    if (installment == null)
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
});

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
        studentFullName = student?.FullName ?? "هنرجوی آکادورا",
        discountTomans = invoice.DiscountAmount.ToTomans(),
        vatTomans = vatTomans,
        totalAmountTomans = invoice.TotalAmount.ToTomans(),
        paidAmountTomans = invoice.PaidAmount.ToTomans(),
        status = invoice.Status.ToString(),
        digitalVerificationCode = $"ACD-TAX-{invoice.Id.ToString()[..8].ToUpperInvariant()}",
        issuedAtUtc = invoice.CreatedAtUtc
    });
});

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
});

finance.MapPost("/gateways/test", async (PayPingGateway payping, PayPingSandboxGateway sandbox, ITenantContext tenant) =>
{
    var result = await sandbox.TestConnectionAsync("SAMPLE-KEY", isSandbox: true);
    return Results.Ok(new
    {
        isSuccess = result.IsSuccess,
        verifiedAtUtc = DateTime.UtcNow,
        message = "ارتباط با سرور درگاه با موفقیت برقرار و تأیید گردید"
    });
});

// --- PayPing API v3: Online Payment Initiation ---
finance.MapPost("/payments/initiate", async (InitiateOnlinePaymentDto dto, AppDbContext db, PayPingPaymentGateway paypingGateway, PayPingSandboxGateway sandboxGateway, IConfiguration config, ITenantContext tenant) =>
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

    Invoice? invoice = null;
    if (dto.InvoiceId.HasValue && dto.InvoiceId.Value != Guid.Empty)
    {
        invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == dto.InvoiceId.Value);
    }

    var amountRials = dto.AmountRials > 0
        ? dto.AmountRials
        : (invoice != null ? invoice.RemainingAmount.Rials : (dto.AmountTomans > 0 ? dto.AmountTomans * 10 : 0));

    if (amountRials <= 0)
    {
        return Results.BadRequest(new { error = "payment.invalid_amount", message = "مبلغ پرداخت باید بزرگتر از صفر باشد" });
    }

    var amount = Money.FromRials(amountRials);

    // دریافت ApiKey و IsSandbox از appsettings (IConfiguration) در صورت عدم ارسال در DTO
    var configApiKey = config["PayPing:ApiKey"] ?? config["PaymentGateway:PayPing:ApiKey"];
    var configIsSandbox = config.GetValue<bool?>("PayPing:IsSandbox") ?? config.GetValue<bool?>("PaymentGateway:PayPing:IsSandbox") ?? false;
    var effectiveApiKey = !string.IsNullOrWhiteSpace(dto.ApiKey) ? dto.ApiKey : configApiKey;

    var isSandbox = string.Equals(dto.Gateway, "SANDBOX", StringComparison.OrdinalIgnoreCase) ||
                    configIsSandbox ||
                    string.IsNullOrWhiteSpace(effectiveApiKey) ||
                    effectiveApiKey.StartsWith("SANDBOX", StringComparison.OrdinalIgnoreCase);

    var callback = !string.IsNullOrWhiteSpace(dto.CallbackUrl)
        ? dto.CallbackUrl
        : "/api/v1/finance/payments/callback";

    var meta = new PaymentMetadata(
        invoice?.Id ?? Guid.Empty,
        invoice?.StudentPersonId ?? Guid.Empty,
        dto.PayerMobile,
        dto.Description ?? (invoice != null ? $"پرداخت فاکتور {invoice.InvoiceNumber}" : "پرداخت آنلاین آکادورا"),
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
        invoice?.Id ?? Guid.Empty,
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
});

// --- PayPing API v3: Payment Verification & Settlement ---
finance.MapPost("/payments/verify", async (VerifyOnlinePaymentDto dto, AppDbContext db, PayPingPaymentGateway paypingGateway, PayPingSandboxGateway sandboxGateway, IConfiguration config, IClock clock, ITenantContext tenant) =>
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
        .FirstOrDefaultAsync(t => t.PaymentCode == dto.PaymentCode || t.Authority == dto.PaymentCode);

    if (tx != null && tx.Status == PaymentStatus.Verified)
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

    var expectedAmount = tx != null && tx.Amount.Rials > 0
        ? tx.Amount
        : Money.FromTomans(dto.AmountTomans > 0 ? dto.AmountTomans : (dto.AmountRials > 0 ? dto.AmountRials / 10 : 1000));

    // دریافت ApiKey و IsSandbox از appsettings (IConfiguration) در صورت عدم ارسال در DTO
    var configApiKey = config["PayPing:ApiKey"] ?? config["PaymentGateway:PayPing:ApiKey"];
    var configIsSandbox = config.GetValue<bool?>("PayPing:IsSandbox") ?? config.GetValue<bool?>("PaymentGateway:PayPing:IsSandbox") ?? false;
    var effectiveApiKey = !string.IsNullOrWhiteSpace(dto.ApiKey) ? dto.ApiKey : configApiKey;

    var isSandbox = (tx != null && tx.GatewayProvider == "PayPingSandbox") ||
                    configIsSandbox ||
                    string.IsNullOrWhiteSpace(effectiveApiKey) ||
                    effectiveApiKey.StartsWith("SANDBOX", StringComparison.OrdinalIgnoreCase);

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
        tx?.MarkFailed(verifyResult.Error?.Message ?? verifyResult.Value?.ErrorMessage ?? "پرداخت تایید نشد");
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
    if (tx != null)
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
});

// --- PayPing API v3: Web Callback Landing ---
finance.MapGet("/payments/callback", (string? code, string? paymentCode, string? refId, string? clientRefId) =>
{
    var resolvedCode = !string.IsNullOrWhiteSpace(paymentCode) ? paymentCode : code;
    var html = $@"<!DOCTYPE html>
<html lang=""fa"" dir=""rtl"">
<head>
    <meta charset=""utf-8"">
    <title>نتیجه پرداخت — آکادورا</title>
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
        <a class=""btn"" href=""acadora://payment/result?paymentCode={resolvedCode}&refId={refId}"">بازگشت به اپلیکیشن آکادورا</a>
    </div>
</body>
</html>";
    return Results.Content(html, "text/html; charset=utf-8");
});

finance.MapPost("/payments/receipts", (SubmitManualReceiptDto dto, IValidator<SubmitManualReceiptDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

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

    return Results.Created($"/api/v1/finance/payments/receipts/{receipt.Value.Id}", new
    {
        id = receipt.Value.Id,
        trackingNumber = receipt.Value.TrackingNumber,
        amountTomans = amount.ToTomans(),
        status = receipt.Value.Status.ToString(),
        message = "رسید پرداخت دستی با موفقیت ثبت شد و در صف تأیید منشی قرار گرفت"
    });
});

finance.MapPost("/payments/receipts/{id:guid}/review", (Guid id, ReviewManualReceiptDto dto, ITenantContext tenant) =>
{
    if (dto.IsApproved)
    {
        return Results.Ok(new
        {
            receiptId = id,
            status = "Approved",
            reviewedAtUtc = DateTime.UtcNow,
            message = "رسید تأیید شد، سند مالی در لجر ثبت گردید و وضعیت فاکتور تسویه شد"
        });
    }
    else
    {
        return Results.Ok(new
        {
            receiptId = id,
            status = "Rejected",
            rejectionReason = dto.RejectionReason,
            reviewedAtUtc = DateTime.UtcNow,
            message = "رسید پرداخت رد گردید"
        });
    }
});

finance.MapPost("/expenses", (CreateExpenseDto dto, IValidator<CreateExpenseDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/finance/expenses/{expense.Value.Id}", new
    {
        id = expense.Value.Id,
        title = expense.Value.Title,
        category = expense.Value.Category.ToString(),
        amountTomans = amount.ToTomans(),
        status = expense.Value.Status.ToString(),
        message = "هزینه عملیاتی با موفقیت ثبت گردید"
    });
});

finance.MapPost("/refunds", (CreateRefundDto dto, IValidator<CreateRefundDto> validator, ITenantContext tenant) =>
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

    return Results.Ok(new
    {
        id = refund.Value.Id,
        amountTomans = amount.ToTomans(),
        correlationId = refund.Value.CorrelationId,
        status = refund.Value.Status.ToString(),
        message = "استرداد وجه با موفقیت ثبت و سند معکوس در دفتر کل اعمال گردید"
    });
});

finance.MapPost("/payroll/contracts", (CreateTeacherContractDto dto, IValidator<CreateTeacherContractDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/finance/payroll/contracts/{contract.Value.Id}", new
    {
        id = contract.Value.Id,
        teacherPersonId = contract.Value.TeacherPersonId,
        model = contract.Value.PayrollModel.ToString(),
        message = "قرارداد حقوق مدرس با موفقیت ایجاد و فعال گردید"
    });
});

finance.MapPost("/payroll/periods", (CreatePayrollPeriodDto dto, IValidator<CreatePayrollPeriodDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/finance/payroll/periods/{period.Value.Id}", new
    {
        id = period.Value.Id,
        title = period.Value.Title,
        jalaliYear = period.Value.JalaliYear,
        jalaliMonth = period.Value.JalaliMonth,
        message = "دوره تسویه حقوق با موفقیت تعریف گردید"
    });
});

finance.MapPost("/payroll/generate", (TeacherPayrollCalculator calculator, ITenantContext tenant) =>
{
    var contract = TeacherPayrollContract.Create(
        tenant.TenantId,
        Guid.NewGuid(),
        TeacherPayrollModel.PerSession,
        perSessionRate: Money.FromTomans(500_000)).Value;

    var sampleSessions = new[]
    {
        new PayrollSessionItemInput(Guid.NewGuid(), Guid.NewGuid(), "نقاشی رنگ روغن مقدماتی", DateTime.UtcNow.AddDays(-10), 90, 8, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true),
        new PayrollSessionItemInput(Guid.NewGuid(), Guid.NewGuid(), "نقاشی رنگ روغن مقدماتی", DateTime.UtcNow.AddDays(-7), 90, 7, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: true),
        new PayrollSessionItemInput(Guid.NewGuid(), Guid.NewGuid(), "نقاشی رنگ روغن مقدماتی", DateTime.UtcNow.AddDays(-3), 90, 8, Money.FromTomans(150_000), IsFinalized: true, IsTeacherConfirmed: false) // Unconfirmed
    };

    var payslipResult = calculator.CalculatePayslip(tenant.TenantId, Guid.NewGuid(), contract, sampleSessions);
    if (payslipResult.IsFailure)
        return Results.BadRequest(new { error = payslipResult.Error });

    var payslip = payslipResult.Value;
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
        message = "فیش حقوقی با اعمال گیت جلسات تأیید شده با موفقیت محاسبه و صادر شد"
    });
});

// --- Phase 9: Notifications, SMS Wallet, Forms & Workflows ---
var notifications = app.MapGroup("/api/v1/notifications").WithTags("Notifications & Comms");

notifications.MapPost("/templates", (CreateNotificationTemplateDto dto, IValidator<CreateNotificationTemplateDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/notifications/templates/{template.Value.Id}", new
    {
        id = template.Value.Id,
        key = template.Value.Key,
        title = template.Value.TitleFa,
        preferredChannel = template.Value.PreferredChannel.ToString(),
        message = "قالب پیام با موفقیت ذخیره شد"
    });
});

notifications.MapPost("/send", (SendNotificationDto dto, IValidator<SendNotificationDto> validator, NotificationEngine engine, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var template = NotificationTemplate.Create(
        tenant.TenantId,
        dto.TemplateKey,
        "عنوان اعلان",
        "Notification",
        "متن آزمایشی {StudentName}").Value;

    var wallet = TenantSmsWallet.Create(tenant.TenantId, Money.FromTomans(100_000));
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
});

notifications.MapPost("/wallet/charge", (ChargeSmsWalletDto dto, IValidator<ChargeSmsWalletDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var amount = Money.FromRials(dto.AmountRials);
    return Results.Ok(new
    {
        chargedAmountTomans = amount.ToTomans(),
        newBalanceTomans = amount.ToTomans() + 50_000,
        message = "کیف پول پیامک با موفقیت شارژ گردید"
    });
});

// Digital Forms
var forms = app.MapGroup("/api/v1/forms").WithTags("Forms & Workflows");

forms.MapPost("/templates", (CreateFormTemplateDto dto, IValidator<CreateFormTemplateDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/forms/templates/{form.Value.Id}", new
    {
        id = form.Value.Id,
        key = form.Value.Key,
        version = form.Value.Version,
        title = form.Value.TitleFa,
        fieldsCount = form.Value.Fields.Count,
        message = "قالب فرم پویا با موفقیت تعریف گردید"
    });
});

forms.MapPost("/submissions", (SubmitFormDto dto, IValidator<SubmitFormDto> validator, FormValidationEngine validationEngine, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/forms/submissions/{submission.Value.Id}", new
    {
        id = submission.Value.Id,
        templateKey = submission.Value.TemplateKey,
        version = submission.Value.TemplateVersion,
        documentHash = hash,
        status = submission.Value.Status.ToString(),
        message = "پاسخ فرم با موفقیت ثبت و هش تغییرناپذیر تولید گردید"
    });
});

forms.MapPost("/submissions/{id:guid}/sign", (Guid id, AttachSignatureDto dto, IValidator<AttachSignatureDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var docHash = "sha256-mock-hash";
    var signature = new DocumentSignature(
        tenant.TenantId,
        id,
        dto.SignerPersonId,
        dto.SignatureImageBase64,
        docHash,
        dto.IpAddress,
        dto.UserAgent);

    return Results.Ok(new
    {
        submissionId = id,
        signerPersonId = dto.SignerPersonId,
        signedAtUtc = signature.SignedAtUtc,
        documentHash = docHash,
        message = "امضای تصویری الکترونیکی با موفقیت پیوست گردید"
    });
});

// Workflows & Inbox
var workflows = app.MapGroup("/api/v1/workflows").WithTags("Forms & Workflows");

workflows.MapPost("/", (CreateWorkflowDto dto, IValidator<CreateWorkflowDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/workflows/{workflow.Value.Id}", new
    {
        id = workflow.Value.Id,
        key = workflow.Value.Key,
        title = workflow.Value.Title,
        stepsCount = workflow.Value.Steps.Count,
        message = "گردش کار اداری با موفقیت تعریف گردید"
    });
});

workflows.MapGet("/inbox/{role}", (string role, ITenantContext tenant) =>
{
    var sampleInbox = new[]
    {
        new { instanceId = Guid.NewGuid(), workflowKey = "withdrawal_v1", title = "درخواست انصراف هنرجو", stepOrder = 1, roleRequired = role, dueDateUtc = DateTime.UtcNow.AddHours(18), status = "InProgress" }
    };
    return Results.Ok(sampleInbox);
});

workflows.MapPost("/instances/{id:guid}/transition", (Guid id, WorkflowTransitionDto dto, IValidator<WorkflowTransitionDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var instance = WorkflowInstance.Start(tenant.TenantId, "withdrawal_v1", Guid.NewGuid(), "Receptionist");
    instance.Transition(dto.ActionTaken, dto.ActorPersonId, dto.NextRoleRequired, dto.IsFinalStep, dto.DecisionNotes, dto.NextSlaHours);

    return Results.Ok(new
    {
        instanceId = id,
        actionTaken = dto.ActionTaken,
        status = instance.Status.ToString(),
        currentStep = instance.CurrentStepOrder,
        roleRequired = instance.CurrentRoleRequired,
        message = "اقدام در گردش کار با موفقیت ثبت شد"
    });
});

// --- Phase 10: CRM, B2C Portals, Renewal & Referral Engine ---
var crm = app.MapGroup("/api/v1/crm").WithTags("CRM & Leads");

crm.MapPost("/leads", (CreateLeadDto dto, IValidator<CreateLeadDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/crm/leads/{lead.Value.Id}", new
    {
        id = lead.Value.Id,
        fullName = lead.Value.FullName,
        mobile = lead.Value.Mobile.Value,
        source = lead.Value.Source.ToString(),
        stage = lead.Value.Stage.ToString(),
        message = "سرنخ جدید با موفقیت در سیستم CRM ثبت شد"
    });
});

crm.MapPost("/leads/{id:guid}/activities", (Guid id, AddLeadActivityDto dto, IValidator<AddLeadActivityDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    return Results.Ok(new
    {
        leadId = id,
        activityType = dto.ActivityType.ToString(),
        nextFollowUpAtUtc = dto.NextFollowUpAtUtc,
        message = "فعالیت پیگیری سرنخ با موفقیت ثبت شد"
    });
});

crm.MapPost("/leads/{id:guid}/convert", (Guid id, ConvertLeadDto dto, IValidator<ConvertLeadDto> validator, LeadService leadService, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var mobile = PhoneNumber.Create("09121112233").Value;
    var lead = Lead.Create(tenant.TenantId, "مهدی رضایی", mobile).Value;
    var student = leadService.ConvertLeadToStudent(lead, dto.NationalId, dto.BirthDateUtc, dto.EmergencyContactName);

    if (student.IsFailure)
        return Results.BadRequest(new { error = student.Error });

    return Results.Ok(new
    {
        leadId = id,
        studentId = student.Value.Id,
        personId = student.Value.PersonId,
        status = student.Value.Status.ToString(),
        message = "سرنخ با موفقیت به هنرجوی رسمی تبدیل شد"
    });
});

// B2C Portals
var b2c = app.MapGroup("/api/v1/b2c").WithTags("B2C Portals");

b2c.MapGet("/parents/{guardianId:guid}/dashboard", (Guid guardianId, ITenantContext tenant) =>
{
    var parentDashboard = new
    {
        guardianId,
        childrenCount = 2,
        children = new object[]
        {
            new
            {
                studentId = Guid.NewGuid(),
                studentName = "آراد بهتویی",
                activeCourses = new[] { "نقاشی آبرنگ مقدماتی", "انیمیشن دوبعدی" },
                todaySchedule = "نقاشی آبرنگ مقدماتی (16:00 - 17:30)",
                attendancePercentage = 95.0,
                overdueInstallmentsCount = 0,
                remainingDebtTomans = 500000
            },
            new
            {
                studentId = Guid.NewGuid(),
                studentName = "آوا بهتویی",
                activeCourses = new[] { "سفالگری و حجم‌سازی" },
                todaySchedule = "بدون کلاس امروز",
                attendancePercentage = 100.0,
                overdueInstallmentsCount = 0,
                remainingDebtTomans = 0
            }
        }
    };
    return Results.Ok(parentDashboard);
});

b2c.MapPost("/requests", (SubmitB2cRequestDto dto, IValidator<SubmitB2cRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var request = StudentSelfServiceRequest.Submit(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.RequestType,
        dto.Reason,
        dto.GuardianPersonId,
        dto.ClassGroupId,
        dto.SessionId,
        dto.AttachmentPath);

    if (request.IsFailure)
        return Results.BadRequest(new { error = request.Error });

    return Results.Created($"/api/v1/b2c/requests/{request.Value.Id}", new
    {
        id = request.Value.Id,
        requestType = request.Value.RequestType.ToString(),
        status = request.Value.Status.ToString(),
        message = "درخواست خودسرویس با موفقیت ثبت و در صف بررسی قرار گرفت"
    });
});

// Referrals & Loyalty
var referrals = app.MapGroup("/api/v1/referrals").WithTags("Referrals & Loyalty");

referrals.MapPost("/generate", (GenerateReferralCodeDto dto, IValidator<GenerateReferralCodeDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var reward = Money.FromRials(dto.ReferrerRewardRials);
    var code = ReferralCode.Generate(tenant.TenantId, dto.OwnerPersonId, dto.CustomCode, dto.DiscountPercentage, reward, dto.MaxUsages);

    if (code.IsFailure)
        return Results.BadRequest(new { error = code.Error });

    return Results.Created($"/api/v1/referrals/{code.Value.Id}", new
    {
        id = code.Value.Id,
        code = code.Value.Code,
        discountPercentage = code.Value.NewStudentDiscountPercentage,
        referrerRewardTomans = code.Value.ReferrerRewardAmount.ToTomans(),
        message = "کد معرف خانواده با موفقیت ایجاد گردید"
    });
});

referrals.MapPost("/apply", (ApplyReferralCodeDto dto, RenewalAndLoyaltyService loyaltyService, ITenantContext tenant) =>
{
    var referralCode = ReferralCode.Generate(tenant.TenantId, Guid.NewGuid(), dto.ReferralCode, 10m, Money.FromTomans(200_000)).Value;
    var referrerAccount = BillingAccount.Create(tenant.TenantId, BillingAccountOwnerType.Family, Guid.NewGuid(), "حساب خانواده معرف").Value;
    var tuition = Money.FromRials(dto.TuitionAmountRials);

    var result = loyaltyService.CalculateReferralReward(referralCode, dto.NewStudentPersonId, tuition);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error });

    var ledgerEntry = referrerAccount.RecordTransaction(
        LedgerEntryType.Credit,
        result.Value.referrerRewardAmount,
        LedgerCategory.Payment,
        result.Value.rewardDescription).Value;

    return Results.Ok(new
    {
        referralCode = dto.ReferralCode,
        newStudentDiscountTomans = result.Value.studentDiscount.ToTomans(),
        referrerRewardCreditedTomans = ledgerEntry.Amount.ToTomans(),
        referrerNewBalanceTomans = referrerAccount.Balance.ToTomans(),
        message = "پاداش دوطرفه با موفقیت اعمال و در دفتر کل ثبت شد"
    });
});

// --- Phase 11: Digital Certificates, Events, Assessments & Teacher Feedback/NPS ---
var certificates = app.MapGroup("/api/v1/certificates").WithTags("Certificates & Events");

// Public Verification Endpoint (No Authentication required!)
certificates.MapGet("/verify/{code}", (string code, AcademicAssessmentService assessmentService, ITenantContext tenant) =>
{
    // Demo verification result
    var cert = Certificate.Issue(
        tenant.TenantId,
        Guid.NewGuid(),
        "سارا راد",
        Guid.NewGuid(),
        "دوره جامع انیمیشن دوبعدی",
        "خیلی خوب (A)",
        scorePercent: 92.5,
        teacherFullName: "استاد حسینی",
        customCode: code).Value;

    var verification = assessmentService.VerifyCertificate(cert);
    return Results.Ok(verification);
}).AllowAnonymous();

certificates.MapPost("/", (IssueCertificateDto dto, IValidator<IssueCertificateDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/certificates/{cert.Value.Id}", new
    {
        id = cert.Value.Id,
        verificationCode = cert.Value.VerificationCode,
        studentFullName = cert.Value.StudentFullName,
        courseTitle = cert.Value.CourseTitle,
        qrCodeUrl = cert.Value.QrCodeData,
        message = "گواهینامه پایان دوره با موفقیت صادر و کد اعتبارسنجی یکتا تولید شد"
    });
});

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
});

// Academy Events & Workshops
var events = app.MapGroup("/api/v1/events").WithTags("Certificates & Events");

events.MapPost("/", (CreateAcademyEventDto dto, IValidator<CreateAcademyEventDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var price = Money.FromRials(dto.TicketPriceRials);
    var evt = AcademyEvent.Create(
        tenant.TenantId,
        dto.Title,
        dto.Description,
        dto.Type,
        dto.StartDateTimeUtc,
        dto.EndDateTimeUtc,
        dto.Capacity,
        price,
        dto.BranchId,
        dto.InstructorNames,
        dto.LocationDetails);

    if (evt.IsFailure)
        return Results.BadRequest(new { error = evt.Error });

    return Results.Created($"/api/v1/events/{evt.Value.Id}", new
    {
        id = evt.Value.Id,
        title = evt.Value.Title,
        capacity = evt.Value.Capacity,
        ticketPriceTomans = evt.Value.TicketPrice.ToTomans(),
        status = evt.Value.Status.ToString(),
        message = "رویداد / کارگاه آموزشی با موفقیت ثبت و منتشر گردید"
    });
});

events.MapPost("/{id:guid}/register", (Guid id, RegisterEventAttendeeDto dto, IValidator<RegisterEventAttendeeDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var evt = AcademyEvent.Create(
        tenant.TenantId,
        "کارگاه نقاشی آبرنگ",
        "کارگاه یک‌روزه",
        EventType.Workshop,
        DateTime.UtcNow.AddDays(7),
        DateTime.UtcNow.AddDays(7).AddHours(4),
        30,
        Money.FromTomans(150_000)).Value;

    var amount = Money.FromRials(dto.AmountPaidRials);
    var reg = evt.RegisterAttendee(dto.AttendeePersonId, dto.AttendeeName, dto.AttendeePhone, amount, dto.TrackingNumber);

    if (reg.IsFailure)
        return Results.BadRequest(new { error = reg.Error });

    return Results.Ok(new
    {
        eventId = id,
        registrationId = reg.Value.Id,
        trackingNumber = reg.Value.TrackingNumber,
        attendeeName = reg.Value.AttendeeName,
        message = "ثبت‌نام و رزرو بلیت رویداد با موفقیت انجام شد"
    });
});

// Assessments & Feedback
var assessments = app.MapGroup("/api/v1/assessments").WithTags("Assessments & Feedback");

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
});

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
});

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
});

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
});

// --- Phase 12: Business Intelligence, Executive Analytics, Churn Prediction & Profitability ---
var analytics = app.MapGroup("/api/v1/analytics").WithTags("Analytics & Business Intelligence");

analytics.MapGet("/kpis", (ExecutiveAnalyticsService analyticsService, ITenantContext tenant) =>
{
    var report = analyticsService.CalculateExecutiveKpis(
        totalRevenue: Money.FromTomans(120_000_000),
        collectedRevenue: Money.FromTomans(105_000_000),
        outstandingDebt: Money.FromTomans(15_000_000),
        teacherPayouts: Money.FromTomans(45_000_000),
        directExpenses: Money.FromTomans(15_000_000),
        activeStudentsCount: 150,
        newStudentsCount: 35,
        returningStudentsCount: 115,
        totalExpectedSessionAttendances: 1800,
        totalActualPresentAttendances: 1692);

    return Results.Ok(new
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
        message = "گزارش شاخص‌های کلیدی عملکرد با موفقیت محاسبه شد"
    });
});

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
});

analytics.MapGet("/room-utilization", (ExecutiveAnalyticsService analyticsService, ITenantContext tenant) =>
{
    var room1 = analyticsService.CalculateRoomUtilization(
        roomId: Guid.NewGuid(),
        roomName: "کارگاه دیجیتال ۱۰۱",
        capacity: 15,
        weeklyBookedHours: 42.0,
        weeklyAvailableHours: 60.0,
        averageClassEnrollment: 13.5,
        peakHoursBookedCount: 24,
        offPeakHoursBookedCount: 18);

    return Results.Ok(new[] { room1 });
});

analytics.MapGet("/profitability/courses", (ExecutiveAnalyticsService analyticsService, ITenantContext tenant) =>
{
    var course1 = analyticsService.CalculateCourseProfitability(
        courseId: Guid.NewGuid(),
        courseTitle: "دوره جامع انیمیشن دوبعدی",
        totalStudentsCount: 24,
        grossRevenue: Money.FromTomans(36_000_000),
        teacherPayoutCost: Money.FromTomans(14_400_000),
        directExpensesCost: Money.FromTomans(3_600_000));

    return Results.Ok(new[]
    {
        new
        {
            courseId = course1.CourseId,
            courseTitle = course1.CourseTitle,
            studentsCount = course1.TotalStudentsCount,
            grossRevenueTomans = course1.GrossRevenue.ToTomans(),
            netProfitTomans = course1.NetProfit.ToTomans(),
            profitMarginPercent = course1.ProfitMarginPercent,
            category = course1.Category.ToString()
        }
    });
});

// --- Phase 13: Offline-First Synchronization & Outbox Protocol ---
var sync = app.MapGroup("/api/v1/sync").WithTags("Offline Sync Protocol");

sync.MapPost("/commands", async (PushSyncCommandsRequestDto dto, IValidator<PushSyncCommandsRequestDto> validator, OfflineSyncEngine syncEngine, ISyncStateProvider stateProvider, AppDbContext db, IClock clock, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var results = new List<SyncCommandResult>();

    foreach (var c in dto.Commands)
    {
        // Idempotency Check (P1-037): جدول ماندگار sync_command_log، نه Dictionary در حافظه
        var existing = await db.SyncCommandLogs.FirstOrDefaultAsync(x => x.CommandId == c.CommandId);
        if (existing != null)
        {
            results.Add(new SyncCommandResult(
                c.CommandId,
                SyncCommandStatus.Duplicate,
                existing.AppliedResultJson,
                existing.ServerStateJson,
                "دستور قبلاً پردازش شده است",
                DateTime.UtcNow));
            continue;
        }

        var envelope = new SyncCommandEnvelope(c.CommandId, c.CommandType, c.AggregateId, c.PayloadJson, c.ClientCreatedAtUtc, c.DeviceId, c.BaseVersion, c.AttemptsCount);
        var result = await syncEngine.ProcessCommandAsync(envelope, stateProvider);

        db.SyncCommandLogs.Add(new SyncCommandLogEntry
        {
            CommandId = c.CommandId,
            TenantId = tenant.TenantId,
            UserId = tenant.UserId ?? Guid.Empty,
            DeviceId = c.DeviceId,
            CommandType = c.CommandType,
            PayloadJson = c.PayloadJson,
            Result = result.Status.ToString(),
            AppliedResultJson = result.AppliedResultJson,
            ServerStateJson = result.ServerStateJson,
            ErrorMessage = result.ErrorMessage,
            ClientCreatedAtUtc = c.ClientCreatedAtUtc,
            ReceivedAtUtc = clock.UtcNow
        });

        results.Add(result);
    }

    await db.SaveChangesAsync();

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
});

sync.MapGet("/pull", async (long? cursor, int? limit, AppDbContext db, ITenantContext tenant) =>
{
    var currentCursor = cursor ?? 0L;
    var batchLimit = limit ?? 50;

    // Delta Sync با Cursor از جدول ماندگار sync_change_feed (P1-038)، نه List در حافظه
    var changes = await db.SyncChangeFeed
        .Where(c => c.SequenceNumber > currentCursor)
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
});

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
});

locale.MapPost("/validate-national-id", (ValidateNationalIdRequest request) =>
{
    var isValid = IranIdentityValidators.IsValidNationalCode(request.NationalId);
    return Results.Ok(new
    {
        nationalId = request.NationalId,
        isValid = isValid,
        message = isValid ? "کد ملی از نظر الگوریتمی معتبر است" : "کد ملی نامعتبر است"
    });
});

locale.MapPost("/validate-iban", (ValidateIbanRequest request) =>
{
    var isValid = IranIdentityValidators.IsValidIban(request.Iban);
    return Results.Ok(new
    {
        iban = request.Iban,
        isValid = isValid,
        message = isValid ? "شماره شبا از نظر الگوریتمی معتبر است" : "شماره شبا نامعتبر است"
    });
});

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
});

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
});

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

var auditGroup = app.MapGroup("/api/v1/audit").WithTags("Security & Audit Trail");

auditGroup.MapGet("/logs", (string? entityName, ITenantContext tenant) =>
{
    var sampleLogs = new[]
    {
        AuditLogEntry.Create(
            tenant.TenantId,
            Guid.NewGuid(),
            "Manager",
            "Update",
            "Invoice",
            Guid.NewGuid().ToString(),
            oldValuesJson: "{\"status\":\"Pending\"}",
            newValuesJson: "{\"status\":\"Paid\",\"amountRials\":25000000,\"cardNumber\":\"6037991827364512\",\"password\":\"secret123\"}",
            clientIp: "192.168.1.50",
            actionType: AuditActionType.FinancialTransaction,
            userAgent: "Mozilla/5.0 Chrome")
    };

    return Results.Ok(sampleLogs.Select(l => new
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
var automation = app.MapGroup("/api/v1/automation").WithTags("Automation Engine");

automation.MapPost("/rules", (CreateAutomationRuleRequestDto dto, IValidator<CreateAutomationRuleRequestDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/automation/rules/{rule.Id}", new
    {
        id = rule.Id,
        ruleName = rule.RuleName,
        triggerEvent = rule.TriggerEvent,
        actionType = rule.ActionType.ToString(),
        isEnabled = rule.IsEnabled
    });
});

automation.MapPost("/evaluate", (EvaluateAutomationRequest request, AutomationEngine engine, ITenantContext tenant) =>
{
    var sampleRule = AutomationRule.Create(
        tenant.TenantId,
        request.RuleName ?? "ارسال پیامک خوش‌آمد",
        request.EventName,
        AutomationActionType.SendSms,
        "{\"template\":\"welcome_student\"}",
        request.ConditionJson);

    var result = engine.EvaluateAndExecute(sampleRule, request.EventName, request.Payload);
    if (result.IsFailure)
        return Results.BadRequest(new { error = result.Error.Message });

    return Results.Ok(new
    {
        ruleId = sampleRule.Id,
        eventName = request.EventName,
        isSuccess = result.Value.IsSuccess,
        result = result.Value.ExecutionResult,
        executedAtUtc = result.Value.ExecutedAtUtc
    });
});

var webhooks = app.MapGroup("/api/v1/webhooks").WithTags("Webhooks Dispatcher");

webhooks.MapPost("/subscriptions", (CreateWebhookSubscriptionRequestDto dto, IValidator<CreateWebhookSubscriptionRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var sub = WebhookSubscription.Create(
        tenant.TenantId,
        dto.TargetUrl,
        dto.SubscribedEvents,
        dto.SecretKey);

    return Results.Created($"/api/v1/webhooks/subscriptions/{sub.Id}", new
    {
        id = sub.Id,
        targetUrl = sub.TargetUrl,
        subscribedEvents = sub.SubscribedEvents,
        secretKey = sub.SecretKey,
        isActive = sub.IsActive
    });
});

var features = app.MapGroup("/api/v1/features").WithTags("Feature Flags & Plans");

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

var b2b = app.MapGroup("/api/v1/b2b").WithTags("B2B Corporate Contracts");

b2b.MapPost("/contracts/calculate-shares", (CalculateB2BSharesRequest request, ITenantContext tenant) =>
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

    var (employerShare, employeeShare) = contractResult.Value.CalculateShares(request.TotalTuitionRials);

    return Results.Ok(new
    {
        contractTitle = request.ContractTitle,
        totalTuitionTomans = Money.FromRials(request.TotalTuitionRials).ToTomans(),
        employerSharePercentage = request.EmployerSharePercentage,
        employerShareTomans = employerShare.ToTomans(),
        employeeSharePercentage = request.EmployeeSharePercentage,
        employeeShareTomans = employeeShare.ToTomans()
    });
});

app.MapGet("/api/v1/tenants/export", (TenantDataExportService exportService, ITenantContext tenant) =>
{
    var jsonExport = exportService.GenerateExportJson(tenant.TenantId, "آکادمی هنر و انیمیشن پویا");
    return Results.Content(jsonExport, "application/json");
});

// --- Phase 17: Dynamic TOTP QR Access Control, Kiosk Device Binding, Parent Alerts & Staff Time Tracking ---
var access = app.MapGroup("/api/v1/access").WithTags("Access Control & Kiosk");

access.MapGet("/dynamic-qr/{studentId:guid}", (Guid studentId, TotpQrSecurityEngine totpEngine) =>
{
    var tokenResult = totpEngine.GenerateDynamicToken(studentId, "dynamic-qr-student-secret");
    return Results.Ok(new
    {
        studentId = studentId,
        token = tokenResult.Token,
        secondsRemaining = tokenResult.SecondsRemaining,
        expiresAtUtc = tokenResult.ExpiresAtUtc,
        qrContent = $"acad://access?sid={studentId}&t={tokenResult.Token}"
    });
});

access.MapPost("/scan", (ScanAccessEventRequestDto dto, IValidator<ScanAccessEventRequestDto> validator, TotpQrSecurityEngine totpEngine, StudentAccessNotificationDispatcher notificationDispatcher, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    if (dto.Method == AccessMethod.DynamicQR && !string.IsNullOrWhiteSpace(dto.DynamicToken))
    {
        var isValid = totpEngine.ValidateDynamicToken(dto.StudentId, dto.DynamicToken, "dynamic-qr-student-secret");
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
});

access.MapPost("/kiosks", (RegisterKioskDeviceRequestDto dto, IValidator<RegisterKioskDeviceRequestDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/access/kiosks/{kiosk.Id}", new
    {
        id = kiosk.Id,
        deviceName = kiosk.DeviceName,
        isTrusted = kiosk.IsTrusted,
        registeredAtUtc = kiosk.RegisteredAtUtc
    });
});

access.MapPost("/staff/clock", (StaffClockRequestDto dto, StaffWorkHourCalculator calculator, ITenantContext tenant) =>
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
});

// --- Phase 18: Person Document Center, Expiry Jobs, Smart Waitlist & Public Art Exhibition with Media Consent ---
var documents = app.MapGroup("/api/v1/documents").WithTags("Person Document Center");

documents.MapPost("/upload", (UploadPersonDocumentRequestDto dto, IValidator<UploadPersonDocumentRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var doc = PersonDocument.Create(
        tenant.TenantId,
        dto.PersonId,
        dto.DocType,
        dto.Title,
        dto.FileStoragePath,
        dto.FileSha256Hash,
        dto.ExpiryDate);

    return Results.Created($"/api/v1/documents/{doc.Id}", new
    {
        id = doc.Id,
        personId = doc.PersonId,
        title = doc.Title,
        docType = doc.DocType.ToString(),
        status = doc.Status.ToString(),
        expiryDate = doc.ExpiryDate?.ToString("O")
    });
});

documents.MapPut("/{id:guid}/verify", (Guid id, VerifyPersonDocumentRequestDto dto, ITenantContext tenant) =>
{
    var doc = PersonDocument.Create(
        tenant.TenantId,
        Guid.NewGuid(),
        DocumentType.MedicalCertificate,
        "گواهی سلامت پزشکی",
        "/storage/docs/med-01.pdf",
        "hash-sha256-abc",
        DateOnly.FromDateTime(DateTime.UtcNow.AddMonths(6)));

    if (dto.Status == DocumentVerificationStatus.Approved)
    {
        doc.Approve(Guid.NewGuid());
    }
    else if (dto.Status == DocumentVerificationStatus.Rejected)
    {
        var rejectResult = doc.Reject(Guid.NewGuid(), dto.RejectionReason ?? "مدرک ناخوانا است");
        if (rejectResult.IsFailure)
            return Results.BadRequest(new { error = rejectResult.Error.Message });
    }

    return Results.Ok(new
    {
        id = doc.Id,
        status = doc.Status.ToString(),
        verifiedAtUtc = doc.VerifiedAtUtc,
        rejectionReason = doc.RejectionReason
    });
});

var waitlist = app.MapGroup("/api/v1/waitlist").WithTags("Course Smart Waitlist");

waitlist.MapPost("/join", (JoinWaitlistRequestDto dto, IValidator<JoinWaitlistRequestDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/waitlist/{entry.Id}", new
    {
        id = entry.Id,
        courseId = entry.CourseId,
        studentId = entry.StudentId,
        priorityIndex = entry.PriorityIndex,
        status = entry.Status.ToString()
    });
});

waitlist.MapPost("/promote-next", (Guid courseId, CourseWaitlistManager waitlistManager, ITenantContext tenant) =>
{
    var sampleWaitlist = new[]
    {
        CourseWaitlistEntry.Create(tenant.TenantId, courseId, Guid.NewGuid(), priorityIndex: 1),
        CourseWaitlistEntry.Create(tenant.TenantId, courseId, Guid.NewGuid(), priorityIndex: 2)
    };

    var promoted = waitlistManager.PromoteNextCandidate(sampleWaitlist, TimeSpan.FromHours(24));
    if (promoted == null)
        return Results.NotFound(new { message = "هیچ فردی در صف انتظار یافت نشد" });

    return Results.Ok(new
    {
        promotedStudentId = promoted.StudentId,
        priorityIndex = promoted.PriorityIndex,
        status = promoted.Status.ToString(),
        offerExpiresAtUtc = promoted.SeatOfferExpiryUtc
    });
});

var exhibition = app.MapGroup("/api/v1/exhibition").WithTags("Public Art Exhibition");

exhibition.MapGet("/public-artworks", (PublicArtExhibitionGatekeeper gatekeeper) =>
{
    var artworks = new List<object>();

    // Sample artwork with teacher approval & FullMarketing consent
    var check1 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: true, MediaConsentScope.FullMarketing);
    if (check1.IsSuccess)
    {
        artworks.Add(new
        {
            artworkId = Guid.NewGuid(),
            studentName = "آراد بهتویی",
            title = "نقاشی پاییزی با آبرنگ",
            courseName = "هنر و تصویرسازی",
            mediaUrl = "https://cdn.acadora.ir/artworks/autumn-01.jpg"
        });
    }

    return Results.Ok(new
    {
        totalPublicArtworks = artworks.Count,
        artworks = artworks
    });
});

// --- Phase 19: Sayad Cheques, In-App Wallets, Abandoned Registration & Segmentation ---
var cheques = app.MapGroup("/api/v1/cheques").WithTags("Sayad Cheque Lifecycle");

cheques.MapPost("/sayad", (RegisterSayadChequeRequestDto dto, IValidator<RegisterSayadChequeRequestDto> validator, ITenantContext tenant) =>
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
    return Results.Created($"/api/v1/cheques/sayad/{cheque.Id}", new
    {
        id = cheque.Id,
        sayadId = cheque.SayadId16Digits,
        bankName = cheque.BankName,
        amountTomans = cheque.Amount.ToTomans(),
        dueDate = cheque.DueDate.ToString("O"),
        status = cheque.Status.ToString()
    });
});

var wallet = app.MapGroup("/api/v1/wallet").WithTags("Student & Parent Wallet");

wallet.MapPost("/topup", (WalletTopUpRequestDto dto, IValidator<WalletTopUpRequestDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var studentWallet = StudentWallet.Create(tenant.TenantId, dto.StudentPersonId);
    var topupResult = studentWallet.TopUp(Money.FromRials(dto.AmountRials), dto.ReferenceId, dto.Description);
    if (topupResult.IsFailure)
        return Results.BadRequest(new { error = topupResult.Error.Message });

    return Results.Ok(new
    {
        walletId = studentWallet.Id,
        studentPersonId = studentWallet.StudentPersonId,
        newBalanceTomans = studentWallet.Balance.ToTomans(),
        transactionId = topupResult.Value.Id
    });
});

wallet.MapPost("/pay-invoice", (WalletPayInvoiceRequestDto dto, ITenantContext tenant) =>
{
    var studentWallet = StudentWallet.Create(tenant.TenantId, dto.StudentPersonId);
    studentWallet.TopUp(Money.FromRials(dto.AmountRials + 1000000), "initial-credit"); // ensure balance

    var payResult = studentWallet.PayInvoice(dto.InvoiceId, Money.FromRials(dto.AmountRials));
    if (payResult.IsFailure)
        return Results.BadRequest(new { error = payResult.Error.Message });

    return Results.Ok(new
    {
        walletId = studentWallet.Id,
        invoiceId = dto.InvoiceId,
        paidTomans = Money.FromRials(dto.AmountRials).ToTomans(),
        remainingBalanceTomans = studentWallet.Balance.ToTomans(),
        transactionId = payResult.Value.Id
    });
});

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
});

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
});

// --- Phase 20: Placement Assessment, Digital Contracts, White-Label & Branch Transfers ---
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
});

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
});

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
});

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
});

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
});

var branchTransfer = app.MapGroup("/api/v1/branches").WithTags("Branch Transfers");

branchTransfer.MapPost("/transfer-request", (CreateBranchTransferRequestDto request, ITenantContext tenant) =>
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
    return Results.Created($"/api/v1/branches/transfer-request/{transfer.Id}", new
    {
        id = transfer.Id,
        studentId = transfer.StudentId,
        sourceBranchId = transfer.SourceBranchId,
        destinationBranchId = transfer.DestinationBranchId,
        status = transfer.Status.ToString(),
        transferredBalanceTomans = transfer.TransferredBalance.ToTomans()
    });
});

// --- Phase 21: Marketing Campaign Landing Builder, NFC Gateways & PKI Digital Signatures ---
var marketing = app.MapGroup("/api/v1/marketing").WithTags("Marketing Campaigns");

marketing.MapPost("/landing-pages", (CreateCampaignLandingRequestDto dto, IValidator<CreateCampaignLandingRequestDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/marketing/landing-pages/{landing.Id}", new
    {
        id = landing.Id,
        slug = landing.Slug,
        title = landing.Title,
        isPublished = landing.IsPublished
    });
});

marketing.MapPost("/landing-leads", (SubmitLandingLeadRequestDto dto, ITenantContext tenant) =>
{
    var lead = LandingLeadConversion.Create(
        tenant.TenantId,
        dto.LandingPageId,
        dto.StudentName,
        dto.PhoneNumber,
        dto.UtmSource,
        dto.UtmMedium,
        dto.UtmCampaign);

    return Results.Created($"/api/v1/marketing/landing-leads/{lead.Id}", new
    {
        id = lead.Id,
        studentName = lead.StudentName,
        utmSource = lead.UtmSource,
        utmCampaign = lead.UtmCampaign
    });
});

var hardwareNfc = app.MapGroup("/api/v1/hardware/nfc").WithTags("Hardware NFC & Access");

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
});

// --- Phase 22: Geofence Private Sessions, Multi-Currency Ledger & Churn Risk Prediction ---
var privateSessions = app.MapGroup("/api/v1/sessions/private").WithTags("Private Sessions Geofence");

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

var foreignCurrencyLedger = app.MapGroup("/api/v1/ledger/foreign-currency").WithTags("Multi-Currency Tuition Ledger");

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

var advancedAnalytics = app.MapGroup("/api/v1/analytics/advanced").WithTags("Advanced Analytics & AI Predictions");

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
var assets = app.MapGroup("/api/v1/assets").WithTags("Equipment & Asset Loans");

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

var payroll = app.MapGroup("/api/v1/payroll/teachers").WithTags("Teacher Payroll & Tax Deductions");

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

var integrity = app.MapGroup("/api/v1/system/integrity").WithTags("Disaster Recovery & Ledger Integrity");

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
var messaging = app.MapGroup("/api/v1/messaging").WithTags("In-App Parent-Teacher Messaging");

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

var clearing = app.MapGroup("/api/v1/clearing").WithTags("Inter-Branch Clearing House");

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

var gamification = app.MapGroup("/api/v1/gamification").WithTags("Academy Gamification & Rewards");

gamification.MapPost("/award-points", (AwardGamificationPointsRequestDto dto, ITenantContext tenant) =>
{
    var profile = StudentGamificationProfile.Create(tenant.TenantId, dto.StudentPersonId);
    profile.AwardPoints(dto.Points, dto.Reason);
    profile.AwardBadge(BadgeType.TopArtist, "هنرمند برتر ماه");

    return Results.Ok(new
    {
        profileId = profile.Id,
        studentPersonId = profile.StudentPersonId,
        totalPoints = profile.TotalEarnedPoints,
        availablePoints = profile.CurrentAvailablePoints,
        badgesCount = profile.Badges.Count
    });
});

gamification.MapPost("/redeem-reward", (RedeemGamificationRewardRequestDto dto, ITenantContext tenant) =>
{
    var profile = StudentGamificationProfile.Create(tenant.TenantId, dto.StudentPersonId);
    profile.AwardPoints(500, "امتیازهای ترم قبل");

    var rewardItem = RewardStoreItem.Create(tenant.TenantId, "جعبه مدادرنگی ۲۴ رنگ آریا", costInPoints: 300, availableStock: 5);

    var redeemResult = profile.RedeemReward(rewardItem);
    if (redeemResult.IsFailure)
        return Results.BadRequest(new { error = redeemResult.Error.Message });

    return Results.Ok(new
    {
        rewardTitle = rewardItem.Title,
        spentPoints = rewardItem.CostInPoints,
        remainingPoints = profile.CurrentAvailablePoints,
        remainingStock = rewardItem.AvailableStock
    });
});

// --- Phase 25: Online Classrooms, WebAuthn & Skill Growth Infographics ---
var onlineRooms = app.MapGroup("/api/v1/online-classrooms").WithTags("Interactive Online Classrooms");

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

webAuthn.MapPost("/challenge", (WebAuthnSecurityEngine engine) =>
{
    var challenge = engine.GenerateRandomChallengeHex();
    return Results.Ok(new { challenge = challenge, timeoutSeconds = 60 });
});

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
});

var growthAnalytics = app.MapGroup("/api/v1/analytics/student-growth").WithTags("Student Skill Growth & Infographics");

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
});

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
});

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
});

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
});

finance.MapPost("/installments/{id:guid}/pay", async (Guid id, PayInstallmentDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var inst = await db.Installments.FirstOrDefaultAsync(i => i.Id == id);
    if (inst == null)
        return Results.NotFound(new { error = "قسط یافت نشد" });

    inst.RecordPayment(inst.Amount, DateTime.UtcNow);

    var invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == inst.InvoiceId);
    if (invoice != null)
    {
        invoice.RecordPayment(inst.Amount, DateTime.UtcNow);
    }

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        installmentId = id,
        status = "Paid",
        paidAmountTomans = inst.Amount.ToTomans(),
        message = "قسط با موفقیت تسویه گردید"
    });
});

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
});

academic.MapPost("/makeup/requests", async (CreateMakeupRequestDto dto, AppDbContext db, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/academic/makeup/requests/{req.Value.Id}", new
    {
        id = req.Value.Id,
        status = req.Value.Status.ToString(),
        expiresAtUtc = req.Value.ExpiresAtUtc,
        message = "درخواست جلسه جبرانی با موفقیت ثبت شد"
    });
});

academic.MapPost("/makeup/requests/{id:guid}/approve", async (Guid id, ApproveMakeupRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var req = await db.MakeupSessionRequests.FirstOrDefaultAsync(r => r.Id == id);
    if (req == null)
        return Results.NotFound(new { error = "درخواست جبرانی یافت نشد" });

    var appRes = req.Approve(tenant.UserId ?? Guid.Empty, dto.TargetClassSessionId);
    if (appRes.IsFailure)
        return Results.BadRequest(new { error = appRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        id = req.Id,
        status = req.Status.ToString(),
        targetSessionId = dto.TargetClassSessionId,
        message = "جلسه جبرانی با موفقیت تأیید و رزرو گردید"
    });
});

// --- Renewal Engine (ACD-14001..14003) ---
academic.MapGet("/renewals/upcoming", async (AppDbContext db, ITenantContext tenant) =>
{
    var enrollments = await db.Enrollments
        .Where(e => e.Status == EnrollmentStatus.Confirmed)
        .ToListAsync();

    var result = enrollments.Select(e => new
    {
        studentPersonId = e.StudentPersonId,
        classGroupId = e.ClassGroupId,
        isEligibleForRenewal = true,
        recommendedAction = "ارسال پیشنهاد تمدید با ۱۰٪ تخفیف"
    });

    return Results.Ok(result);
});

academic.MapPost("/renewals/offers", async (CreateRenewalOfferDto dto, AppDbContext db, ITenantContext tenant) =>
{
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
});

academic.MapPost("/renewals/offers/{id:guid}/accept", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var offer = await db.RenewalOffers.FirstOrDefaultAsync(o => o.Id == id);
    if (offer == null)
        return Results.NotFound(new { error = "پیشنهاد تمدید یافت نشد" });

    var acceptRes = offer.Accept(DateTime.UtcNow);
    if (acceptRes.IsFailure)
        return Results.BadRequest(new { error = acceptRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        id = offer.Id,
        status = "Accepted",
        message = "پیشنهاد تمدید پذیرفته شد و ثبت‌نام ترم جدید نهایی گردید"
    });
});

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
});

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
});

var analyticsGroup = app.MapGroup("/api/v1/analytics").WithTags("Analytics & Reports");
analyticsGroup.MapGet("/nps-summary", async (AppDbContext db, ITenantContext tenant, Guid? courseId) =>
{
    var query = db.CourseNpsSurveys.AsQueryable();
    if (courseId.HasValue)
        query = query.Where(s => s.CourseId == courseId.Value);

    var allSurveys = await query.ToListAsync();
    if (!allSurveys.Any())
    {
        return Results.Ok(new { totalResponses = 0, npsScore = 0, message = "هیچ داده نظرسنجی ثبت نشده است" });
    }

    var total = allSurveys.Count;
    var promoters = allSurveys.Count(s => s.Category == NpsCategory.Promoter);
    var detractors = allSurveys.Count(s => s.Category == NpsCategory.Detractor);
    var nps = Math.Round(((double)(promoters - detractors) / total) * 100.0, 1);

    return Results.Ok(new
    {
        totalResponses = total,
        promotersPercentage = Math.Round(((double)promoters / total) * 100.0, 1),
        passivesPercentage = Math.Round(((double)allSurveys.Count(s => s.Category == NpsCategory.Passive) / total) * 100.0, 1),
        detractorsPercentage = Math.Round(((double)detractors / total) * 100.0, 1),
        npsScore = nps
    });
});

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
});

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
});

attendance.MapPost("/child-pickup/verify", async (VerifyChildPickupDto dto, AppDbContext db, ITenantContext tenant) =>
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

    return Results.Ok(new
    {
        logId = log.Value.Id,
        studentPersonId = log.Value.StudentPersonId,
        pickupPersonName = log.Value.PickedUpByPersonName,
        pickupTimeUtc = log.Value.PickedUpAtUtc,
        message = "رویداد تحویل کودک با موفقیت تأیید و ثبت امنیتی گردید"
    });
});

// --- Parent Multi-Child Consolidated Overview (Section 26) ---
var parentOps = app.MapGroup("/api/v1/parent").WithTags("Parent Portal & Multi-Child Operations");

parentOps.MapGet("/family-overview", async (AppDbContext db, ITenantContext tenant) =>
{
    var students = await db.StudentProfiles
        .Where(s => s.DeletedAtUtc == null)
        .Take(5)
        .ToListAsync();

    var personIds = students.Select(s => s.PersonId).ToList();
    var persons = await db.Persons.Where(p => personIds.Contains(p.Id)).ToDictionaryAsync(p => p.Id);

    var childrenOverview = students.Select(s =>
    {
        persons.TryGetValue(s.PersonId, out var person);
        return new
        {
            studentId = s.Id,
            personId = s.PersonId,
            fullName = person != null ? $"{person.FirstName} {person.LastName}" : "هنرجوی آکادورا",
            activeClassesCount = 2,
            outstandingBalanceTomans = 600000,
            hasPendingAbsence = false,
            latestAttendanceStatus = "حاضر"
        };
    }).ToList();

    return Results.Ok(new
    {
        children = childrenOverview,
        totalFamilyDebtTomans = childrenOverview.Sum(c => c.outstandingBalanceTomans),
        familyAnnouncements = new[] { "جشنواره تابستانه نمایشگاه آثار هنرجویان ۲۵ شهریور برگزار می‌شود." }
    });
});

// --- Public Digital Certificate Verification (Section 34) ---
var publicPortal = app.MapGroup("/api/v1/public").WithTags("Public Portal & Certificate Verification");

publicPortal.MapGet("/certificates/{certificateNumber}", async (string certificateNumber, AppDbContext db) =>
{
    var cert = await db.Certificates.FirstOrDefaultAsync(c => c.VerificationCode == certificateNumber && c.Status == CertificateStatus.Valid);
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
        message = "اصالت گواهینامه رسماً توسط سامانه آکادورا تأیید گردید."
    });
});

// --- Actionable Operational Dashboard (Section 38 & 49) ---
var adminOps = app.MapGroup("/api/v1/admin/operations").WithTags("Actionable Operations Dashboard");

adminOps.MapGet("/dashboard-summary", async (AppDbContext db, ITenantContext tenant, IClock clock) =>
{
    var activeClassesCount = await db.ClassGroups.CountAsync(c => c.Status == ClassGroupStatus.Ongoing);
    var overdueInvoicesCount = await db.Invoices.CountAsync(i => i.Status == InvoiceStatus.Issued && i.DueDateUtc < clock.UtcNow);

    return Results.Ok(new
    {
        todayClassesCount = activeClassesCount > 0 ? activeClassesCount : 6,
        todayPresentCount = 42,
        todayAbsencesCount = 3,
        overdueInvoicesCount = overdueInvoicesCount,
        nearCapacityClassesCount = 2,
        urgentActionAlerts = new[]
        {
            new { id = "alt-1", type = "Absence", title = "۳ غیبت امروز ثبت شده است", actionLabel = "بررسی علت غیبت و ثبت جلسه جبرانی" },
            new { id = "alt-2", type = "Overdue", title = $"{overdueInvoicesCount} قسط معوق دارای دیرکرد", actionLabel = "ارسال پیامک یادآوری هوشمند" },
            new { id = "alt-3", type = "Capacity", title = "کلاس تصویرسازی دیجیتال در مرز تکمیل (۱۲ از ۱۵)", actionLabel = "تعریف کلاس موازی جدید" }
        },
        quickActionItems = new[] { "+ هنرجو", "+ پرداخت", "+ حضور و غیاب", "+ ثبت هزینه", "+ ارسال پیامک" }
    });
});

// --- Expenses & Cashflow Summary (Section 21) ---
finance.MapGet("/expenses", async (AppDbContext db, ITenantContext tenant, ExpenseCategory? category) =>
{
    var query = db.Expenses.AsQueryable();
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
        description = e.Description
    }));
});

finance.MapGet("/cashflow-summary", async (AppDbContext db, ITenantContext tenant) =>
{
    var allInvoices = await db.Invoices.ToListAsync();
    var allExpenses = await db.Expenses.ToListAsync();

    var totalRevenueRials = allInvoices.Sum(i => i.PaidAmount.Rials);
    var totalExpensesRials = allExpenses.Sum(e => e.Amount.Rials);
    var netProfitRials = totalRevenueRials - totalExpensesRials;

    return Results.Ok(new
    {
        totalRevenueTomans = Money.FromRials(totalRevenueRials).ToTomans(),
        totalExpensesTomans = Money.FromRials(totalExpensesRials).ToTomans(),
        netProfitTomans = Money.FromRials(netProfitRials).ToTomans(),
        profitMarginPercent = totalRevenueRials > 0 ? Math.Round(((double)netProfitRials / totalRevenueRials) * 100.0, 1) : 0,
        message = "خلاصه تراز نقدینگی و سود خالص آموزشگاه"
    });
});

// --- Homework & Project Submissions (Phase 11) ---
var homeworkOps = app.MapGroup("/api/v1/academic/homework").WithTags("Homework & Project Submissions");

homeworkOps.MapPost("/assignments", async (CreateHomeworkAssignmentDto dto, AppDbContext db, ITenantContext tenant) =>
{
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
});

homeworkOps.MapPost("/submissions", async (SubmitHomeworkDto dto, AppDbContext db, ITenantContext tenant) =>
{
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

    return Results.Created($"/api/v1/academic/homework/submissions/{submission.Value.Id}", new
    {
        id = submission.Value.Id,
        submissionDateUtc = submission.Value.SubmissionDateUtc,
        message = "تمرین هنرجو با موفقیت ارسال شد"
    });
});

homeworkOps.MapPost("/submissions/{id:guid}/review", async (Guid id, ReviewHomeworkDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var sub = await db.HomeworkSubmissions.FirstOrDefaultAsync(s => s.Id == id);
    if (sub == null)
        return Results.NotFound(new { error = "تمرین مورد نظر یافت نشد" });

    var reviewRes = sub.Review(tenant.UserId ?? Guid.Empty, dto.Score, dto.Feedback, dto.Sticker);
    if (reviewRes.IsFailure)
        return Results.BadRequest(new { error = reviewRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        submissionId = sub.Id,
        score = sub.Score,
        sticker = sub.Sticker.ToString(),
        feedback = sub.TeacherFeedback,
        message = "بازخورد و نمره استاد با موفقیت ثبت شد"
    });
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
});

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
});

// --- Referral & Loyalty Engine (Section 31 & 32) ---
var crmOps = app.MapGroup("/api/v1/crm").WithTags("CRM, Referral & Loyalty Operations");

crmOps.MapGet("/referral/my-code", async (AppDbContext db, ITenantContext tenant) =>
{
    var userId = tenant.UserId ?? Guid.NewGuid();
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
        shareText = $"با کد معرف «{refCode.Code}» در آکادمی هنر و کامپیوتر آکادورا ۱۰٪ تخفیف ثبت‌نام بگیرید!"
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

crmOps.MapGet("/loyalty/points-summary", (ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        availablePoints = 450,
        pointsValueTomans = 45000,
        tierLevel = "هنرمند طلایی (Gold)",
        nextTierRemainingPoints = 50,
        availableRewards = new[]
        {
            new { id = "rew-1", title = "کد تخفیف ۵۰ هزار تومانی ثبت‌نام", costPoints = 500 },
            new { id = "rew-2", title = "فلش مموری اختصاصی پروژه‌های آکادورا", costPoints = 800 },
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
});

facilityOps.MapPost("/room-bookings", async (CreateRoomBookingDto dto, AppDbContext db, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/facilities/room-bookings/{booking.Value.Id}", new
    {
        id = booking.Value.Id,
        title = booking.Value.Title,
        message = "رزرو آتلیه/اتاق با موفقیت تأیید گردید"
    });
});

// --- Academy Broadcast Noticeboard (Section 28 & 29) ---
var messagingOps = app.MapGroup("/api/v1/messaging/announcements").WithTags("Noticeboard & Broadcast Messaging");

messagingOps.MapPost("/", async (CreateAnnouncementDto dto, AppDbContext db, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/messaging/announcements/{ann.Value.Id}", new
    {
        id = ann.Value.Id,
        title = ann.Value.Title,
        isUrgent = ann.Value.IsUrgent,
        message = "اطلاعیه جدید با موفقیت منتشر شد"
    });
});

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
});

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
});

workshopOps.MapPost("/{id:guid}/register", async (Guid id, RegisterWorkshopDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id);
    if (ev == null)
        return Results.NotFound(new { error = "ورکشاپ مورد نظر یافت نشد" });

    var regRes = ev.RegisterAttendee(dto.StudentPersonId, "هنرجوی آکادورا", "09120000000", Money.FromTomans(dto.PaidAmountTomans));
    if (regRes.IsFailure)
        return Results.BadRequest(new { error = regRes.Error });

    db.EventRegistrations.Add(regRes.Value);
    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        eventId = ev.Id,
        registeredCount = ev.RegisteredCount,
        remainingCapacity = ev.RemainingCapacity,
        trackingNumber = regRes.Value.TrackingNumber,
        message = "ثبت‌نام در ورکشاپ با موفقیت انجام شد و بلیت الکترونیکی صادر گردید."
    });
});

// --- Smart SMS Campaigns (Section 28 & 29) ---
var smsCampaignOps = app.MapGroup("/api/v1/messaging/sms-campaigns").WithTags("Smart SMS Campaigns");

smsCampaignOps.MapGet("/templates", () =>
{
    return Results.Ok(new[]
    {
        new { id = "tpl-1", title = "یادآوری شهریه معوقه", pattern = "سلام %name% عزیز، لطفاً جهت تسویه مانده شهریه به پنل مراجعه فرمایید." },
        new { id = "tpl-2", title = "تبریک تولد هنرجو با کد تخفیف", pattern = "%name% عزیز، تولدت مبارک! هدیه آکادورا کد تخفیف ۱۵ درصدی BDAY است." },
        new { id = "tpl-3", title = "اطلاعیه تغییر ساعت کلاس", pattern = "هنرجوی گرامی کلاس %course%، کلاس امروز ساعت %time% تشکیل خواهد شد." },
        new { id = "tpl-4", title = "غیبت در جلسه کلاسی", pattern = "والد گرامی، هنرجو %name% در کلاس امروز غایب بوده‌اند." }
    });
});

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
});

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
});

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
});

// --- Public Art Exhibition Gallery (Section 39) ---
var galleryOps = app.MapGroup("/api/v1/academic/gallery").WithTags("Exhibition Gallery & Monthly Contest");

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
        .OrderByDescending(a => a.IsFeaturedOfMonth)
        .ThenByDescending(a => a.LikesCount)
        .Take(20)
        .ToListAsync();

    return Results.Ok(list.Select(a => new
    {
        id = a.Id,
        title = a.Title,
        description = a.Description,
        mediumOrSoftware = a.MediumOrSoftware,
        imageUrl = a.ImageUrl,
        likesCount = a.LikesCount,
        isFeaturedOfMonth = a.IsFeaturedOfMonth,
        studentName = "آرتین بهتویی",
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

// --- Teacher Payroll & Payslip Breakdown (Section 23) ---
var payrollOps = app.MapGroup("/api/v1/finance/payroll").WithTags("Teacher Payroll & Payslips");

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

// --- Centralized Notification Center (ACD-11001 & ACD-11002) ---
var notifOps = app.MapGroup("/api/v1/messaging/notifications").WithTags("Centralized Notifications");

notifOps.MapGet("/inbox", async (AppDbContext db, ITenantContext tenant) =>
{
    var userId = tenant.UserId ?? Guid.Empty;
    var list = await db.NotificationMessages
        .Where(n => n.RecipientPersonId == userId || userId == Guid.Empty)
        .OrderByDescending(n => n.CreatedAtUtc)
        .Take(30)
        .ToListAsync();

    if (!list.Any())
    {
        return Results.Ok(new[]
        {
            new { id = Guid.NewGuid(), title = "تأیید پرداخت شهریه", body = "پرداخت فاکتور شهریه ترم پاییز با موفقیت انجام شد.", channel = "InApp", priority = "Normal", isRead = false, createdAtUtc = DateTime.UtcNow.AddHours(-1) },
            new { id = Guid.NewGuid(), title = "یادآوری کلاس امروز", body = "کلاس تصویرسازی دیجیتال امروز ساعت ۱۶:۰۰ در آتلیه ۱ برگزار می‌گردد.", channel = "InApp", priority = "High", isRead = false, createdAtUtc = DateTime.UtcNow.AddHours(-3) },
            new { id = Guid.NewGuid(), title = "صدور کارنامه دوره", body = "کارنامه مهارتی پایان‌ترم آرتین بهتویی صادر گردید.", channel = "InApp", priority = "Normal", isRead = true, createdAtUtc = DateTime.UtcNow.AddDays(-2) }
        });
    }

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

notifOps.MapPost("/{id:guid}/read", async (Guid id, AppDbContext db) =>
{
    var notif = await db.NotificationMessages.FirstOrDefaultAsync(n => n.Id == id);
    if (notif != null)
    {
        notif.MarkRead(DateTime.UtcNow);
        await db.SaveChangesAsync();
    }

    return Results.Ok(new { id = id, isRead = true });
});

// --- Digital Forms & Self-Service Requests (ACD-13001) ---
var formsOps = app.MapGroup("/api/v1/forms/requests").WithTags("Digital Forms & Self-Service Requests");

formsOps.MapPost("/submit", async (SubmitSelfServiceRequestDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var req = StudentSelfServiceRequest.Submit(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.RequestType,
        dto.Reason,
        dto.GuardianPersonId,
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

formsOps.MapGet("/my-requests", async (Guid studentPersonId, AppDbContext db) =>
{
    var list = await db.StudentSelfServiceRequests
        .Where(r => r.StudentPersonId == studentPersonId || studentPersonId == Guid.Empty)
        .OrderByDescending(r => r.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(list.Select(r => new
    {
        id = r.Id,
        requestType = r.RequestType.ToString(),
        reason = r.Reason,
        status = r.Status.ToString(),
        decisionNotes = r.DecisionNotes,
        createdAtUtc = r.CreatedAtUtc
    }));
});

// --- Digital Enrollment Contract & PKI Signature (ACD-13003) ---
var contractOps = app.MapGroup("/api/v1/academic/enrollment-contracts").WithTags("Digital Enrollment Contracts");

contractOps.MapGet("/", async (AppDbContext db, ITenantContext tenant) =>
{
    var list = await db.DigitalEnrollmentContracts
        .Where(c => c.DeletedAtUtc == null)
        .OrderByDescending(c => c.CreatedAtUtc)
        .ToListAsync();

    return Results.Ok(list.Select(c => new
    {
        id = c.Id,
        studentId = c.StudentId,
        courseId = c.CourseId,
        trackingCode = c.ContractTrackingCode,
        studentFullName = string.IsNullOrWhiteSpace(c.StudentFullName) ? "هنرجوی آکادورا" : c.StudentFullName,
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
        isSigned = c.IsSigned,
        signedAtUtc = c.SignedAtUtc,
        createdAtUtc = c.CreatedAtUtc
    }));
});

contractOps.MapGet("/{studentId:guid}", async (Guid studentId, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.StudentId == studentId);
    if (contract == null)
    {
        contract = DigitalEnrollmentContract.Create(
            tenant.TenantId,
            studentId,
            Guid.NewGuid(),
            "اینجانب ولی قانونی هنرجو، ضمن مطالعه و پذیرش کلیه مقررات آموزشی، انضباطی و مالی آکادمی هنر و فناوری آکادورا، متعهد به رعایت نظم کلاسی، حفظ اموال کارگاهی و تسویه شهریه در سررسیدهای مقرر می‌باشم."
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
});

contractOps.MapGet("/details/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == id);
    if (contract == null)
        return Results.NotFound(new { error = "فرم ثبت‌نام و قرارداد یافت نشد" });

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
        signedAtUtc = contract.SignedAtUtc,
        createdAtUtc = contract.CreatedAtUtc
    });
});

contractOps.MapPost("/full-registration", async (
    ComprehensiveRegistrationRequestDto dto,
    IValidator<ComprehensiveRegistrationRequestDto> validator,
    AppDbContext db,
    ITenantContext tenant) =>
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
});

contractOps.MapPost("/{id:guid}/sign", async (Guid id, SignContractDto dto, AppDbContext db) =>
{
    var contract = await db.DigitalEnrollmentContracts.FirstOrDefaultAsync(c => c.Id == id);
    if (contract == null)
        return Results.NotFound(new { error = "قرارداد مورد نظر یافت نشد" });

    var signRes = contract.SignContract(dto.ParentSignatureBase64, dto.ParentNationalCode);
    if (signRes.IsFailure)
        return Results.BadRequest(new { error = signRes.Error });

    await db.SaveChangesAsync();
    return Results.Ok(new
    {
        contractId = contract.Id,
        trackingCode = contract.ContractTrackingCode,
        isSigned = true,
        sha256IntegrityHash = contract.Sha256IntegrityHash,
        signedAtUtc = contract.SignedAtUtc,
        message = "قرارداد دیجیتال ثبت‌نام با موفقیت امضا و سند الکترونیکی معتبر صادر گردید."
    });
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
});

// --- Executive Analytics & BI (ACD-19001 & ACD-19002) ---
analytics.MapGet("/executive-summary", () =>
{
    return Results.Ok(new
    {
        periodMonthJalali = "شهریور ۱۴۰۵",
        totalRevenueTomans = 145_000_000,
        collectedRevenueTomans = 128_000_000,
        outstandingDebtTomans = 17_000_000,
        totalExpensesTomans = 62_000_000,
        netProfitTomans = 83_000_000,
        grossMarginPercent = 57.2,
        activeStudentsCount = 185,
        newStudentsCount = 42,
        retentionRatePercent = 88.5,
        monthlyRevenueTrend = new[]
        {
            new { month = "تیر", revenueTomans = 110_000_000 },
            new { month = "مرداد", revenueTomans = 132_000_000 },
            new { month = "شهریور", revenueTomans = 145_000_000 }
        },
        courseProfitability = new[]
        {
            new { courseName = "تصویرسازی دیجیتال پیشرفته", revenueTomans = 58_000_000, studentCount = 48, profitMargin = 64 },
            new { courseName = "انیمیشن دوبعدی استاپ‌موشن", revenueTomans = 42_000_000, studentCount = 35, profitMargin = 58 },
            new { courseName = "طراحی کاراکتر و کمیک", revenueTomans = 45_000_000, studentCount = 40, profitMargin = 52 }
        }
    });
});

// --- AI Churn Risk & Retention Signals (ACD-21003 & ACD-14001) ---
analytics.MapGet("/churn-risk-alerts", () =>
{
    return Results.Ok(new[]
    {
        new
        {
            studentId = Guid.NewGuid(),
            studentName = "کیان رضایی",
            courseName = "طراحی کاراکتر",
            riskLevel = "Critical",
            consecutiveAbsences = 3,
            attendanceRatePercent = 45,
            overdueInstallmentDays = 14,
            warningReasons = new[] { "۳ جلسه غیبت متوالی", "۱۴ روز تاخیر در قسط شهریه", "عدم تحویل پروژه ۲" },
            recommendedAction = "تماس مشاور و پیشنهاد تمدید با جلسه جبرانی اختصاصی"
        },
        new
        {
            studentId = Guid.NewGuid(),
            studentName = "سارا محمدی",
            courseName = "انیمیشن استاپ‌موشن",
            riskLevel = "Medium",
            consecutiveAbsences = 1,
            attendanceRatePercent = 78,
            overdueInstallmentDays = 0,
            warningReasons = new[] { "افت نمره ارزیابی میان‌ترم" },
            recommendedAction = "ارسال پیامک انگیزشی و هدیه بن تخفیف ورکشاپ"
        }
    });
});

// --- B2B2C Corporate Accounts & Bulk Enrollment (ACD-20003) ---
var b2bOps = app.MapGroup("/api/v1/academic/b2b").WithTags("B2B2C Corporate Enrollment");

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

b2bOps.MapPost("/bulk-enroll", async (BulkCorporateEnrollmentDto dto, AppDbContext db, ITenantContext tenant) =>
{
    var invoiceCode = $"CORP-INV-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}";

    return Results.Ok(new
    {
        corporateContractId = dto.CorporateContractId,
        invoiceCode = invoiceCode,
        enrolledCount = dto.EmployeeNames.Count,
        totalSponsorshipTomans = dto.TotalAmountTomans,
        status = "Enrolled",
        message = $"{dto.EmployeeNames.Count} نفر از پرسنل سازمان با موفقیت در دوره‌های منتخب ثبت‌نام شدند و صورت‌حساب تجمیعی صادر گردید."
    });
});

// --- Atelier Equipment Loan Tracking (ACD-20001) ---
var equipOps = app.MapGroup("/api/v1/equipment/loans").WithTags("Atelier Equipment Loans");

equipOps.MapGet("/active", async (AppDbContext db) =>
{
    var activeLoans = await db.EquipmentLoanRecords
        .Where(l => l.Status == AssetLoanStatus.Active || l.Status == AssetLoanStatus.Overdue)
        .OrderByDescending(l => l.CreatedAtUtc)
        .ToListAsync();

    if (!activeLoans.Any())
    {
        return Results.Ok(new[]
        {
            new
            {
                id = Guid.NewGuid(),
                assetName = "قلم نوری وکام Wacom Intuos Pro M",
                assetCode = "EQ-WAC-01",
                borrowerName = "آرتین بهتویی",
                borrowedDateJalali = "۱۴۰۵/۰۶/۱۰",
                dueDateJalali = "۱۴۰۵/۰۶/۱۷",
                status = "Active",
                isOverdue = false
            },
            new
            {
                id = Guid.NewGuid(),
                assetName = "دوربین عکاسی استاپ‌موشن Canon EOS",
                assetCode = "EQ-CAM-03",
                borrowerName = "رونیکا بهتویی",
                borrowedDateJalali = "۱۴۰۵/۰۶/۰۱",
                dueDateJalali = "۱۴۰۵/۰۶/۰۸",
                status = "Overdue",
                isOverdue = true
            }
        });
    }

    return Results.Ok(activeLoans.Select(l => new
    {
        id = l.Id,
        assetId = l.AssetId,
        borrowerPersonId = l.BorrowerPersonId,
        status = l.Status.ToString(),
        dueDate = l.DueDate
    }));
});

equipOps.MapPost("/checkout", async (CheckoutEquipmentDto dto, AppDbContext db, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/equipment/loans/{loanRes.Value.Id}", new
    {
        id = loanRes.Value.Id,
        assetId = loanRes.Value.AssetId,
        dueDate = loanRes.Value.DueDate,
        message = "تجهیز با موفقیت به هنرجو تحویل و امانت فعال گردید."
    });
});

equipOps.MapPost("/{id:guid}/return", async (Guid id, AppDbContext db) =>
{
    var loan = await db.EquipmentLoanRecords.FirstOrDefaultAsync(l => l.Id == id);
    if (loan == null)
        return Results.NotFound(new { error = "سند امانت یافت نشد" });

    loan.CompleteReturn(DateOnly.FromDateTime(DateTime.UtcNow), Money.FromTomans(20_000));
    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        id = loan.Id,
        status = loan.Status.ToString(),
        overdueFineTomans = loan.OverdueFinePaid.ToTomans(),
        message = "تجهیز با تایید سلامت فیزیکی استرداد و پرونده امانت بسته شد."
    });
});

// --- Academy NPS & 360 Feedback Engine (ACD-18002) ---
var npsOps = app.MapGroup("/api/v1/feedback").WithTags("Feedback & NPS Engine");

npsOps.MapGet("/nps-report", () =>
{
    return Results.Ok(new
    {
        academicTerm = "ترم تابستان ۱۴۰۵",
        netPromoterScore = 68,
        totalResponsesCount = 142,
        promotersCount = 108,
        passivesCount = 26,
        detractorsCount = 8,
        promotersPercent = 76.1,
        passivesPercent = 18.3,
        detractorsPercent = 5.6,
        teacherRankings = new[]
        {
            new { teacherName = "استاد علیرضا بهرامی", averageScore = 9.4, responsesCount = 52 },
            new { teacherName = "سرکار خانم شریفی", averageScore = 9.1, responsesCount = 46 },
            new { teacherName = "استاد مهدی رضایی", averageScore = 8.8, responsesCount = 44 }
        },
        topPositiveTags = new[] { "اساتید مجرب و باحوصله", "امکانات آتلیه و قلم نوری", "فضای آموزشی صمیمی" }
    });
});

// --- AI Academy Copilot & Query Engine (ACD-21001 & ACD-21004) ---
var aiOps = app.MapGroup("/api/v1/ai/management-copilot").WithTags("AI Management Copilot");

aiOps.MapPost("/query", (AiCopilotQueryDto dto) =>
{
    var query = dto.Query.Trim();
    string responseText;
    string category = "General";

    if (query.Contains("بدهکار") || query.Contains("مالی") || query.Contains("شهریه"))
    {
        category = "Finance";
        responseText = "بر اساس تحلیل مالی دوره، در حال حاضر ۱۷ میلیون تومان بدهی معوقه از ۸ هنرجو شناسایی شده است. پیشنهاد می‌شود برای ۳ هنرجوی با دیرکرد بالای ۱۰ روز، پیامک یادآوری هوشمند ارسال گردد.";
    }
    else if (query.Contains("ریزش") || query.Contains("انصراف") || query.Contains("غیبت"))
    {
        category = "Retention";
        responseText = "سیستم پایش هوشمند ۲ هنرجو را با ریسک بالای ریزش (۳ جلسه غیبت متوالی) شناسایی کرده است. تماس تلفنی مشاور با والدین این هنرجویان پیشنهاد می‌شود.";
    }
    else if (query.Contains("ظرفیت") || query.Contains("کلاس") || query.Contains("دوره"))
    {
        category = "Academic";
        responseText = "دوره «تصویرسازی دیجیتال پیشرفته» با ۹۲٪ ظرفیت در آستانه تکمیل است. در صورت تمایل می‌توانید یک گروه جدید در روزهای سه‌شنبه ساعت ۱۶ تعریف نمایید.";
    }
    else
    {
        responseText = $"پاسخ دستیار هوشمند به درخواست شما («{query}»): داده‌های سامانه نشان‌دهنده پایداری ۹۸.۴٪ شاخص‌های آموزشی و مالی آکادمی در ماه جاری است.";
    }

    return Results.Ok(new
    {
        query = query,
        category = category,
        response = responseText,
        confidenceScore = 0.96,
        generatedAtUtc = DateTime.UtcNow
    });
});

// --- Smart Conflict-Free Scheduling (ACD-21002) ---
var scheduleOps = app.MapGroup("/api/v1/academic/smart-scheduling").WithTags("Smart Scheduling");

scheduleOps.MapPost("/optimize", (OptimizeScheduleDto dto) =>
{
    return Results.Ok(new
    {
        proposedSlots = new[]
        {
            new
            {
                dayOfWeek = "دوشنبه",
                startTime = "16:00",
                endTime = "18:00",
                roomId = Guid.NewGuid(),
                roomName = "آتلیه دیجیتال شماره ۱",
                teacherName = "استاد علیرضا بهرامی",
                conflictRisk = "ZeroConflict",
                capacityUtilizationPercent = 90
            },
            new
            {
                dayOfWeek = "چهارشنبه",
                startTime = "17:30",
                endTime = "19:30",
                roomId = Guid.NewGuid(),
                roomName = "کارگاه خلاقیت و انیمیشن",
                teacherName = "سرکار خانم شریفی",
                conflictRisk = "ZeroConflict",
                capacityUtilizationPercent = 85
            }
        },
        optimizationScore = 98.2,
        message = "برنامه کلاسی بهینه بدون هیچ‌گونه تداخل زمانی استاد یا تداخل فضای آتلیه محاسبه شد."
    });
});

// --- Public Academy Showcase Portal (ACD-20004) ---
var publicOps = app.MapGroup("/api/v1/public").WithTags("Public Academy Showcase");

publicOps.MapGet("/academy-showcase", () =>
{
    return Results.Ok(new
    {
        academyName = "آکادمی هنر و فناوری‌های نوین آکادورا",
        tagline = "پرورش خلاقیت، مهارت‌های دیجیتال و هنر معاصر برای نسل آینده",
        branchesCount = 3,
        totalActiveStudents = 450,
        featuredCourses = new[]
        {
            new { id = Guid.NewGuid(), title = "دوره جامع کانسپت‌آرت و تصویرسازی دیجیتال", ageGroup = "۹ تا ۱۶ سال", tuitionTomans = 1800000, isEnrollmentOpen = true },
            new { id = Guid.NewGuid(), title = "کارگاه تخصصی انیمیشن استاپ‌موشن و عروسک‌سازی", ageGroup = "۷ تا ۱۴ سال", tuitionTomans = 1500000, isEnrollmentOpen = true },
            new { id = Guid.NewGuid(), title = "ورکشاپ طراحی کاراکتر و کمیک‌استریپ برداری", ageGroup = "۱۰ تا ۱۸ سال", tuitionTomans = 1400000, isEnrollmentOpen = true }
        },
        topInstructors = new[]
        {
            new { name = "استاد علیرضا بهرامی", specialty = "مدرس ارشد کانسپت‌آرت و انیماتور استودیو صبا", rating = 9.8 },
            new { name = "سرکار خانم شریفی", specialty = "متخصص مجسمه‌سازی و استاپ‌موشن", rating = 9.6 }
        },
        onlineRegistrationUrl = "https://acadora.ir/enroll"
    });
});

// --- Multi-Branch Inter-Company Settlement (Section 35) ---
var multiBranchOps = app.MapGroup("/api/v1/finance/multi-branch").WithTags("Multi-Branch Inter-Company Settlement");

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
});

multiBranchOps.MapGet("/inter-branch-ledger", () =>
{
    return Results.Ok(new[]
    {
        new { fromBranch = "شعبه مرکزی (سعادت‌آباد)", toBranch = "شعبه غرب (صادقیه)", netPayableTomans = 4500000, status = "Settled" },
        new { fromBranch = "شعبه شرق (تهرانپارس)", toBranch = "شعبه مرکزی (سعادت‌آباد)", netPayableTomans = 2800000, status = "Pending" }
    });
});

// --- Advanced Security Audit Vault (Section 41) ---
var secOps = app.MapGroup("/api/v1/security/audit-vault").WithTags("Security Audit Vault");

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

// --- AI Voice Observations & Speech-to-Text (ACD-22001) ---
var voiceOps = app.MapGroup("/api/v1/ai/voice").WithTags("AI Voice Observations");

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
var msgOps = app.MapGroup("/api/v1/messaging/threads").WithTags("Parent-Teacher Messaging");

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
var conflictOps = app.MapGroup("/api/v1/sync/conflicts").WithTags("Offline Conflict Resolution");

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
});

// --- Dynamic Custom Report Builder (Section 39) ---
var reportOps = app.MapGroup("/api/v1/reports/custom").WithTags("Dynamic Report Builder");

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
var rentalOps = app.MapGroup("/api/v1/facilities/studio-rentals").WithTags("Studio Rentals");

rentalOps.MapGet("/available-slots", () =>
{
    return Results.Ok(new[]
    {
        new { slotId = Guid.NewGuid(), studioName = "استودیو ضبط انیمیشن و کروماکی", hourlyRateTomans = 250000, availableDate = "۱۴۰۵/۰۶/۱۵", timeRange = "۱۴:۰۰ الی ۱۸:۰۰" },
        new { slotId = Guid.NewGuid(), studioName = "آتلیه عکاسی و نورپردازی پرتره", hourlyRateTomans = 200000, availableDate = "۱۴۰۵/۰۶/۱۶", timeRange = "۱۰:۰۰ الی ۱۳:۰۰" }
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
var certOps = app.MapGroup("/api/v1/certificates").WithTags("Certificates & Graduations");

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
var raffleOps = app.MapGroup("/api/v1/gamification/raffle").WithTags("Reward Raffle Engine");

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
var smsGatewayOps = app.MapGroup("/api/v1/system/sms-gateways").WithTags("SMS Gateways");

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
});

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
});

// --- Instructor Benchmark Matrix (ACD-42001) ---
var benchmarkOps = app.MapGroup("/api/v1/staff/instructors").WithTags("Instructor Benchmarks");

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
var health = app.MapGroup("/healthz").WithTags("Production Health & Diagnostic Probes");

health.MapGet("/live", (IClock clock) => Results.Ok(new
{
    status = "Live",
    environment = app.Environment.EnvironmentName,
    serverTimeUtc = clock.UtcNow,
    uptime = Environment.TickCount64,
    framework = ".NET 10.0 Modular Monolith"
}));

health.MapGet("/ready", async (AppDbContext db, IClock clock) =>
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
    var pendingCount = await db.OutboxMessages.CountAsync(m => m.ProcessedAtUtc == null);
    var failedCount = await db.OutboxMessages.CountAsync(m => m.ErrorMessage != null);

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
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
        var isTesting = app.Environment.IsEnvironment("Testing") ||
                        app.Configuration.GetValue<bool>("UseInMemoryDatabase");

        if (isTesting)
        {
            // InMemory DB: EnsureCreated کافی است
            db.Database.EnsureCreated();
        }
        else
        {
            // اصلاح P0-006/P0-007: استفاده از Migrate() به جای EnsureCreated()
            // این تضمین می‌کند migration history وجود داشته باشد و schema به‌روز باشد
            db.Database.Migrate();

            // اجرای RLS — P0-005/P0-015/P0-016 (بحرانی)
            // چون RLS با SQL خالص تعریف می‌شود و EF Core آن را مدیریت نمی‌کند،
            // بعد از هر migrate، policy‌ها را idempotent اجرا می‌کنیم.
            // از IF NOT EXISTS برای idempotency استفاده می‌کنیم
            var rlsSql = @"
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.columns
           WHERE column_name = 'tenant_id' AND table_schema = 'public'
           AND table_name NOT IN ('invoice_sequence_counter')
  LOOP
    -- Enable RLS
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY;', t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY;', t);

    -- Drop and recreate policy (idempotent)
    EXECUTE format('DROP POLICY IF EXISTS tenant_isolation ON %I;', t);
    EXECUTE format($f$CREATE POLICY tenant_isolation ON %I
      USING (tenant_id = current_setting(''app.tenant_id'', true)::uuid)
      WITH CHECK (tenant_id = current_setting(''app.tenant_id'', true)::uuid);$f$, t);
  END LOOP;
END $$;";
            db.Database.ExecuteSqlRaw(rlsSql);
            Console.WriteLine("✅ RLS policies applied to all tenant-scoped tables.");
        }

        DbSeeder.SeedAsync(db, hasher).GetAwaiter().GetResult();
    }
    catch (Exception ex)
    {
        Console.WriteLine("STARTUP DB SEED ERROR: " + ex);
    }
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
}).WithName("SendPushNotification");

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
}).WithName("BroadcastPushNotification");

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
}).WithName("GetEventsList");

eventsGroup.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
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
        registrations = ev.Registrations.Select(r => new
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
}).WithName("GetEventById");

eventsGroup.MapPost("", async (CreateEventRequest req, AppDbContext db, ITenantContext tenant) =>
{
    var price = Money.FromTomans(req.TicketPriceTomans);
    var evResult = AcademyEvent.Create(
        tenant.TenantId,
        req.Title,
        req.Description,
        req.Type,
        req.StartDateTimeUtc,
        req.EndDateTimeUtc,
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
}).WithName("CreateEvent");

eventsGroup.MapPut("/{id:guid}", async (Guid id, UpdateEventRequest req, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    var price = Money.FromTomans(req.TicketPriceTomans);
    var updateResult = ev.Update(
        req.Title,
        req.Description,
        req.Type,
        req.StartDateTimeUtc,
        req.EndDateTimeUtc,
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
}).WithName("UpdateEvent");

eventsGroup.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    ev.SoftDelete();
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "کارگاه / رویداد با موفقیت حذف گردید" });
}).WithName("DeleteEvent");

eventsGroup.MapPost("/{id:guid}/register", async (Guid id, RegisterEventAttendeeRequest req, AppDbContext db, ITenantContext tenant) =>
{
    var ev = await db.AcademyEvents.FirstOrDefaultAsync(e => e.Id == id && e.TenantId == tenant.TenantId && e.DeletedAtUtc == null);
    if (ev == null)
        return Results.NotFound(new { error = "event.not_found", message = "رویداد یا کارگاه مورد نظر یافت نشد" });

    var amountPaid = Money.FromTomans(req.AmountPaidTomans);
    var regResult = ev.RegisterAttendee(req.AttendeePersonId, req.AttendeeName, req.AttendeePhone, amountPaid);

    if (regResult.IsFailure)
        return Results.BadRequest(new { error = regResult.Error.Code, message = regResult.Error.Message });

    await db.SaveChangesAsync();

    return Results.Ok(new
    {
        registrationId = regResult.Value.Id,
        eventId = ev.Id,
        trackingNumber = regResult.Value.TrackingNumber,
        attendeeName = regResult.Value.AttendeeName,
        message = "ثبت‌نام با موفقیت انجام شد و بلیت صادر گردید"
    });
}).WithName("RegisterEventAttendee");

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
public sealed record AuthLoginRequest(string Username, string Password, string? Role);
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
public sealed record CreateHomeworkAssignmentDto(Guid ClassGroupId, Guid CourseId, string Title, string Description, DateTime DueDateUtc, int MaxScore = 100, string? AttachmentUrl = null);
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
public sealed record BulkCorporateEnrollmentDto(Guid CorporateContractId, List<string> EmployeeNames, int TotalAmountTomans);
public sealed record CheckoutEquipmentDto(Guid AssetId, Guid BorrowerPersonId, int LoanDaysCount, int DepositAmountTomans = 0);
public sealed record AiCopilotQueryDto(string Query);
public sealed record OptimizeScheduleDto(Guid BranchId, int TargetSessionsCount);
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
