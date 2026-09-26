using System.Text.Json;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Acadora.Infrastructure.Persistence;

/// <summary>
/// docs/09-SECURITY-MULTITENANCY.md: هر Write روی student, invoice, payment, attendance_record,
/// enrollment, user_role, setting باید در audit_log ثبت شود. قبلاً AuditLogEntry/جدول audit_log
/// وجود داشت و توسط چند endpoint خوانده می‌شد، ولی هیچ کجای کد چیزی در آن نمی‌نوشت — این Interceptor
/// آن نوشتن سیستماتیک را برای تمام موجودیت‌های حساس فراهم می‌کند (به‌جای فراخوانی دستی در هر endpoint).
/// </summary>
public sealed class AuditSaveChangesInterceptor : SaveChangesInterceptor
{
    private static readonly HashSet<Type> AuditedTypes =
    [
        typeof(Person),
        typeof(StudentProfile),
        typeof(Invoice),
        typeof(ManualPaymentReceipt),
        typeof(RefundRecord),
        typeof(AttendanceRecord),
        typeof(Enrollment),
        typeof(RegistrationApplication),
        typeof(CourseWaitlistEntry),
        typeof(Installment),
        typeof(PaymentTransaction),
        typeof(AppUser),
        typeof(AppRole),
        typeof(Tenant),
        typeof(StoredFileRecord) // Phase 2: upload / soft-delete of files is audited
    ];

    private readonly ITenantContext _tenantContext;
    private readonly IHttpContextAccessor _httpContextAccessor;

    public AuditSaveChangesInterceptor(ITenantContext tenantContext, IHttpContextAccessor httpContextAccessor)
    {
        _tenantContext = tenantContext;
        _httpContextAccessor = httpContextAccessor;
    }

    public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        if (eventData.Context is AppDbContext context)
        {
            AppendAuditEntries(context);
        }

        return base.SavingChangesAsync(eventData, result, cancellationToken);
    }

    public override InterceptionResult<int> SavingChanges(DbContextEventData eventData, InterceptionResult<int> result)
    {
        if (eventData.Context is AppDbContext context)
        {
            AppendAuditEntries(context);
        }

        return base.SavingChanges(eventData, result);
    }

    private void AppendAuditEntries(AppDbContext context)
    {
        var candidates = context.ChangeTracker.Entries()
            .Where(e => AuditedTypes.Contains(e.Entity.GetType())
                        && e.State is EntityState.Added or EntityState.Modified or EntityState.Deleted)
            .ToList();

        if (candidates.Count == 0)
            return;

        var httpContext = _httpContextAccessor.HttpContext;
        var clientIp = httpContext?.Connection.RemoteIpAddress?.ToString();
        var userAgent = httpContext?.Request.Headers.UserAgent.ToString();

        foreach (var entry in candidates)
        {
            var tenantId = entry.Property(nameof(Entity<Guid>.TenantId)).CurrentValue as Guid? ?? _tenantContext.TenantId;
            var entityId = entry.Property(nameof(Entity<Guid>.Id)).CurrentValue?.ToString() ?? string.Empty;

            var (actionType, oldValuesJson, newValuesJson) = entry.State switch
            {
                EntityState.Added => (AuditActionType.Create, (string?)null, SerializeScalarProperties(entry, useOriginal: false)),
                EntityState.Deleted => (AuditActionType.SoftDelete, SerializeScalarProperties(entry, useOriginal: true), (string?)null),
                _ => IsSoftDeleteTransition(entry)
                    ? (AuditActionType.SoftDelete, SerializeScalarProperties(entry, useOriginal: true), SerializeScalarProperties(entry, useOriginal: false))
                    : (AuditActionType.Update, SerializeScalarProperties(entry, useOriginal: true), SerializeScalarProperties(entry, useOriginal: false))
            };

            var auditEntry = AuditLogEntry.Create(
                tenantId,
                _tenantContext.UserId,
                _tenantContext.Username,
                action: entry.State.ToString(),
                entityName: entry.Entity.GetType().Name,
                entityId: entityId,
                oldValuesJson: oldValuesJson,
                newValuesJson: newValuesJson,
                clientIp: clientIp,
                actionType: actionType,
                userAgent: userAgent);

            context.Set<AuditLogEntry>().Add(auditEntry);
        }
    }

    private static bool IsSoftDeleteTransition(EntityEntry entry)
    {
        var deletedProp = entry.Properties.FirstOrDefault(p => p.Metadata.Name == nameof(Entity<Guid>.DeletedAtUtc));
        return deletedProp is { IsModified: true } && deletedProp.OriginalValue == null && deletedProp.CurrentValue != null;
    }

    private static string SerializeScalarProperties(EntityEntry entry, bool useOriginal)
    {
        var values = new Dictionary<string, string?>();
        foreach (var property in entry.Properties)
        {
            var value = useOriginal ? property.OriginalValue : property.CurrentValue;
            values[property.Metadata.Name] = value?.ToString();
        }

        return JsonSerializer.Serialize(values);
    }
}
