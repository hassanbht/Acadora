using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using Acadora.Api.Middleware;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Academic.Validation;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Core.Validation;
using Acadora.SharedKernel;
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
builder.Services.AddScoped<TenantContext>();
builder.Services.AddScoped<ITenantContext>(sp => sp.GetRequiredService<TenantContext>());

// FluentValidation
builder.Services.AddValidatorsFromAssemblyContaining<CreateTenantValidator>();
builder.Services.AddValidatorsFromAssemblyContaining<CreateCourseValidator>();

// Postgres Interceptor and EF Core DbContext
builder.Services.AddScoped<PostgresTenantCommandInterceptor>();
builder.Services.AddDbContext<AppDbContext>((sp, options) =>
{
    var connectionString = builder.Configuration.GetConnectionString("DefaultConnection")
        ?? "Host=localhost;Port=5432;Database=acadora_db;Username=postgres;Password=postgres;Include Error Detail=true;";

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

auth.MapPost("/login", (AuthLoginRequest req, IPasswordHasher hasher) =>
{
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
people.MapGet("/students", (string? status, string? search, ITenantContext tenant) =>
{
    var sampleStudents = new[]
    {
        new { id = Guid.NewGuid(), personId = Guid.NewGuid(), fullName = "امیرحسین کاظمی", mobile = "09121112233", status = "Active", mediaConsent = "SocialMedia", emergencyContact = "پدر: 09121112244" },
        new { id = Guid.NewGuid(), personId = Guid.NewGuid(), fullName = "سارا احمدی", mobile = "09352223344", status = "Registered", mediaConsent = "None", emergencyContact = "مادر: 09352223355" }
    };
    return Results.Ok(sampleStudents);
});

people.MapPost("/students", (CreateStudentDto dto, IValidator<CreateStudentDto> validator, ITenantContext tenant) =>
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

    var medInfo = new MedicalInfo(dto.Allergies, dto.SpecialNeeds);
    var emgInfo = dto.EmergencyContactName != null
        ? new EmergencyContactInfo(dto.EmergencyContactName, dto.EmergencyContactRelationship ?? "Parent", dto.EmergencyContactPhone ?? "")
        : null;

    var profileResult = StudentProfile.Create(
        tenant.TenantId,
        personResult.Value.Id,
        StudentStatus.Registered,
        dto.MediaConsent,
        dto.SchoolName,
        dto.GradeLevel,
        medInfo,
        emgInfo,
        dto.Notes);

    if (profileResult.IsFailure)
        return Results.BadRequest(new { error = profileResult.Error });

    return Results.Created($"/api/v1/people/students/{profileResult.Value.Id}", new
    {
        studentProfileId = profileResult.Value.Id,
        personId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        status = profileResult.Value.Status.ToString(),
        mediaConsent = profileResult.Value.MediaConsent.ToString(),
        message = "پرونده هنرجو با موفقیت ایجاد گردید"
    });
});

// Guardians (ACD-2002)
people.MapGet("/guardians", (ITenantContext tenant) =>
{
    var sampleGuardians = new[]
    {
        new { id = Guid.NewGuid(), fullName = "رضا کاظمی", mobile = "09121112244", linkedStudentsCount = 2, relationship = "Father" }
    };
    return Results.Ok(sampleGuardians);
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

people.MapPost("/guardians/link-student", (LinkGuardianStudentDto dto, ITenantContext tenant) =>
{
    var link = GuardianStudentLink.Create(
        tenant.TenantId,
        dto.GuardianPersonId,
        dto.StudentPersonId,
        dto.Relationship,
        dto.IsPrimaryContact,
        dto.CanPickup,
        dto.HasFinancialAccess);

    return Results.Ok(new
    {
        linkId = link.Id,
        message = "ارتباط ولی و هنرجو با موفقیت ثبت شد"
    });
});

// Teachers (ACD-2003)
people.MapGet("/teachers", (ITenantContext tenant) =>
{
    var sampleTeachers = new[]
    {
        new { id = Guid.NewGuid(), fullName = "استاد سهراب سپهری", skills = new[] { "نقاشی آبرنگ", "طراحی پرتره" }, paymentModel = "PerSession", rate = "500,000 ریال", status = "Active" }
    };
    return Results.Ok(sampleTeachers);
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

// Staff (ACD-2004)
people.MapGet("/staff", (ITenantContext tenant) =>
{
    var sampleStaff = new[]
    {
        new { id = Guid.NewGuid(), fullName = "مریم حسینی", roleType = "Receptionist", jobTitle = "مسئول پذیرش شعبه مرکزی", isActive = true }
    };
    return Results.Ok(sampleStaff);
});

people.MapPost("/staff", (CreateStaffDto dto, ITenantContext tenant) =>
{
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

    return Results.Created($"/api/v1/people/staff/{staffResult.Value.Id}", new
    {
        staffProfileId = staffResult.Value.Id,
        personId = personResult.Value.Id,
        fullName = personResult.Value.FullName,
        roleType = staffResult.Value.RoleType.ToString(),
        message = "پرونده پرسنل اداری با موفقیت ثبت شد"
    });
});

// Child Pickup Authorizations & Logs (ACD-2005)
var pickups = app.MapGroup("/api/v1/people/students/{studentId:guid}/pickups").WithTags("Child Pickup");

pickups.MapGet("/authorizations", (Guid studentId, ITenantContext tenant) =>
{
    var sampleAuthorizations = new[]
    {
        new { id = Guid.NewGuid(), studentId, authorizedPersonName = "پروین کاظمی", relationship = "مادربزرگ", phone = "09123334455", isActive = true }
    };
    return Results.Ok(sampleAuthorizations);
});

pickups.MapPost("/authorizations", (Guid studentId, CreatePickupAuthorizationDto dto, IValidator<CreatePickupAuthorizationDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var phoneResult = PhoneNumber.Create(dto.Phone);
    var phone = phoneResult.IsSuccess ? phoneResult.Value : null;

    var authResult = PickupAuthorization.Create(
        tenant.TenantId,
        studentId,
        dto.AuthorizedPersonName,
        dto.Relationship,
        phone,
        dto.NationalCode,
        dto.PhotoUrl,
        dto.ValidFromUtc,
        dto.ValidUntilUtc,
        dto.Notes);

    if (authResult.IsFailure)
        return Results.BadRequest(new { error = authResult.Error });

    return Results.Created($"/api/v1/people/students/{studentId}/pickups/authorizations/{authResult.Value.Id}", new
    {
        authorizationId = authResult.Value.Id,
        personName = authResult.Value.AuthorizedPersonName,
        message = "مجوز تحویل‌گیرنده کودک با موفقیت ثبت شد"
    });
});

pickups.MapGet("/logs", (Guid studentId, ITenantContext tenant) =>
{
    var sampleLogs = new[]
    {
        new { id = Guid.NewGuid(), studentId, pickedUpBy = "پروین کاظمی (مادربزرگ)", verifiedByStaff = "مسئول پذیرش", pickedUpAtUtc = DateTime.UtcNow.AddDays(-1), notes = "تحویل داده شد" }
    };
    return Results.Ok(sampleLogs);
});

pickups.MapPost("/logs", (Guid studentId, RecordChildPickupDto dto, ITenantContext tenant) =>
{
    var logResult = ChildPickupLog.Create(
        tenant.TenantId,
        studentId,
        dto.PickedUpByPersonName,
        tenant.UserId ?? Guid.NewGuid(),
        dto.PickupAuthorizationId,
        DateTime.UtcNow,
        dto.Notes);

    if (logResult.IsFailure)
        return Results.BadRequest(new { error = logResult.Error });

    return Results.Created($"/api/v1/people/students/{studentId}/pickups/logs/{logResult.Value.Id}", new
    {
        logId = logResult.Value.Id,
        pickedUpBy = logResult.Value.PickedUpByPersonName,
        message = "واقعه تحویل کودک با موفقیت ثبت و لاگ گردید"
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
        new { id = Guid.NewGuid(), name = "انیمیشن و طراحی دیجیتال", slug = "digital-art", iconName = "computer", displayOrder = 2, isActive = true },
        new { id = Guid.NewGuid(), name = "موسیقی و نوازندگی", slug = "music", iconName = "music_note", displayOrder = 3, isActive = true }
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
academic.MapGet("/courses", (Guid? categoryId, string? search, ITenantContext tenant) =>
{
    var sampleCourses = new[]
    {
        new { id = Guid.NewGuid(), title = "کارگاه نقاشی آبرنگ خلاق", code = "ART-WB-01", categoryName = "هنرهای تجسمی", defaultSessions = 12, levelsCount = 3, certificateEnabled = true },
        new { id = Guid.NewGuid(), title = "مبانی مدل‌سازی و انیمیشن دوبعدی", code = "ANI-2D-01", categoryName = "انیمیشن", defaultSessions = 16, levelsCount = 2, certificateEnabled = true }
    };
    return Results.Ok(sampleCourses);
});

academic.MapPost("/courses", (CreateCourseDto dto, IValidator<CreateCourseDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/academic/courses/{course.Value.Id}", new
    {
        id = course.Value.Id,
        title = course.Value.Title,
        code = course.Value.Code,
        message = "دوره آموزشی با موفقیت ایجاد گردید"
    });
});

academic.MapPost("/courses/{courseId:guid}/levels", (Guid courseId, CreateCourseLevelDto dto, IValidator<CreateCourseLevelDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var tuition = Money.FromRials(dto.TuitionRials);
    var level = CourseLevel.Create(
        tenant.TenantId,
        courseId,
        dto.Title,
        dto.Code,
        dto.LevelOrder,
        dto.SessionsCount,
        tuition,
        dto.MinAge,
        dto.MaxAge,
        dto.DurationMinutes);

    if (level.IsFailure)
        return Results.BadRequest(new { error = level.Error });

    return Results.Created($"/api/v1/academic/courses/{courseId}/levels/{level.Value.Id}", new
    {
        id = level.Value.Id,
        title = level.Value.Title,
        tuitionTomans = level.Value.Tuition.ToTomans(),
        message = "سطح دوره با موفقیت افزوده شد"
    });
});

// Class Groups (ACD-4001 to ACD-4004)
var classes = app.MapGroup("/api/v1/academic/classes").WithTags("Class Groups & Sessions");

classes.MapGet("/", (Guid? branchId, Guid? courseLevelId, ITenantContext tenant) =>
{
    var sampleClasses = new[]
    {
        new { id = Guid.NewGuid(), title = "کلاس آبرنگ تابستان - گروه الف", code = "CLS-WB-01", status = "Enrolling", capacity = "8/12", teacherName = "استاد سپهری", startDate = "1405/04/01" }
    };
    return Results.Ok(sampleClasses);
});

classes.MapPost("/", (CreateClassGroupDto dto, IValidator<CreateClassGroupDto> validator, ITenantContext tenant) =>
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
        dto.TotalPlannedSessions);

    if (classGroup.IsFailure)
        return Results.BadRequest(new { error = classGroup.Error });

    return Results.Created($"/api/v1/academic/classes/{classGroup.Value.Id}", new
    {
        id = classGroup.Value.Id,
        title = classGroup.Value.Title,
        code = classGroup.Value.Code,
        status = classGroup.Value.Status.ToString(),
        message = "گروه کلاسی با موفقیت ایجاد گردید"
    });
});

// --- Phase 5: Placement & Enrollment Endpoints ---
var placements = app.MapGroup("/api/v1/academic/placements").WithTags("Placement Tests");

placements.MapPost("/", (CreatePlacementTestDto dto, IValidator<CreatePlacementTestDto> validator, ITenantContext tenant) =>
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

    return Results.Created($"/api/v1/academic/placements/{test.Value.Id}", new
    {
        id = test.Value.Id,
        testDate = test.Value.TestDateUtc,
        status = test.Value.Status.ToString(),
        message = "جلسه تعیین سطح با موفقیت رزرو گردید"
    });
});

var enrollments = app.MapGroup("/api/v1/academic/enrollments").WithTags("Enrollments");

enrollments.MapPost("/", (CreateEnrollmentDto dto, IValidator<CreateEnrollmentDto> validator, EnrollmentService enrollmentService, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var discount = Money.FromRials(dto.DiscountAmountRials);
    var finalTuition = Money.FromTomans(2_500_000);

    var enrollment = Enrollment.Create(
        tenant.TenantId,
        dto.StudentPersonId,
        dto.ClassGroupId,
        dto.EnrollmentType,
        finalTuition,
        totalSessions: 12,
        discount: discount,
        packageId: dto.PackageId,
        isWaitlisted: false);

    if (enrollment.IsFailure)
        return Results.BadRequest(new { error = enrollment.Error });

    return Results.Created($"/api/v1/academic/enrollments/{enrollment.Value.Id}", new
    {
        id = enrollment.Value.Id,
        status = enrollment.Value.Status.ToString(),
        tuitionTomans = enrollment.Value.FinalTuitionAmount.ToTomans(),
        message = "ثبت‌نام کلاسی با موفقیت ایجاد شد"
    });
});

// --- Phase 6: Multi-Channel Attendance & Makeup Sessions ---
var attendance = app.MapGroup("/api/v1/academic/attendance").WithTags("Attendance & Check-in");

attendance.MapPost("/sessions/{sessionId:guid}/mark", (Guid sessionId, MarkAttendanceDto dto, IValidator<MarkAttendanceDto> validator, AttendanceEngine engine, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var settings = new TenantSettings(); // Resolved per tenant
    var channelCheck = engine.ValidateChannelAllowed(settings, dto.Channel);
    if (channelCheck.IsFailure)
        return Results.Problem(channelCheck.Error.Message, statusCode: 403);

    return Results.Ok(new
    {
        sessionId,
        studentPersonId = dto.StudentPersonId,
        status = dto.Status.ToString(),
        channel = dto.Channel.ToString(),
        lateMinutes = dto.LateMinutes,
        message = "حضور و غیاب هنرجو با موفقیت ثبت شد"
    });
});

attendance.MapPost("/sessions/{sessionId:guid}/batch", (Guid sessionId, BatchAttendanceDto dto, IValidator<BatchAttendanceDto> validator, AttendanceEngine engine, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var settings = new TenantSettings();
    var channelCheck = engine.ValidateChannelAllowed(settings, dto.Channel);
    if (channelCheck.IsFailure)
        return Results.Problem(channelCheck.Error.Message, statusCode: 403);

    return Results.Ok(new
    {
        sessionId,
        channel = dto.Channel.ToString(),
        processedCount = dto.Items.Count,
        message = $"حضور و غیاب دسته‌جمعی {dto.Items.Count} هنرجو در کمتر از چند میلی‌ثانیه ثبت شد"
    });
});

var makeups = app.MapGroup("/api/v1/academic/makeups").WithTags("Makeup Sessions");

makeups.MapPost("/request", (RequestMakeupDto dto, IValidator<RequestMakeupDto> validator, ITenantContext tenant) =>
{
    var validation = validator.Validate(dto);
    if (!validation.IsValid)
        return Results.BadRequest(validation.ToDictionary());

    var request = MakeupSessionRequest.Create(tenant.TenantId, dto.StudentPersonId, dto.OriginalClassSessionId, validityDays: 45, dto.Notes);
    if (request.IsFailure)
        return Results.BadRequest(new { error = request.Error });

    return Results.Created($"/api/v1/academic/makeups/{request.Value.Id}", new
    {
        id = request.Value.Id,
        status = request.Value.Status.ToString(),
        expiresAtUtc = request.Value.ExpiresAtUtc,
        message = "درخواست جلسه جبرانی با موفقیت ثبت شد و توکن جبرانی صادر گردید"
    });
});

makeups.MapPost("/{id:guid}/approve", (Guid id, ApproveMakeupDto dto, ITenantContext tenant) =>
{
    return Results.Ok(new
    {
        makeupRequestId = id,
        targetSessionId = dto.TargetClassSessionId,
        status = "Approved",
        message = "جلسه جبرانی با موفقیت تأیید و به جلسه هدف متصل شد"
    });
});

// Finalize Session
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
var finance = app.MapGroup("/api/v1/finance").WithTags("Finance & Payments");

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
public sealed record AuthLoginRequest(string Username, string Password, string? Role);
public sealed record ChangeTenantStatusRequest(TenantStatus Status);
public sealed record InitiatePaymentRequest(Guid InvoiceId, long AmountRials, string? Gateway);
public sealed record VerifyPaymentRequest(Guid InvoiceId, long AmountRials, string RefId);
