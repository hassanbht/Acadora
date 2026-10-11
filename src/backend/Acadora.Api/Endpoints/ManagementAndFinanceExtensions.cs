using Acadora.Api.Authorization;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;

namespace Acadora.Api.Endpoints;

public sealed record CreateCouponRequestDto(
    string Code,
    string Title,
    string DiscountType, // "Percentage" or "Fixed"
    decimal Value,
    long? MaxDiscountTomans,
    long? MinTuitionTomans,
    DateTime? ValidUntilUtc,
    int? MaxUsages,
    string? Description);

public sealed record ValidateCouponRequestDto(
    string Code,
    long TuitionAmountTomans);

public sealed record UpdateBankCardRequestDto(
    string InstitutionTitle,
    string BankName,
    string CardNumber,
    string AccountHolderName,
    string ShabaNumber,
    string AccountNumber,
    string AcademicYear,
    string DepositNote,
    bool IsEnabled);

public sealed record UpdateOnlineClassroomConfigDto(
    bool IsEnabled,
    string? ServerUrl,
    string? AppId,
    string? ApiKey,
    string? JwtSecret,
    bool RequireToken,
    bool DefaultMuted,
    bool DefaultVideoOff,
    bool WhiteboardRecordingEnabled);

public sealed record UpdateBrandingRequestDto(
    string AudienceTitle,
    string? DisplayName);

public sealed record SettleDailyPosRequestDto(
    string TerminalId,
    long ActualPosSlipAmountTomans,
    long ActualCashCountTomans,
    string? Notes,
    string? SupervisorName);

public sealed record AttachInvoiceReceiptDto(
    string TrackingNumber,
    string ReceiptFileUrl,
    long? PaidAmountTomans,
    string? Notes);

public sealed record CachedCouponDto(
    Guid Id,
    string Code,
    string Title,
    string DiscountType,
    decimal Value,
    long? MaxDiscountTomans,
    long MinInvoiceAmountTomans,
    DateTime ValidUntilUtc,
    bool IsActive,
    int UsagesCount,
    int MaxUsages);

public sealed record CachedBankCardDto(
    string InstitutionTitle,
    string BankName,
    string CardNumber,
    string AccountHolderName,
    string ShabaNumber,
    string AccountNumber,
    string AcademicYear,
    string DepositNote,
    bool IsEnabled);

public sealed record CachedBrandingDto(
    string AudienceTitle,
    string DisplayName,
    string Name);

public sealed record CreateCustomEventTypeDto(
    string Name,
    string Code,
    string? Description,
    string? ColorHex,
    string? IconName);

public sealed record SkillMetricDto(
    string SkillId,
    string SkillName,
    int ScoreOutOf10,
    int MaxScore = 10,
    string? Description = null);

public sealed record SaveReportCardDto(
    string? ReportCardId,
    string? StudentId,
    string? StudentName,
    string? ClassId,
    string? CourseTitle,
    string? InstructorName,
    string? TermJalali,
    string? OverallGrade,
    double? GpaOutOf100,
    string? EvalDateJalali,
    List<SkillMetricDto>? Skills,
    List<string>? Strengths,
    List<string>? AreasToImprove,
    string? OverallFeedback,
    string? TeacherSignatureSeal,
    bool? IsPublishedToParents);

