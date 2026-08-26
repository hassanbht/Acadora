using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class RlsSecurityGuard
{
    public Result ValidateTenantAccess(Guid requestedTenantId, Guid currentTenantId)
    {
        if (requestedTenantId == Guid.Empty || currentTenantId == Guid.Empty)
        {
            return Error.Validation("rls.missing_tenant_id", "شناسه آموزشگاه برای اعتبارسنجی الزامی است");
        }

        if (requestedTenantId != currentTenantId)
        {
            return Error.Forbidden("rls.cross_tenant_violation", "دسترسی غیرمجاز: تلاش برای خواندن یا تغییر داده‌های آموزشگاه دیگر شناسایی و مسدود شد");
        }

        return Result.Success();
    }

    public string BuildTenantSessionSql(Guid tenantId)
    {
        return $"SET LOCAL app.current_tenant_id = '{tenantId}';";
    }
}
