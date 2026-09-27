using Acadora.Api.Security;
using Acadora.SharedKernel;

namespace Acadora.Api.Payments;

/// <summary>
/// Phase 7 (§16): a deployment may only talk to the payment environment that matches it.
/// <list type="bullet">
/// <item>Production never uses a tenant configuration flagged <c>IsSandbox</c> — a sandbox verification must not settle a
/// real invoice.</item>
/// <item>Any other non-local environment (Staging, Pilot rehearsal, …) never uses a live configuration unless
/// <c>PaymentGateway:AllowLiveTransactions=true</c> is set deliberately, so a staging deployment cannot charge a real
/// customer by accident.</item>
/// <item>Development / Testing are unrestricted (local sandbox, fake servers).</item>
/// </list>
/// </summary>
public static class PaymentEnvironmentPolicy
{
    public const string AllowLiveSetting = "PaymentGateway:AllowLiveTransactions";

    public static Error? Check(IHostEnvironment environment, IConfiguration configuration, bool isSandboxConfig)
    {
        if (SecretsConfiguration.IsLocalEnvironment(environment)) return null;

        if (environment.IsProduction())
        {
            return isSandboxConfig
                ? Error.Conflict("payment.sandbox_config_in_production", "پیکربندی آزمایشی (Sandbox) درگاه در محیط عملیاتی مجاز نیست")
                : null;
        }

        return !isSandboxConfig && !configuration.GetValue<bool>(AllowLiveSetting)
            ? Error.Conflict("payment.live_config_outside_production", "استفاده از درگاه واقعی در این محیط غیرعملیاتی مجاز نیست")
            : null;
    }
}