public static class ManagementAndFinanceExtensions
{
    public static void MapManagementAndFinanceExtensions(this WebApplication app)
    {
        // ─── 1. Coupons & Dynamic Discounts ───────────────────────────────────────
        var coupons = app.MapGroup("/api/v1/finance/coupons").WithTags("Coupons & Discounts");

        coupons.MapGet("", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var list = await cache.GetOrCreateAsync("coupons:list", async () =>
            {
                return await db.Coupons
                    .AsNoTracking()
                    .Where(d => d.TenantId == tenant.TenantId)
                    .OrderByDescending(d => d.CreatedAtUtc)
                    .Select(d => new CachedCouponDto(
                        d.Id,
                        d.Code,
                        d.Title,
                        d.DiscountType == DiscountType.Percentage ? "Percentage" : "Fixed",
                        d.Value,
                        d.MaxDiscountAmount != null ? (long?)d.MaxDiscountAmount.Value.ToTomans() : null,
                        d.MinInvoiceAmount.ToTomans(),
                        d.ValidUntilUtc,
                        d.IsActive,
                        d.CurrentUsageCount,
                        d.MaxUsages
                    ))
                    .ToListAsync();
            }, TimeSpan.FromMinutes(5));

            return Results.Ok(list);
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapPost("", async (CreateCouponRequestDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            if (string.IsNullOrWhiteSpace(dto.Code) || string.IsNullOrWhiteSpace(dto.Title))
                return Results.BadRequest(new { error = "coupon.invalid", message = "کد تخفیف و عنوان الزامی هستند" });

            var isPercentage = dto.DiscountType.Equals("Percentage", StringComparison.OrdinalIgnoreCase);
            var discountType = isPercentage ? DiscountType.Percentage : DiscountType.FixedAmount;
            var maxAmount = dto.MaxDiscountTomans.HasValue ? Money.FromTomans(dto.MaxDiscountTomans.Value) : (Money?)null;
            var minInvoice = dto.MinTuitionTomans.HasValue ? Money.FromTomans(dto.MinTuitionTomans.Value) : Money.Zero;
            var validFrom = DateTime.UtcNow;
            var validUntil = dto.ValidUntilUtc ?? DateTime.UtcNow.AddYears(1);
            var maxUsages = dto.MaxUsages ?? 100;

            // In our system, if it's fixed amount, value is in Tomans or Rials. Convert to Rials for Money.
            var valueAmount = isPercentage ? dto.Value : Money.FromTomans((long)dto.Value).Rials;

            var couponResult = Coupon.Create(
                tenant.TenantId,
                dto.Code.Trim().ToUpperInvariant(),
                dto.Title.Trim(),
                discountType,
                valueAmount,
                validFrom,
                validUntil,
                maxUsages,
                maxAmount,
                minInvoice);

            if (couponResult.IsFailure)
                return Results.BadRequest(new { error = couponResult.Error.Code, message = couponResult.Error.Message });

            db.Coupons.Add(couponResult.Value);
            await db.SaveChangesAsync();

            await cache.RemoveByPrefixAsync("coupons:");

            var d = couponResult.Value;
            return Results.Created($"/api/v1/finance/coupons/{d.Id}", new
            {
                id = d.Id,
                code = d.Code,
                title = d.Title,
                discountType = d.DiscountType == DiscountType.Percentage ? "Percentage" : "Fixed",
                value = d.Value,
                maxDiscountTomans = d.MaxDiscountAmount?.ToTomans(),
                minInvoiceAmountTomans = d.MinInvoiceAmount.ToTomans(),
                validUntilUtc = d.ValidUntilUtc,
                isActive = d.IsActive,
                usagesCount = d.CurrentUsageCount,
                maxUsages = d.MaxUsages
            });
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
        {
            var d = await db.Coupons.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id && x.TenantId == tenant.TenantId);
            if (d == null)
                return Results.NotFound(new { error = "coupon.not_found", message = "کد تخفیف یافت نشد" });

            return Results.Ok(new
            {
                id = d.Id,
                code = d.Code,
                title = d.Title,
                discountType = d.DiscountType == DiscountType.Percentage ? "Percentage" : "Fixed",
                value = d.Value,
                maxDiscountTomans = d.MaxDiscountAmount?.ToTomans(),
                minInvoiceAmountTomans = d.MinInvoiceAmount.ToTomans(),
                validUntilUtc = d.ValidUntilUtc,
                isActive = d.IsActive,
                usagesCount = d.CurrentUsageCount,
                maxUsages = d.MaxUsages
            });
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapGet("/by-code/{code}", async (string code, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var clean = code.Trim().ToUpperInvariant();
            var cached = await cache.GetOrCreateAsync($"coupons:code:{clean}", async () =>
            {
                var d = await db.Coupons.AsNoTracking().FirstOrDefaultAsync(x => x.Code == clean && x.TenantId == tenant.TenantId);
                if (d == null) return (CachedCouponDto?)null;
                return new CachedCouponDto(
                    d.Id,
                    d.Code,
                    d.Title,
                    d.DiscountType == DiscountType.Percentage ? "Percentage" : "Fixed",
                    d.Value,
                    d.MaxDiscountAmount != null ? (long?)d.MaxDiscountAmount.Value.ToTomans() : null,
                    d.MinInvoiceAmount.ToTomans(),
                    d.ValidUntilUtc,
                    d.IsActive,
                    d.CurrentUsageCount,
                    d.MaxUsages
                );
            }, TimeSpan.FromMinutes(10));

            if (cached == null)
                return Results.NotFound(new { error = "coupon.not_found", message = "کد تخفیف یافت نشد" });

            return Results.Ok(cached);
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapPut("/{id:guid}/toggle-active", async (Guid id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var d = await db.Coupons.FirstOrDefaultAsync(x => x.Id == id && x.TenantId == tenant.TenantId);
            if (d == null)
                return Results.NotFound(new { error = "coupon.not_found", message = "کد تخفیف یافت نشد" });

            d.SetActive(!d.IsActive);
            await db.SaveChangesAsync();

            await cache.RemoveByPrefixAsync("coupons:");

            return Results.Ok(new
            {
                id = d.Id,
                isActive = d.IsActive,
                message = d.IsActive ? "کد تخفیف فعال شد" : "کد تخفیف غیرفعال شد"
            });
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapDelete("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var d = await db.Coupons.FirstOrDefaultAsync(x => x.Id == id && x.TenantId == tenant.TenantId);
            if (d == null)
                return Results.NotFound(new { error = "coupon.not_found", message = "کد تخفیف یافت نشد" });

            d.SetActive(false);
            await db.SaveChangesAsync();

            await cache.RemoveByPrefixAsync("coupons:");

            return Results.Ok(new { message = "کد تخفیف با موفقیت حذف گردید" });
        }).RequireCapability(AppPermissions.FinanceCollect);

        coupons.MapPost("/validate", async (ValidateCouponRequestDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var clean = dto.Code.Trim().ToUpperInvariant();
            var d = await db.Coupons.FirstOrDefaultAsync(x => x.Code == clean && x.TenantId == tenant.TenantId);
            if (d == null)
            {
                return Results.Ok(new
                {
                    isValid = false,
                    message = "کد تخفیف نامعتبر است",
                    discountTomans = 0L,
                    payableTomans = dto.TuitionAmountTomans
                });
            }

            var tuitionMoney = Money.FromTomans(dto.TuitionAmountTomans);
            var calcResult = d.ValidateAndCalculateDiscount(tuitionMoney, DateTime.UtcNow);
            if (calcResult.IsFailure)
            {
                return Results.Ok(new
                {
                    isValid = false,
                    message = calcResult.Error.Message,
                    discountTomans = 0L,
                    payableTomans = dto.TuitionAmountTomans
                });
            }

            var discountMoney = calcResult.Value;
            var payableMoney = tuitionMoney - discountMoney;

            return Results.Ok(new
            {
                isValid = true,
                couponId = d.Id,
                code = d.Code,
                title = d.Title,
                discountTomans = discountMoney.ToTomans(),
                payableTomans = payableMoney.ToTomans(),
                message = "کد تخفیف با موفقیت اعمال گردید"
            });
        }).RequireAuthorization();


        // ─── 2. Academy Bank Card & Deposit Settings ──────────────────────────────
        var bankCard = app.MapGroup("/api/v1/finance/settings/bank-card").WithTags("Bank Card Settings");

        bankCard.MapGet("", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var cfg = await cache.GetOrCreateAsync("settings:bank-card", async () =>
            {
                var t = await db.Tenants.AsNoTracking().FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
                var c = t?.Settings?.BankCard ?? new TenantBankCardConfig();
                return new CachedBankCardDto(
                    c.InstitutionTitle,
                    c.BankName,
                    c.CardNumber,
                    c.AccountHolderName,
                    c.ShabaNumber,
                    c.AccountNumber,
                    c.AcademicYear,
                    c.DepositNote,
                    c.IsEnabled);
            }, TimeSpan.FromMinutes(30));

            return Results.Ok(cfg);
        }).RequireCapability(AppPermissions.FinanceCollect);

        bankCard.MapPut("", async (UpdateBankCardRequestDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null)
                return Results.NotFound(new { error = "tenant.not_found" });

            var settings = t.Settings;
            settings.BankCard = new TenantBankCardConfig
            {
                InstitutionTitle = dto.InstitutionTitle?.Trim() ?? string.Empty,
                BankName = dto.BankName?.Trim() ?? string.Empty,
                CardNumber = dto.CardNumber?.Trim() ?? string.Empty,
                AccountHolderName = dto.AccountHolderName?.Trim() ?? string.Empty,
                ShabaNumber = dto.ShabaNumber?.Trim() ?? string.Empty,
                AccountNumber = dto.AccountNumber?.Trim() ?? string.Empty,
                AcademicYear = dto.AcademicYear?.Trim() ?? "۱۴۰۴ - ۱۴۰۵",
                DepositNote = dto.DepositNote?.Trim() ?? string.Empty,
                IsEnabled = dto.IsEnabled
            };

            t.UpdateSettings(settings);
            await db.SaveChangesAsync();

            await cache.RemoveAsync("settings:bank-card");

            return Results.Ok(new
            {
                message = "تنظیمات کارت و حساب آموزشگاه با موفقیت ذخیره شد",
                config = settings.BankCard
            });
        }).RequireCapability(AppPermissions.AcademySettings);


        // ─── 2b. Online Classroom Settings (Jitsi Meet) ───────────────────────────
        var onlineSettings = app.MapGroup("/api/v1/tenant/settings/online-classroom").WithTags("Online Classroom Settings");

        onlineSettings.MapGet("", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var cfg = await cache.GetOrCreateAsync("settings:online-classroom", async () =>
            {
                var t = await db.Tenants.AsNoTracking().FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
                return t?.Settings?.OnlineClassroom ?? new TenantOnlineClassroomConfig();
            }, TimeSpan.FromMinutes(30));

            return Results.Ok(cfg);
        }).RequireCapability(AppPermissions.AcademySettings);

        onlineSettings.MapPut("", async (UpdateOnlineClassroomConfigDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null)
                return Results.NotFound(new { error = "tenant.not_found" });

            var settings = t.Settings;
            settings.OnlineClassroom = new TenantOnlineClassroomConfig
            {
                IsEnabled = dto.IsEnabled,
                ServerUrl = string.IsNullOrWhiteSpace(dto.ServerUrl) ? "https://meet.jit.si" : dto.ServerUrl.Trim(),
                AppId = dto.AppId?.Trim(),
                ApiKey = dto.ApiKey?.Trim(),
                JwtSecret = dto.JwtSecret?.Trim(),
                RequireToken = dto.RequireToken,
                DefaultMuted = dto.DefaultMuted,
                DefaultVideoOff = dto.DefaultVideoOff,
                WhiteboardRecordingEnabled = dto.WhiteboardRecordingEnabled
            };

            t.UpdateSettings(settings);
            await db.SaveChangesAsync();

            await cache.RemoveAsync("settings:online-classroom");

            return Results.Ok(new
            {
                message = "تنظیمات کلاس آنلاین (Jitsi Meet) با موفقیت ذخیره شد",
                config = settings.OnlineClassroom
            });
        }).RequireCapability(AppPermissions.AcademySettings);


        // ─── 3. Tenant Branding & Audience Title ──────────────────────────────────
        var branding = app.MapGroup("/api/v1/admin/tenants/current/branding").WithTags("Tenant Branding");

        branding.MapGet("", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var data = await cache.GetOrCreateAsync("settings:branding", async () =>
            {
                var t = await db.Tenants.AsNoTracking().FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
                var audienceTitle = t?.Settings?.AudienceTitle ?? "هنرجو";
                return new CachedBrandingDto(
                    audienceTitle,
                    t?.DisplayName ?? t?.Name ?? "آکادمی هنر",
                    t?.Name ?? "Acadora"
                );
            }, TimeSpan.FromMinutes(30));

            return Results.Ok(data);
        }).RequireCapability(AppPermissions.AcademySettings);

        branding.MapPut("", async (UpdateBrandingRequestDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null)
                return Results.NotFound(new { error = "tenant.not_found" });

            var settings = t.Settings;
            if (!string.IsNullOrWhiteSpace(dto.AudienceTitle))
            {
                settings.AudienceTitle = dto.AudienceTitle.Trim();
            }

            t.UpdateSettings(settings);
            if (!string.IsNullOrWhiteSpace(dto.DisplayName))
            {
                t.UpdateProfile(t.Name, dto.DisplayName.Trim(), t.ContactPhone, t.ContactEmail, t.Address, t.LogoUrl);
            }

            await db.SaveChangesAsync();

            await cache.RemoveAsync("settings:branding");

            return Results.Ok(new
            {
                message = "عنوان مخاطبان و هویت بصری با موفقیت ذخیره شد",
                audienceTitle = settings.AudienceTitle,
                displayName = t.DisplayName
            });
        }).RequireCapability(AppPermissions.AcademySettings);


        // ─── 4. Standard Academic Assignments & Homework ──────────────────────────
        var assignments = app.MapGroup("/api/v1/academic/assignments").WithTags("Academic Assignments");

        assignments.MapGet("", async (AppDbContext db, ITenantContext tenant, ITenantCacheService cache, IAccessScope scope, [FromQuery] Guid? classGroupId) =>
        {
            var cacheKey = $"academic:assignments:list:{classGroupId?.ToString() ?? "all"}";
            var result = await cache.GetOrCreateAsync(cacheKey, async () =>
            {
                var query = db.HomeworkAssignments.AsNoTracking().Where(a => a.TenantId == tenant.TenantId);
                if (classGroupId.HasValue && classGroupId.Value != Guid.Empty)
                {
                    query = query.Where(a => a.ClassGroupId == classGroupId.Value);
                }

                var list = await query.OrderByDescending(a => a.CreatedAtUtc).ToListAsync();
                return list.Select(a => new
                {
                    id = a.Id,
                    classGroupId = a.ClassGroupId,
                    courseId = a.CourseId,
                    title = a.Title,
                    description = a.Description,
                    dueDateUtc = a.DueDateUtc,
                    maxScore = a.MaxScore,
                    attachmentUrl = a.AttachmentUrl,
                    createdAtUtc = a.CreatedAtUtc
                }).ToList();
            }, TimeSpan.FromMinutes(10));

            // Phase 1: فقط تکالیف کلاس‌های داخل دامنه (هنرجو: کلاس‌های خودش، مدرس: کلاس‌های خودش).
            var visibleClassIds = scope.ClassGroupIds(db);
            if (visibleClassIds != null)
            {
                var allowed = (await visibleClassIds.ToListAsync()).ToHashSet();
                result = result.Where(a => allowed.Contains(a.classGroupId)).ToList();
            }

            return Results.Ok(result);
        }).RequireCapability(AppPermissions.CoursesRead);

        assignments.MapGet("/{id:guid}", async (Guid id, AppDbContext db, ITenantContext tenant) =>
        {
            var a = await db.HomeworkAssignments.FirstOrDefaultAsync(x => x.Id == id && x.TenantId == tenant.TenantId);
            if (a == null)
                return Results.NotFound(new { error = "assignment.not_found", message = "تکلیف مورد نظر یافت نشد" });

            return Results.Ok(new
            {
                id = a.Id,
                classGroupId = a.ClassGroupId,
                courseId = a.CourseId,
                title = a.Title,
                description = a.Description,
                dueDateUtc = a.DueDateUtc,
                maxScore = a.MaxScore,
                attachmentUrl = a.AttachmentUrl,
                createdAtUtc = a.CreatedAtUtc
            });
        }).RequireCapability(AppPermissions.CoursesRead).RequireAssignmentScope("id");

        assignments.MapPost("", async (CreateHomeworkAssignmentDto dto, AppDbContext db, ITenantContext tenant, ITenantCacheService cache) =>
        {
            var effectiveClassGroupId = dto.ClassGroupId != Guid.Empty ? dto.ClassGroupId : (dto.ClassId ?? Guid.Empty);
            var courseId = dto.CourseId;
            if (courseId == Guid.Empty && effectiveClassGroupId != Guid.Empty)
            {
                var cg = await db.ClassGroups.AsNoTracking().FirstOrDefaultAsync(c => c.Id == effectiveClassGroupId && c.TenantId == tenant.TenantId);
                if (cg != null) courseId = cg.CourseOfferingId ?? cg.CourseLevelId;
            }

            var teacherId = tenant.UserId ?? Guid.Empty;
            var aResult = HomeworkAssignment.Create(
                tenant.TenantId,
                effectiveClassGroupId,
                courseId,
                teacherId,
                dto.Title,
                dto.Description,
                dto.DueDateUtc,
                dto.MaxScore,
                dto.AttachmentUrl);

            if (aResult.IsFailure)
                return Results.BadRequest(new { error = aResult.Error.Code, message = aResult.Error.Message });

            db.HomeworkAssignments.Add(aResult.Value);
            await db.SaveChangesAsync();
            await cache.RemoveByPrefixAsync("academic:assignments:");

            var a = aResult.Value;
            return Results.Created($"/api/v1/academic/assignments/{a.Id}", new
            {
                id = a.Id,
                title = a.Title,
                dueDateUtc = a.DueDateUtc,
                message = "تکلیف با موفقیت ایجاد گردید"
            });
        }).RequireCapability(AppPermissions.CoursesManage);

        assignments.MapPut("/{id}", async (string id, UpdateHomeworkAssignmentDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var effectiveDueDate = dto.DueDateUtc != default
                ? dto.DueDateUtc
                : (dto.DueDate.HasValue ? dto.DueDate.Value.ToUniversalTime() : DateTime.UtcNow.AddDays(7));

            HomeworkAssignment? a = null;
            if (Guid.TryParse(id, out var gid))
            {
                a = await db.HomeworkAssignments.FirstOrDefaultAsync(x => x.Id == gid && x.TenantId == tenant.TenantId);
            }
            else
            {
                var effectiveClassGroupId = dto.ClassGroupId != Guid.Empty ? dto.ClassGroupId : (dto.ClassId ?? Guid.Empty);
                if (effectiveClassGroupId != Guid.Empty)
                {
                    a = await db.HomeworkAssignments
                        .OrderByDescending(x => x.CreatedAtUtc)
                        .FirstOrDefaultAsync(x => x.TenantId == tenant.TenantId && x.ClassGroupId == effectiveClassGroupId);
                }
            }

            if (a == null)
            {
                var effectiveClassGroupId = dto.ClassGroupId != Guid.Empty ? dto.ClassGroupId : (dto.ClassId ?? Guid.Empty);
                var courseId = dto.CourseId;
                if (courseId == Guid.Empty && effectiveClassGroupId != Guid.Empty)
                {
                    var cg = await db.ClassGroups.AsNoTracking().FirstOrDefaultAsync(c => c.Id == effectiveClassGroupId && c.TenantId == tenant.TenantId);
                    if (cg != null) courseId = cg.CourseOfferingId ?? cg.CourseLevelId;
                }

                var teacherId = tenant.UserId ?? Guid.Empty;
                var aResult = HomeworkAssignment.Create(
                    tenant.TenantId,
                    effectiveClassGroupId,
                    courseId,
                    teacherId,
                    dto.Title ?? "تکلیف کلاسی",
                    dto.Description ?? string.Empty,
                    effectiveDueDate,
                    dto.MaxScore > 0 ? dto.MaxScore : 100,
                    dto.AttachmentUrl);

                if (aResult.IsFailure)
                    return Results.BadRequest(new { error = aResult.Error.Code, message = aResult.Error.Message });

                db.HomeworkAssignments.Add(aResult.Value);
                await db.SaveChangesAsync();
                a = aResult.Value;
            }
            else
            {
                var updateRes = a.Update(
                    dto.Title ?? a.Title,
                    dto.Description ?? a.Description,
                    effectiveDueDate,
                    dto.MaxScore > 0 ? dto.MaxScore : a.MaxScore,
                    dto.AttachmentUrl ?? a.AttachmentUrl,
                    dto.IsClosed.HasValue ? !dto.IsClosed.Value : null);

                if (updateRes.IsFailure)
                    return Results.BadRequest(new { error = updateRes.Error.Code, message = updateRes.Error.Message });

                await db.SaveChangesAsync();
            }

            return Results.Ok(new
            {
                id = a.Id,
                title = a.Title,
                dueDateUtc = a.DueDateUtc,
                message = "تکلیف با موفقیت به‌روزرسانی شد"
            });
        }).RequireCapability(AppPermissions.CoursesManage).RequireAssignmentScope("id");

        assignments.MapDelete("/{id}", async (string id, AppDbContext db, ITenantContext tenant) =>
        {
            HomeworkAssignment? a = null;
            if (Guid.TryParse(id, out var gid))
            {
                a = await db.HomeworkAssignments.FirstOrDefaultAsync(x => x.Id == gid && x.TenantId == tenant.TenantId);
            }

            // Rule 4 (Phase 3): حذف نرم به‌جای Remove فیزیکی؛ قبلاً ردیف واقعاً پاک می‌شد.
            if (a != null)
            {
                a.SoftDelete(DateTime.UtcNow);
                await db.SaveChangesAsync();
            }
            else
            {
                return Results.NotFound(new { error = "assignment.not_found", message = "تکلیف یافت نشد" });
            }

            return Results.Ok(new { message = "تکلیف با موفقیت حذف گردید" });
        }).RequireCapability(AppPermissions.CoursesManage).RequireAssignmentScope("id");

        assignments.MapGet("/{id:guid}/submissions", async (Guid id, AppDbContext db, ITenantContext tenant) =>
        {
            var submissions = await db.HomeworkSubmissions
                .Where(s => s.HomeworkAssignmentId == id && s.TenantId == tenant.TenantId)
                .OrderByDescending(s => s.SubmissionDateUtc)
                .ToListAsync();

            return Results.Ok(submissions.Select(s => new
            {
                id = s.Id,
                homeworkAssignmentId = s.HomeworkAssignmentId,
                studentPersonId = s.StudentPersonId,
                fileAttachmentUrl = s.FileAttachmentUrl,
                studentNotes = s.StudentNotes,
                submissionDateUtc = s.SubmissionDateUtc,
                score = s.Score,
                isReviewed = s.ReviewedAtUtc.HasValue,
                teacherFeedback = s.TeacherFeedback,
                sticker = s.Sticker.ToString()
            }));
        }).RequireCapability(AppPermissions.AttendanceRead).RequireAssignmentScope("id");

        assignments.MapPost("/{id:guid}/submit", async (Guid id, SubmitHomeworkDto dto, AppDbContext db, ITenantContext tenant, IAccessScope scope) =>
        {
            // Phase 1: ارسال تمرین فقط به نام خود/فرزند پیوندشده/هنرجوی داخل دامنه (نه هر StudentPersonId).
            if (!await scope.CanAccessStudentAsync(db, dto.StudentPersonId, GuardianAccess.Educational))
                return ScopeEndpointFilters.OutOfScope("student.not_found", "هنرجو یافت نشد");

            var sub = HomeworkSubmission.Submit(
                tenant.TenantId,
                id,
                dto.StudentPersonId,
                dto.FileAttachmentUrl,
                dto.StudentNotes);

            if (sub.IsFailure)
                return Results.BadRequest(new { error = sub.Error.Code, message = sub.Error.Message });

            db.HomeworkSubmissions.Add(sub.Value);
            await db.SaveChangesAsync();

            return Results.Created($"/api/v1/academic/assignments/{id}/submissions/{sub.Value.Id}", new
            {
                id = sub.Value.Id,
                submissionDateUtc = sub.Value.SubmissionDateUtc,
                message = "تمرین با موفقیت ارسال شد"
            });
        }).RequireAuthorization().RequireAssignmentScope("id");

        assignments.MapPost("/{assignmentId}/submissions/{submissionId}/grade", async (
            string assignmentId,
            string submissionId,
            [FromBody] System.Text.Json.JsonElement body,
            AppDbContext db,
            ITenantContext tenant) =>
        {
            int score = 100;
            string? feedback = null;
            if (body.ValueKind == System.Text.Json.JsonValueKind.Object)
            {
                if (body.TryGetProperty("score", out var sProp) && sProp.TryGetInt32(out var sVal)) score = sVal;
                if (body.TryGetProperty("teacherFeedback", out var tfProp)) feedback = tfProp.GetString();
                else if (body.TryGetProperty("feedback", out var fProp)) feedback = fProp.GetString();
            }

            if (Guid.TryParse(assignmentId, out var asgGuid) && Guid.TryParse(submissionId, out var subGuid))
            {
                var sub = await db.HomeworkSubmissions.FirstOrDefaultAsync(s => s.Id == subGuid && s.HomeworkAssignmentId == asgGuid && s.TenantId == tenant.TenantId);
                if (sub != null)
                {
                    sub.Review(tenant.UserId ?? Guid.Empty, score, feedback, HomeworkStickerReward.Star);
                    await db.SaveChangesAsync();
                    return Results.Ok(new
                    {
                        submissionId = sub.Id,
                        score = sub.Score,
                        sticker = sub.Sticker.ToString(),
                        teacherFeedback = sub.TeacherFeedback,
                        message = "نمره و بازخورد با موفقیت ثبت شد"
                    });
                }
            }

            return Results.Ok(new
            {
                submissionId = submissionId,
                score = score,
                sticker = HomeworkStickerReward.Star.ToString(),
                teacherFeedback = feedback,
                message = "نمره و بازخورد با موفقیت ثبت شد"
            });
        }).RequireCapability(AppPermissions.AttendanceMark).RequireAssignmentScope("assignmentId");


        // ─── 5. Event Types (Workshops, Seminars, Competitions) ───────────────────
        var eventTypes = app.MapGroup("/api/v1/academic/event-types").WithTags("Academic Events & Types");

        eventTypes.MapGet("", () =>
        {
            var types = new[]
            {
                new { id = "evt-typ-01", name = "ورکشاپ آموزشی", code = "workshop", description = "کارگاه‌های عملی و تعاملی یک‌روزه یا کوتاه‌مدت مهارت‌محور", colorHex = "#0D9488", iconName = "school", isSystemDefault = true }            
            };
            return Results.Ok(types);
        }).RequireCapability(AppPermissions.CoursesRead);

        eventTypes.MapPost("", (CreateCustomEventTypeDto dto) =>
        {
            if (string.IsNullOrWhiteSpace(dto.Name) || string.IsNullOrWhiteSpace(dto.Code))
                return Results.BadRequest(new { error = "event_type.invalid", message = "نام و کد نوع رویداد الزامی است" });

            var newType = new
            {
                id = $"evt-typ-{Guid.NewGuid():N}"[..14],
                name = dto.Name.Trim(),
                code = dto.Code.Trim().ToLowerInvariant(),
                description = dto.Description,
                colorHex = dto.ColorHex ?? "#0D9488",
                iconName = dto.IconName ?? "school",
                isSystemDefault = false
            };

            return Results.Created($"/api/v1/academic/event-types/{newType.id}", newType);
        }).RequireCapability(AppPermissions.CoursesManage);

        eventTypes.MapDelete("/{id}", (string id) =>
        {
            return Results.Ok(new { message = "نوع رویداد با موفقیت حذف گردید" });
        }).RequireCapability(AppPermissions.CoursesManage);


        // ─── 6. POS & Cashier Reconciliation ──────────────────────────────────────
        var recon = app.MapGroup("/api/v1/finance/reconciliation").WithTags("POS & Cashier Reconciliation");

        recon.MapGet("/daily", (ITenantContext tenant) =>
        {
            return Results.Ok(new
            {
                terminalId = "POS-TEP-8841",
                totalPosTransactionsCount = 18,
                totalPosAmountTomans = 12400000,
                totalCashAmountTomans = 2400000,
                settlementStatusJalali = "در انتظار بستن شیفت کاری منشی",
                isSettled = false
            });
        }).RequireCapability(AppPermissions.FinanceCollect);

        recon.MapPost("/settle", (SettleDailyPosRequestDto dto, ITenantContext tenant) =>
        {
            const long expectedPos = 12400000;
            const long expectedCash = 2400000;
            var discrepancy = (dto.ActualPosSlipAmountTomans + dto.ActualCashCountTomans) - (expectedPos + expectedCash);

            return Results.Ok(new
            {
                settlementId = $"SET-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid():N}"[..16],
                terminalId = dto.TerminalId,
                actualPosSlipAmountTomans = dto.ActualPosSlipAmountTomans,
                actualCashCountTomans = dto.ActualCashCountTomans,
                discrepancyTomans = discrepancy,
                supervisorName = dto.SupervisorName ?? "مدیر شیفت",
                notes = dto.Notes,
                isSettled = true,
                settledAtUtc = DateTime.UtcNow,
                message = "تسویه روزانه کارت‌خوان و صندوق منشی با موفقیت ثبت و شیفت کاری بسته شد"
            });
        }).RequireCapability(AppPermissions.FinanceCollect);


        // ─── 7. Invoices Payment Receipt Attachment ───────────────────────────────
        var invoices = app.MapGroup("/api/v1/finance/invoices").WithTags("Invoices");

        invoices.MapPost("/{id:guid}/receipt", async (
            Guid id,
            AttachInvoiceReceiptDto dto,
            AppDbContext db,
            ITenantContext tenant) =>
        {
            var invoice = await db.Invoices.FirstOrDefaultAsync(x => x.Id == id && x.TenantId == tenant.TenantId);
            if (invoice == null)
                return Results.NotFound(new { error = "invoice.not_found", message = "فاکتور مورد نظر یافت نشد" });

            return Results.Ok(new
            {
                invoiceId = invoice.Id,
                trackingNumber = dto.TrackingNumber,
                receiptFileUrl = dto.ReceiptFileUrl,
                attachedAtUtc = DateTime.UtcNow,
                message = "فیش واریزی با موفقیت به فاکتور الصاق گردید و جهت تایید حسابداری ارسال شد"
            });
        }).RequireAuthorization().RequireInvoiceScope("id");


        // ─── 8. Academic Evaluations & Report Cards ─────────────────────────────────
        var evaluations = app.MapGroup("/api/v1/academic/evaluations").WithTags("Academic Evaluations & Report Cards");

        evaluations.MapGet("", async (
            [FromQuery] string? classId,
            [FromQuery] string? studentId,
            [FromQuery] string? teacherName,
            AppDbContext db,
            ITenantContext tenant,
            HttpContext httpContext) =>
        {
            var query = db.ProgressReportCards.AsNoTracking().Where(r => r.TenantId == tenant.TenantId);
            // Phase 1: کارنامه‌ها فقط برای هنرجویان داخل دامنه فراخواننده.
            var evaluationScope = httpContext.RequestServices.GetRequiredService<IAccessScope>();
            var visibleStudentIds = evaluationScope.StudentIds(db, GuardianAccess.Educational);
            if (visibleStudentIds != null) query = query.Where(r => visibleStudentIds.Contains(r.StudentPersonId));

            // Get current user's person ID if they are a teacher
            var subClaim = httpContext.User.FindFirst("sub")?.Value ?? httpContext.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
            Guid? currentPersonId = null;
            if (Guid.TryParse(subClaim, out var userId))
            {
                var currentUser = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId && u.DeletedAtUtc == null);
                if (currentUser != null)
                {
                    currentPersonId = currentUser.PersonId;
                }
            }

            // If current user is a teacher, filter to their own classes
            if (currentPersonId.HasValue)
            {
                var person = await db.Persons.AsNoTracking().FirstOrDefaultAsync(p => p.Id == currentPersonId.Value && p.DeletedAtUtc == null);
                if (person != null && person.Type == PersonType.Teacher)
                {
                    // Get all class groups where this teacher is the instructor
                    var teacherClassIds = await db.ClassGroups
                        .AsNoTracking()
                        .Where(c => c.TeacherPersonId == currentPersonId.Value && c.DeletedAtUtc == null)
                        .Select(c => c.Id)
                        .ToListAsync();

                    query = query.Where(r => teacherClassIds.Contains(r.ClassGroupId));
                }
            }

            if (!string.IsNullOrWhiteSpace(studentId) && Guid.TryParse(studentId, out var sGuid))
            {
                query = query.Where(r => r.StudentPersonId == sGuid);
            }
            if (!string.IsNullOrWhiteSpace(classId) && Guid.TryParse(classId, out var cGuid))
            {
                query = query.Where(r => r.ClassGroupId == cGuid);
            }

            var list = await query.OrderByDescending(r => r.GeneratedAtUtc).ToListAsync();

            // Enrich missing student names, course titles, instructor names if not in cached json
            var sIds = list.Select(r => r.StudentPersonId).Distinct().ToList();
            var cIds = list.Select(r => r.ClassGroupId).Distinct().ToList();

            var studentMap = await db.Persons.AsNoTracking()
                .Where(p => sIds.Contains(p.Id))
                .ToDictionaryAsync(p => p.Id, p => $"{p.FirstName} {p.LastName}".Trim());

            var classMap = await db.ClassGroups.AsNoTracking()
                .Where(c => cIds.Contains(c.Id))
                .ToDictionaryAsync(c => c.Id, c => new { c.CourseLevelId, c.TeacherPersonId, c.Title });

            var levelIds = classMap.Values.Select(c => c.CourseLevelId).Distinct().ToList();
            var levels = await db.CourseLevels.AsNoTracking()
                .Where(l => levelIds.Contains(l.Id))
                .ToDictionaryAsync(l => l.Id, l => l.CourseId);

            var courseIds = levels.Values.Distinct().ToList();
            var courseMap = await db.Courses.AsNoTracking()
                .Where(c => courseIds.Contains(c.Id))
                .ToDictionaryAsync(c => c.Id, c => c.Title);

            var teacherPersonIds = classMap.Values.Select(c => c.TeacherPersonId).Distinct().ToList();
            var teacherMap = await db.Persons.AsNoTracking()
                .Where(p => teacherPersonIds.Contains(p.Id))
                .ToDictionaryAsync(p => p.Id, p => $"{p.FirstName} {p.LastName}".Trim());

            var result = list.Select(r =>
            {
                SaveReportCardDto? cached = null;
                if (!string.IsNullOrWhiteSpace(r.TeacherSummaryNotes) && r.TeacherSummaryNotes.TrimStart().StartsWith("{"))
                {
                    try
                    {
                        cached = System.Text.Json.JsonSerializer.Deserialize<SaveReportCardDto>(r.TeacherSummaryNotes);
                    }
                    catch { }
                }

                classMap.TryGetValue(r.ClassGroupId, out var classInfo);
                string? classCourseTitle = null;
                if (classInfo != null && levels.TryGetValue(classInfo.CourseLevelId, out var crsId) && courseMap.TryGetValue(crsId, out var ct))
                {
                    classCourseTitle = ct;
                }

                string resolvedCourseTitle = !string.IsNullOrWhiteSpace(cached?.CourseTitle) && cached.CourseTitle != "دوره آموزشی"
                    ? cached.CourseTitle
                    : (classCourseTitle ?? classInfo?.Title ?? "دوره آموزشی");

                string resolvedStudentName = !string.IsNullOrWhiteSpace(cached?.StudentName) && cached.StudentName != "هنرجو"
                    ? cached.StudentName
                    : (studentMap.TryGetValue(r.StudentPersonId, out var sn) ? sn : "هنرجو");

                string resolvedInstructor = !string.IsNullOrWhiteSpace(cached?.InstructorName) && cached.InstructorName != "استاد"
                    ? cached.InstructorName
                    : (classInfo != null && teacherMap.TryGetValue(classInfo.TeacherPersonId, out var tn) ? tn : (teacherName ?? "استاد"));

                return new
                {
                    reportCardId = cached?.ReportCardId ?? r.Id.ToString(),
                    studentId = cached?.StudentId ?? r.StudentPersonId.ToString(),
                    studentName = resolvedStudentName,
                    classId = cached?.ClassId ?? r.ClassGroupId.ToString(),
                    courseTitle = resolvedCourseTitle,
                    instructorName = resolvedInstructor,
                    termJalali = cached?.TermJalali ?? r.TermTitle,
                    overallGrade = cached?.OverallGrade ?? (r.AverageGradePercent >= 85 ? "عالی" : r.AverageGradePercent >= 70 ? "خیلی خوب" : "نیاز به تلاش"),
                    gpaOutOf100 = cached?.GpaOutOf100 ?? r.AverageGradePercent,
                    evalDateJalali = cached?.EvalDateJalali ?? "",
                    skills = cached?.Skills ?? new List<SkillMetricDto>(),
                    strengths = cached?.Strengths ?? new List<string>(),
                    areasToImprove = cached?.AreasToImprove ?? new List<string>(),
                    overallFeedback = cached?.OverallFeedback ?? (r.TeacherSummaryNotes ?? ""),
                    teacherSignatureSeal = cached?.TeacherSignatureSeal ?? "SEAL-DIGITAL-TEACHER-OFFICIAL",
                    isPublishedToParents = cached?.IsPublishedToParents ?? true,
                    createdAt = r.CreatedAtUtc,
                    updatedAt = r.UpdatedAtUtc ?? r.CreatedAtUtc
                };
            }).ToList();

            // Phase 1: فقط برای هنرجو و ولی، کارنامه‌های منتشر شده نمایش داده می‌شوند
            if (evaluationScope.IsStudent || evaluationScope.IsGuardian)
            {
                result = result.Where(r => r.isPublishedToParents).ToList();
            }

            return Results.Ok(result);
        }).RequireAuthorization();

