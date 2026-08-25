using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using Acadora.Api.Middleware;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Core.Validation;
using Acadora.SharedKernel;
using FluentValidation;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

// Add services
builder.Services.AddOpenApi();

// Core Services & Context
builder.Services.AddSingleton<IClock, SystemClock>();
builder.Services.AddSingleton<IPasswordHasher, PasswordHasher>();
builder.Services.AddScoped<TenantContext>();
builder.Services.AddScoped<ITenantContext>(sp => sp.GetRequiredService<TenantContext>());

// FluentValidation
builder.Services.AddValidatorsFromAssemblyContaining<CreateTenantValidator>();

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

// 0. Health & System Info
app.MapGet("/health", () => Results.Ok(new
{
    status = "Healthy",
    service = "Acadora Backend API",
    version = "1.0.0",
    timeUtc = DateTime.UtcNow,
    jalaliDate = JalaliDate.FromDateTimeUtc(DateTime.UtcNow).ToString()
})).WithName("HealthCheck");

// 1. Auth Endpoints
var auth = app.MapGroup("/api/v1/auth");

auth.MapPost("/login", (AuthLoginRequest req, IPasswordHasher hasher) =>
{
    // Demo / test token generation with roles, permissions and branch scopes
    var demoTenantId = Guid.Parse("11111111-1111-1111-1111-111111111111");
    var demoUserId = Guid.Parse("22222222-2222-2222-2222-222222222222");

    var role = req.Role ?? "AcademyOwner";
    var permissions = role == "AcademyOwner"
        ? AppPermissions.All.ToList()
        : new List<string> { AppPermissions.AttendanceMark, AppPermissions.AttendanceFinalize, AppPermissions.ClassesRead };

    var claims = new List<Claim>
    {
        new("sub", demoUserId.ToString()),
        new("uid", demoUserId.ToString()),
        new("tid", demoTenantId.ToString()),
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
        tenantId = demoTenantId,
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
var tenants = app.MapGroup("/api/v1/admin/tenants");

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

tenants.MapPut("/current", (UpdateTenantProfileDto req, IValidator<CreateTenantDto> validator, ITenantContext tenant) =>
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
        message = "تنظیمات آموزشگاه با موفقیت ذخیره شد",
        settings = settings
    });
});

tenants.MapPost("/current/status", (ChangeTenantStatusRequest req, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        message = "وضعیت آموزشگاه تغییر یافت",
        tenantId = tenant.TenantId,
        status = req.Status.ToString()
    });
});

// 3. Branch Management Endpoints (ACD-0002)
var branches = app.MapGroup("/api/v1/admin/branches");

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
var rooms = app.MapGroup("/api/v1/admin/branches/{branchId:guid}/rooms");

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
var roles = app.MapGroup("/api/v1/admin/roles");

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
var users = app.MapGroup("/api/v1/admin/users");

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
var audit = app.MapGroup("/api/v1/admin/audit-logs");

audit.MapGet("/", (ITenantContext tenant) =>
{
    var sampleAudit = new[]
    {
        new { id = Guid.NewGuid(), action = "RoleAssigned", entityName = "AppUser", actorUsername = "admin", occurredAtUtc = DateTime.UtcNow.AddMinutes(-10), reason = "اعطای نقش مدیر شعبه" },
        new { id = Guid.NewGuid(), action = "StatusChanged", entityName = "Branch", actorUsername = "admin", occurredAtUtc = DateTime.UtcNow.AddHours(-1), reason = "فعال‌سازی شعبه جدید تجریش" }
    };
    return Results.Ok(sampleAudit);
});

app.Run();

// DTO records
public sealed record AuthLoginRequest(string Username, string Password, string? Role);
public sealed record ChangeTenantStatusRequest(TenantStatus Status);