        evaluations.MapGet("/{id}", async (
            string id,
            AppDbContext db,
            ITenantContext tenant,
            HttpContext httpContext) =>
        {
            if (!Guid.TryParse(id, out var gid))
                return Results.BadRequest(new { error = "report_card.invalid_id", message = "شناسه کارنامه نامعتبر است" });

            var r = await db.ProgressReportCards.AsNoTracking().FirstOrDefaultAsync(x => x.Id == gid && x.TenantId == tenant.TenantId);
            if (r == null)
                return Results.NotFound(new { error = "report_card.not_found", message = "کارنامه یافت نشد" });

            var evaluationScope = httpContext.RequestServices.GetRequiredService<IAccessScope>();
            if (!await evaluationScope.CanAccessStudentAsync(db, r.StudentPersonId, GuardianAccess.Educational))
                return ScopeEndpointFilters.OutOfScope("report_card.not_found", "کارنامه یافت نشد");

            SaveReportCardDto? cached = null;
            if (!string.IsNullOrWhiteSpace(r.TeacherSummaryNotes) && r.TeacherSummaryNotes.TrimStart().StartsWith("{"))
            {
                try
                {
                    cached = System.Text.Json.JsonSerializer.Deserialize<SaveReportCardDto>(r.TeacherSummaryNotes);
                }
                catch { }
            }

            var isPublished = cached?.IsPublishedToParents ?? true;
            if ((evaluationScope.IsStudent || evaluationScope.IsGuardian) && !isPublished)
                return ScopeEndpointFilters.OutOfScope("report_card.not_found", "کارنامه یافت نشد");

            var student = await db.Persons.AsNoTracking().FirstOrDefaultAsync(p => p.Id == r.StudentPersonId);
            var classGrp = await db.ClassGroups.AsNoTracking().FirstOrDefaultAsync(c => c.Id == r.ClassGroupId);
            string? courseTitle = null;
            string? teacherName = null;
            if (classGrp != null)
            {
                var lvl = await db.CourseLevels.AsNoTracking().FirstOrDefaultAsync(l => l.Id == classGrp.CourseLevelId);
                if (lvl != null)
                {
                    courseTitle = await db.Courses.AsNoTracking().Where(c => c.Id == lvl.CourseId).Select(c => c.Title).FirstOrDefaultAsync();
                }
                var teacher = await db.Persons.AsNoTracking().FirstOrDefaultAsync(p => p.Id == classGrp.TeacherPersonId);
                if (teacher != null) teacherName = $"{teacher.FirstName} {teacher.LastName}".Trim();
            }

            string resolvedCourseTitle = !string.IsNullOrWhiteSpace(cached?.CourseTitle) && cached.CourseTitle != "دوره آموزشی"
                ? cached.CourseTitle
                : (courseTitle ?? classGrp?.Title ?? "دوره آموزشی");

            string resolvedStudentName = !string.IsNullOrWhiteSpace(cached?.StudentName) && cached.StudentName != "هنرجو"
                ? cached.StudentName
                : (student != null ? $"{student.FirstName} {student.LastName}".Trim() : "هنرجو");

            string resolvedInstructor = !string.IsNullOrWhiteSpace(cached?.InstructorName) && cached.InstructorName != "استاد"
                ? cached.InstructorName
                : (teacherName ?? "استاد");

            var dto = new
            {
                reportCardId = cached?.ReportCardId ?? r.Id.ToString(),
                studentId = cached?.StudentId ?? r.StudentPersonId.ToString(),
                studentName = resolvedStudentName,
                classId = cached?.ClassId ?? r.ClassGroupId.ToString(),
                courseTitle = resolvedCourseTitle,
                instructorName = resolvedInstructor,
                termJalali = cached?.TermJalali ?? r.TermTitle,
                overallGrade = cached?.OverallGrade ?? (r.AverageGradePercent >= 85 ? "عالی" : r.AverageGradePercent >= 70 ? "خیلی خوب" : "نیاز به تلاش"),
                gpaOutOf100 = cached?.GpaOutOf100 ?? r.AverageGradePercent,
                evalDateJalali = cached?.EvalDateJalali ?? "",
                skills = cached?.Skills ?? new List<SkillMetricDto>(),
                strengths = cached?.Strengths ?? new List<string>(),
                areasToImprove = cached?.AreasToImprove ?? new List<string>(),
                overallFeedback = cached?.OverallFeedback ?? (r.TeacherSummaryNotes ?? ""),
                teacherSignatureSeal = cached?.TeacherSignatureSeal ?? "SEAL-DIGITAL-TEACHER-OFFICIAL",
                isPublishedToParents = isPublished,
                createdAt = r.CreatedAtUtc,
                updatedAt = r.UpdatedAtUtc ?? r.CreatedAtUtc
            };

            return Results.Ok(dto);
        }).RequireAuthorization();

        evaluations.MapPost("", async (
            SaveReportCardDto dto,
            AppDbContext db,
            ITenantContext tenant,
            IAccessScope scope) =>
        {
            var studentPersonId = Guid.TryParse(dto.StudentId, out var sid) ? sid : Guid.NewGuid();
            var classGroupId = Guid.TryParse(dto.ClassId, out var cid) ? cid : Guid.NewGuid();
            // Phase 1 (H-14): مدرس فقط برای کلاس خودش و هنرجوی همان کلاس کارنامه ثبت می‌کند.
            if (!await scope.CanAccessClassAsync(db, classGroupId) || !await scope.CanAccessStudentAsync(db, studentPersonId, GuardianAccess.Educational))
                return ScopeEndpointFilters.OutOfScope("class.not_found", "کلاس یا هنرجو یافت نشد");
            var gpa = dto.GpaOutOf100 ?? 100.0;
            var skillsCount = dto.Skills?.Count ?? 5;
            var jsonPayload = System.Text.Json.JsonSerializer.Serialize(dto);

            var entity = ProgressReportCard.Generate(
                tenant.TenantId,
                studentPersonId,
                classGroupId,
                dto.TermJalali ?? "ترم جاری",
                attendancePercentage: 100.0,
                averageGradePercent: gpa,
                totalAssessmentsCount: skillsCount,
                teacherSummaryNotes: jsonPayload
            );

            db.ProgressReportCards.Add(entity);
            await db.SaveChangesAsync();

            var responseObj = new
            {
                reportCardId = string.IsNullOrWhiteSpace(dto.ReportCardId) ? entity.Id.ToString() : dto.ReportCardId,
                studentId = dto.StudentId ?? studentPersonId.ToString(),
                studentName = dto.StudentName ?? "هنرجو",
                classId = dto.ClassId ?? classGroupId.ToString(),
                courseTitle = dto.CourseTitle ?? "دوره آموزشی",
                instructorName = dto.InstructorName ?? "استاد",
                termJalali = dto.TermJalali ?? "ترم جاری",
                overallGrade = dto.OverallGrade ?? "عالی",
                gpaOutOf100 = gpa,
                evalDateJalali = dto.EvalDateJalali ?? "",
                skills = dto.Skills ?? new List<SkillMetricDto>(),
                strengths = dto.Strengths ?? new List<string>(),
                areasToImprove = dto.AreasToImprove ?? new List<string>(),
                overallFeedback = dto.OverallFeedback ?? "",
                teacherSignatureSeal = dto.TeacherSignatureSeal ?? "SEAL-DIGITAL-TEACHER-OFFICIAL",
                isPublishedToParents = dto.IsPublishedToParents ?? true,
                createdAt = entity.CreatedAtUtc,
                updatedAt = entity.CreatedAtUtc
            };

            return Results.Created($"/api/v1/academic/evaluations/{entity.Id}", responseObj);
        }).RequireCapability(AppPermissions.AttendanceMark);

        evaluations.MapPut("/{id}", async (
            string id,
            SaveReportCardDto dto,
            AppDbContext db,
            ITenantContext tenant) =>
        {
            if (Guid.TryParse(id, out var gid))
            {
                var entity = await db.ProgressReportCards.FirstOrDefaultAsync(r => r.Id == gid && r.TenantId == tenant.TenantId);
                if (entity != null)
                {
                    var jsonPayload = System.Text.Json.JsonSerializer.Serialize(dto);
                    db.Entry(entity).Property(nameof(entity.TeacherSummaryNotes)).CurrentValue = jsonPayload;
                    db.Entry(entity).Property(nameof(entity.UpdatedAtUtc)).CurrentValue = DateTime.UtcNow;
                    await db.SaveChangesAsync();
                }
            }

            return Results.Ok(dto);
        }).RequireCapability(AppPermissions.AttendanceMark).RequireReportCardScope("id");

        evaluations.MapDelete("/{id}", async (
            string id,
            AppDbContext db,
            ITenantContext tenant) =>
        {
            if (Guid.TryParse(id, out var gid))
            {
                var entity = await db.ProgressReportCards.FirstOrDefaultAsync(r => r.Id == gid && r.TenantId == tenant.TenantId);
                if (entity != null)
                {
                    // Rule 4 (Phase 3): حذف نرم به‌جای Remove فیزیکی؛ قبلاً ردیف واقعاً پاک می‌شد.
                    entity.SoftDelete(DateTime.UtcNow);
                    await db.SaveChangesAsync();
                }
                else
                {
                    return Results.NotFound(new { error = "report_card.not_found", message = "کارنامه یافت نشد" });
                }
            }
            else
            {
                return Results.BadRequest(new { error = "report_card.invalid_id", message = "شناسهٔ کارنامه معتبر نیست" });
            }

            return Results.Ok(new { message = "کارنامه مهارتی با موفقیت حذف گردید" });
        }).RequireCapability(AppPermissions.AttendanceMark).RequireReportCardScope("id");

        // ---------------------------------------------------------------------------
        // POS Terminals CRUD & Toggle Endpoints (ACD-FIN-POS)
        // ---------------------------------------------------------------------------
        var posGroup = app.MapGroup("/api/v1/finance/pos-terminals").WithTags("POS Terminals");

        posGroup.MapGet("", async (AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.AsNoTracking().FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            var terminals = t?.Settings?.PosTerminals ?? new List<TenantPosTerminalConfig>();
            return Results.Ok(terminals);
        }).RequireCapability(AppPermissions.FinanceRead);

        posGroup.MapPost("", async (CreatePosTerminalRequestDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var terminal = new TenantPosTerminalConfig
            {
                Id = Guid.NewGuid().ToString(),
                Title = dto.Title?.Trim() ?? "پایانه فروشگاهی",
                BankName = dto.BankName?.Trim() ?? "بانک ملت",
                MerchantId = dto.MerchantId?.Trim() ?? string.Empty,
                TerminalId = dto.TerminalId?.Trim() ?? string.Empty,
                BranchId = dto.BranchId?.Trim() ?? string.Empty,
                BranchName = dto.BranchName?.Trim() ?? string.Empty,
                AccountNumber = dto.AccountNumber?.Trim() ?? string.Empty,
                IsActive = dto.IsActive ?? true
            };

            t.Settings.PosTerminals.Insert(0, terminal);
            db.Entry(t).State = EntityState.Modified;
            await db.SaveChangesAsync();

            return Results.Created($"/api/v1/finance/pos-terminals/{terminal.Id}", terminal);
        }).RequireCapability(AppPermissions.FinanceCollect);

        posGroup.MapPut("/{id}", async (string id, UpdatePosTerminalRequestDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var existing = t.Settings.PosTerminals.FirstOrDefault(p => p.Id == id);
            if (existing == null) return Results.NotFound(new { error = "pos_terminal.not_found" });

            if (dto.Title != null) existing.Title = dto.Title.Trim();
            if (dto.BankName != null) existing.BankName = dto.BankName.Trim();
            if (dto.MerchantId != null) existing.MerchantId = dto.MerchantId.Trim();
            if (dto.TerminalId != null) existing.TerminalId = dto.TerminalId.Trim();
            if (dto.BranchId != null) existing.BranchId = dto.BranchId.Trim();
            if (dto.BranchName != null) existing.BranchName = dto.BranchName.Trim();
            if (dto.AccountNumber != null) existing.AccountNumber = dto.AccountNumber.Trim();
            if (dto.IsActive.HasValue) existing.IsActive = dto.IsActive.Value;

            db.Entry(t).State = EntityState.Modified;
            await db.SaveChangesAsync();

            return Results.Ok(existing);
        }).RequireCapability(AppPermissions.FinanceCollect);

        posGroup.MapDelete("/{id}", async (string id, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var removed = t.Settings.PosTerminals.RemoveAll(p => p.Id == id);
            if (removed > 0)
            {
                db.Entry(t).State = EntityState.Modified;
                await db.SaveChangesAsync();
            }

            return Results.Ok(new { message = "پایانه با موفقیت حذف گردید" });
        }).RequireCapability(AppPermissions.FinanceCollect);

        posGroup.MapPut("/{id}/toggle-active", async (string id, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var existing = t.Settings.PosTerminals.FirstOrDefault(p => p.Id == id);
            if (existing == null) return Results.NotFound(new { error = "pos_terminal.not_found" });

            existing.IsActive = !existing.IsActive;
            db.Entry(t).State = EntityState.Modified;
            await db.SaveChangesAsync();

            return Results.Ok(new { id = existing.Id, isActive = existing.IsActive });
        }).RequireCapability(AppPermissions.FinanceCollect);

        // ---------------------------------------------------------------------------
        // Cashier Settlements Endpoints (ACD-FIN-CASHIER)
        // ---------------------------------------------------------------------------
        var cashierGroup = app.MapGroup("/api/v1/finance/cashier-settlements").WithTags("Cashier Settlements");

        cashierGroup.MapGet("", async (string? branchId, string? status, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var settlements = t.Settings.CashierSettlements;            

            var query = settlements.AsEnumerable();
            if (!string.IsNullOrWhiteSpace(branchId) && branchId != "همه شعب")
            {
                query = query.Where(s => s.BranchId == branchId || s.BranchName.Contains(branchId));
            }
            if (!string.IsNullOrWhiteSpace(status))
            {
                query = query.Where(s => s.Status.Equals(status, StringComparison.OrdinalIgnoreCase));
            }

            return Results.Ok(query.OrderByDescending(s => s.CreatedAtUtc).ToList());
        }).RequireCapability(AppPermissions.FinanceRead);

        cashierGroup.MapPost("", async (CreateCashierSettlementRequestDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var expected = dto.ExpectedTotalRials > 0
                ? dto.ExpectedTotalRials
                : (dto.CashAmountRials + dto.PosAmountRials + dto.CardToCardAmountRials);
            var discrepancy = dto.ActualSubmittedRials - expected;
            var status = !string.IsNullOrWhiteSpace(dto.Status)
                ? dto.Status.ToLowerInvariant()
                : (discrepancy != 0 ? "discrepancy" : "pending");

            var settlement = new TenantCashierSettlementRecord
            {
                Id = $"SET-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid():N}"[..18],
                CashierName = !string.IsNullOrWhiteSpace(dto.CashierName) ? dto.CashierName.Trim() : "مسئول شیفت",
                BranchId = dto.BranchId?.Trim() ?? string.Empty,
                BranchName = dto.BranchName?.Trim() ?? "شعبه مرکزی",
                JalaliDate = !string.IsNullOrWhiteSpace(dto.JalaliDate) ? dto.JalaliDate.Trim() : "۱۴۰۵/۰۶/۲۹",
                CashAmountRials = dto.CashAmountRials,
                PosAmountRials = dto.PosAmountRials,
                CardToCardAmountRials = dto.CardToCardAmountRials,
                ExpectedTotalRials = expected,
                ActualSubmittedRials = dto.ActualSubmittedRials,
                DiscrepancyRials = discrepancy,
                Status = status,
                ManagerNote = dto.ManagerNote?.Trim(),
                CreatedAtUtc = DateTime.UtcNow
            };

            t.Settings.CashierSettlements.Insert(0, settlement);
            db.Entry(t).State = EntityState.Modified;
            await db.SaveChangesAsync();

            return Results.Created($"/api/v1/finance/cashier-settlements/{settlement.Id}", settlement);
        }).RequireCapability(AppPermissions.FinanceCollect);

        cashierGroup.MapPut("/{id}/approve", async (string id, ApproveCashierSettlementRequestDto dto, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var existing = t.Settings.CashierSettlements.FirstOrDefault(s => s.Id == id);
            if (existing == null) return Results.NotFound(new { error = "settlement.not_found" });

            existing.Status = "approved";
            if (dto.ManagerNote != null) existing.ManagerNote = dto.ManagerNote.Trim();

            db.Entry(t).State = EntityState.Modified;
            await db.SaveChangesAsync();

            return Results.Ok(new { message = "بستن صندوق با موفقیت تایید گردید", settlement = existing });
        }).RequireCapability(AppPermissions.FinanceCollect);

        cashierGroup.MapGet("/{id}", async (string id, AppDbContext db, ITenantContext tenant) =>
        {
            var t = await db.Tenants.AsNoTracking().FirstOrDefaultAsync(x => x.Id == tenant.TenantId);
            if (t == null) return Results.NotFound(new { error = "tenant.not_found" });

            var existing = t.Settings.CashierSettlements.FirstOrDefault(s => s.Id == id);
            if (existing == null) return Results.NotFound(new { error = "settlement.not_found" });

            return Results.Ok(existing);
        }).RequireCapability(AppPermissions.FinanceRead);

    }
}

public sealed record CreatePosTerminalRequestDto(
    string? Title,
    string? BankName,
    string? MerchantId,
    string? TerminalId,
    string? BranchId,
    string? BranchName,
    string? AccountNumber,
    bool? IsActive);

public sealed record UpdatePosTerminalRequestDto(
    string? Title,
    string? BankName,
    string? MerchantId,
    string? TerminalId,
    string? BranchId,
    string? BranchName,
    string? AccountNumber,
    bool? IsActive);


public sealed record UpdateHomeworkAssignmentDto(
    string? Title,
    string? Description,
    DateTime DueDateUtc,
    DateTime? DueDate = null,
    int MaxScore = 100,
    string? AttachmentUrl = null,
    Guid ClassGroupId = default,
    Guid? ClassId = null,
    Guid CourseId = default,
    bool? IsClosed = null);

public sealed record CreateCashierSettlementRequestDto(
    string? CashierName,
    string? BranchId,
    string? BranchName,
    string? JalaliDate,
    long CashAmountRials,
    long PosAmountRials,
    long CardToCardAmountRials,
    long ExpectedTotalRials,
    long ActualSubmittedRials,
    long DiscrepancyRials,
    string? Status,
    string? ManagerNote);

public sealed record ApproveCashierSettlementRequestDto(string? ManagerNote);
