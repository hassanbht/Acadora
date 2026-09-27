using System.Security.Claims;
using System.Text.Json;
using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.Modules.Finance.Domain.Gateways;
using PaymentVerificationResult = Acadora.Modules.Finance.Domain.Gateways.PaymentVerificationResult;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Payments;

/// <summary>The gateways the online payment flow can use; resolved per request from server configuration only.</summary>
public sealed class PaymentGatewayRegistry
{
    public PaymentGatewayRegistry(PayPingPaymentGateway payPing, PayPingSandboxGateway sandbox, SizPayPaymentGateway sizPay, IConfiguration config, IPaymentCredentialProtector protector,
        IHostEnvironment environment)
    {
        LocalEnvironment = SecretsConfiguration.IsLocalEnvironment(environment);
        Environment = environment;
        PayPing = payPing;
        Sandbox = sandbox;
        SizPay = sizPay;
        Config = config;
        Protector = protector;
    }

    public PayPingPaymentGateway PayPing { get; }
    public PayPingSandboxGateway Sandbox { get; }
    public SizPayPaymentGateway SizPay { get; }
    public IConfiguration Config { get; }
    public IPaymentCredentialProtector Protector { get; }
    public IHostEnvironment Environment { get; }
    /// <summary>Development / Testing: the local sandbox and the demo tenant's server-wide credentials are allowed.</summary>
    public bool LocalEnvironment { get; }

    public string? PayPingApiKey => Config["PayPing:ApiKey"] ?? Config["PaymentGateway:PayPing:ApiKey"];

    /// <summary>Public base URL of this API (gateway return + SizPay start page). Never taken from the request.</summary>
    public string PublicBaseUrl => (Config["PaymentGateway:PublicBaseUrl"] ?? string.Empty).TrimEnd('/');

    /// <summary>
    /// Provider for a new attempt: <c>PaymentGateway:Provider</c> (SizPay | PayPing); otherwise SizPay when configured,
    /// else PayPing when it has a key. The local sandbox is used only in Development/Testing, when requested or when no
    /// real gateway is configured. Returns null when nothing usable is configured (503).
    /// </summary>
    public string? ResolveProvider(bool sandboxAllowed, string? requested)
    {
        if (sandboxAllowed && string.Equals(requested, "SANDBOX", StringComparison.OrdinalIgnoreCase)) return PayPingSandbox;
        var configured = Config["PaymentGateway:Provider"];
        var wantsSizPay = string.IsNullOrWhiteSpace(configured) || string.Equals(configured, SizPayPaymentGateway.Provider, StringComparison.OrdinalIgnoreCase);
        if (wantsSizPay && SizPay.IsConfigured) return SizPayPaymentGateway.Provider;
        var wantsPayPing = string.IsNullOrWhiteSpace(configured) || string.Equals(configured, PayPingProvider, StringComparison.OrdinalIgnoreCase);
        if (wantsPayPing)
        {
            // PayPing's own sandbox flag only matters when PayPing is the provider.
            var payPingSandbox = Config.GetValue<bool?>("PayPing:IsSandbox") ?? Config.GetValue<bool?>("PaymentGateway:PayPing:IsSandbox") ?? false;
            if (sandboxAllowed && payPingSandbox) return PayPingSandbox;
            if (!string.IsNullOrWhiteSpace(PayPingApiKey)) return PayPingProvider;
        }
        return sandboxAllowed ? PayPingSandbox : null;
    }

    public const string PayPingProvider = "PayPing";
    public const string PayPingSandbox = "PayPingSandbox";

    /// <summary>
    /// Phase 6 (§32) — server-wide credentials (appsettings / user-secrets) are a local-development convenience for the
    /// seeded demo tenant only. Every other tenant, and every tenant outside Development/Testing, uses exclusively its own
    /// <see cref="TenantPaymentConfig"/> row — there is no platform-wide fallback.
    /// </summary>
    public static bool AllowsServerCredentials(Guid tenantId, bool localEnvironment) =>
        localEnvironment && tenantId == DbSeeder.DemoTenantId;

    /// <summary>The tenant's active configuration for exactly this provider (never another provider's row).</summary>
    public static Task<TenantPaymentConfig?> ActiveConfigAsync(AppDbContext db, Guid tenantId, PaymentGatewayProvider provider, CancellationToken ct = default) =>
        db.TenantPaymentConfigs.IgnoreQueryFilters().AsNoTracking()
            .FirstOrDefaultAsync(c => c.TenantId == tenantId && c.Provider == provider && c.IsActive && c.DeletedAtUtc == null, ct);

    public ResolvedSizPayCredentials? SizPayCredentialsFor(TenantPaymentConfig? config, Guid tenantId, bool localEnvironment) =>
        config is { Provider: PaymentGatewayProvider.SizPay } && config.TenantId == tenantId
            ? config.GetSizPayCredentials(Protector)
            : AllowsServerCredentials(tenantId, localEnvironment) ? SizPay.Credentials : null;

    public string? PayPingApiKeyFor(TenantPaymentConfig? config, Guid tenantId, bool localEnvironment) =>
        config is { Provider: PaymentGatewayProvider.PayPing } && config.TenantId == tenantId
            ? config.GetPayPingApiKey(Protector)
            : AllowsServerCredentials(tenantId, localEnvironment) ? PayPingApiKey : null;
}

public sealed record InitiatePaymentCommand(Guid? InvoiceId, long AmountRials, string? Gateway, string? PayerMobile, string? IdempotencyKey);

/// <summary>
/// Phase 4 & Phase 5 — one online payment pipeline for every channel (admin, reception, student, guardian) and every gateway
/// (SizPay, PayPing, local sandbox) driven by tenant-owned gateway configuration:
/// <list type="number">
/// <item><b>Initiate:</b> the server decides invoice (scoped), amount (families: the amount due now; collectors: a
/// partial amount up to the remaining balance), gateway and return URL. The attempt row is persisted (Pending) under a
/// row lock on the invoice <i>before</i> the gateway is called; one live attempt per invoice at a time (15-minute
/// window) so concurrent attempts cannot overpay.</item>
/// <item><b>Verify / callback:</b> only a server-to-server gateway verification settles an attempt; callback fields
/// (amount, success flags, invoice ids) are never trusted. Settlement locks the attempt row and happens exactly once;
/// the invoice payment, the ledger credit and the registration reaction (<see cref="RegistrationWorkflow.OnInvoicePaymentRecordedAsync"/>)
/// commit together.</item>
/// </list>
/// </summary>
public static class OnlinePaymentService
{
    public static readonly TimeSpan PendingWindow = TimeSpan.FromMinutes(15);
    public const string InitiatePath = "/api/v1/finance/payments/initiate";
    public const string VerifyPath = "/api/v1/finance/payments/verify";
    public const string SizPayCallbackPath = "/api/v1/finance/payments/sizpay/callback";
    public const string SizPayStartPath = "/api/v1/finance/payments/sizpay/start";

    public static async Task<IResult> InitiateAsync(AppDbContext db, IAccessScope scope, ClaimsPrincipal user, ITenantContext tenant, IClock clock,
        PaymentGatewayRegistry gateways, bool sandboxAllowed, InitiatePaymentCommand dto, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(dto.IdempotencyKey) || dto.IdempotencyKey.Trim().Length > 128)
            return Error400("payment.idempotency_required", "ارسال کلید یکتایی (Idempotency-Key) برای تراکنش‌های مالی الزامی است");
        var key = dto.IdempotencyKey.Trim();
        var replay = await ReplayAsync(db, tenant.TenantId, key, InitiatePath, ct);
        if (replay != null) return replay;

        if (!dto.InvoiceId.HasValue || dto.InvoiceId.Value == Guid.Empty)
            return Error400("payment.invoice_required", "شناسه فاکتور برای پرداخت آنلاین الزامی است");
        var invoiceId = dto.InvoiceId.Value;
        if (!await scope.CanAccessInvoiceAsync(db, invoiceId, ct))
            return Json(404, "payment.invoice_not_found", "فاکتور یافت نشد");

        // P0: Per-Academy Gateway Resolution
        var tenantConfigs = await db.TenantPaymentConfigs
            .Where(c => c.TenantId == tenant.TenantId && c.IsActive)
            .ToListAsync(ct);

        TenantPaymentConfig? activeConfig = null;
        string? provider = null;

        if (sandboxAllowed && string.Equals(dto.Gateway, "SANDBOX", StringComparison.OrdinalIgnoreCase))
        {
            provider = PaymentGatewayRegistry.PayPingSandbox;
        }
        else if (tenantConfigs.Count > 0)
        {
            if (!string.IsNullOrWhiteSpace(dto.Gateway))
            {
                activeConfig = tenantConfigs.FirstOrDefault(c => string.Equals(c.Provider.ToString(), dto.Gateway, StringComparison.OrdinalIgnoreCase));
            }
            activeConfig ??= tenantConfigs.FirstOrDefault(c => c.Provider == PaymentGatewayProvider.SizPay)
                         ?? tenantConfigs.FirstOrDefault(c => c.Provider == PaymentGatewayProvider.PayPing)
                         ?? tenantConfigs.FirstOrDefault();

            if (activeConfig != null)
            {
                provider = activeConfig.Provider.ToString();
            }
        }
        else if (sandboxAllowed)
        {
            // Development/Testing only: no tenant row → local sandbox, or the server-wide gateway for the demo tenant
            // (credentials below). Production never gets here: a tenant without its own configuration gets 503.
            provider = gateways.ResolveProvider(sandboxAllowed, dto.Gateway);
        }

        if (provider == null)
            return Json(503, "payment.gateway_not_configured", "درگاه پرداخت آنلاین برای این آموزشگاه پیکربندی نشده است");
        if (activeConfig != null && PaymentEnvironmentPolicy.Check(gateways.Environment, gateways.Config, activeConfig.IsSandbox) is { } envError)
            return Json(503, envError.Code, envError.Message);
        if (provider != PaymentGatewayRegistry.PayPingSandbox && string.IsNullOrWhiteSpace(gateways.PublicBaseUrl))
            return Json(503, "payment.gateway_not_configured", "آدرس عمومی بازگشت از درگاه (PaymentGateway:PublicBaseUrl) پیکربندی نشده است");

        var now = clock.UtcNow;
        PaymentTransaction attempt;
        Invoice invoice;
        await using (var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null)
        {
            await RegistrationWorkflow.LockRowAsync(db, "invoice", invoiceId, ct);
            var loaded = await db.Invoices.Include(i => i.Installments).FirstOrDefaultAsync(i => i.Id == invoiceId, ct);
            if (loaded == null) return Json(404, "payment.invoice_not_found", "فاکتور یافت نشد");
            invoice = loaded;
            if (invoice.Status is InvoiceStatus.Cancelled or InvoiceStatus.Paid or InvoiceStatus.Draft or InvoiceStatus.Refunded || invoice.RemainingAmount.Rials <= 0)
                return Json(409, "payment.already_paid_or_not_payable", "این فاکتور قابل پرداخت نیست یا قبلاً تسویه شده است",
                    new { invoiceStatus = invoice.Status.ToString(), remainingRials = invoice.RemainingAmount.Rials });

            var contractBlock = await ContractBlocksPaymentAsync(db, invoice, ct);
            if (contractBlock != null) return contractBlock;

            // One live attempt per invoice: stale ones expire; a fresh one blocks a parallel attempt (no overpayment).
            var pending = await db.PaymentTransactions.Where(t => t.InvoiceId == invoice.Id && t.Status == PaymentStatus.Pending).ToListAsync(ct);
            foreach (var stale in pending.Where(t => t.CreatedAtUtc <= now - PendingWindow)) stale.Expire();
            var live = pending.FirstOrDefault(t => t.Status == PaymentStatus.Pending);
            if (live != null)
            {
                await db.SaveChangesAsync(ct);
                if (tx != null) await tx.CommitAsync(ct);
                return Json(409, "payment.pending_exists", "یک پرداخت دیگر برای این فاکتور در جریان است؛ نتیجه آن را بررسی کنید یا چند دقیقه بعد دوباره تلاش کنید",
                    new { paymentCode = live.PaymentCode, transactionId = live.Id, expiresAtUtc = live.CreatedAtUtc + PendingWindow });
            }

            var amount = AmountToCharge(invoice, dto.AmountRials, IsCollector(user));
            var created = PaymentTransaction.Initiate(tenant.TenantId, invoice.Id, amount, key, gateway: provider);
            if (created.IsFailure) return Error400(created.Error.Code, created.Error.Message);
            attempt = created.Value;
            db.PaymentTransactions.Add(attempt);
            try
            {
                await db.SaveChangesAsync(ct);
                if (tx != null) await tx.CommitAsync(ct);
            }
            catch (DbUpdateException)
            {
                // Same Idempotency-Key raced in: answer with the attempt that won.
                if (tx != null) await tx.RollbackAsync(ct);
                db.ChangeTracker.Clear();
                var winner = await db.PaymentTransactions.AsNoTracking().FirstOrDefaultAsync(t => t.IdempotencyKey == key, ct);
                return winner == null
                    ? Json(409, "payment.idempotency_conflict", "این درخواست هم‌زمان ثبت شد؛ دوباره بررسی کنید")
                    : Results.Ok(StartResponse(winner, gateways, redirectUrl: null));
            }
        }

        // Gateway call outside the lock; the attempt already exists, so a crash here leaves an expiring Pending row.
        var meta = new PaymentMetadata(invoice.Id, invoice.StudentPersonId, dto.PayerMobile, $"پرداخت فاکتور {invoice.InvoiceNumber}", attempt.Id.ToString());

        Result<PaymentIntentResult> intent;
        if (provider == SizPayPaymentGateway.Provider)
        {
            var credentials = gateways.SizPayCredentialsFor(activeConfig, tenant.TenantId, sandboxAllowed);

            if (credentials == null)
            {
                attempt.MarkFailed("sizpay.gateway_not_configured");
                await db.SaveChangesAsync(ct);
                return Json(503, "payment.gateway_not_configured", "اطلاعات درگاه سیزپی برای این آموزشگاه ناقص یا پیکربندی نشده است");
            }

            var cb = $"{gateways.PublicBaseUrl}{SizPayCallbackPath}?orderId={attempt.Id}";
            intent = await gateways.SizPay.CreatePaymentIntentAsync(attempt.Amount, cb, meta, credentials, ct);
        }
        else if (provider == PaymentGatewayRegistry.PayPingProvider)
        {
            var apiKey = gateways.PayPingApiKeyFor(activeConfig, tenant.TenantId, sandboxAllowed);

            if (string.IsNullOrWhiteSpace(apiKey))
            {
                attempt.MarkFailed("payping.gateway_not_configured");
                await db.SaveChangesAsync(ct);
                return Json(503, "payment.gateway_not_configured", "کلید درگاه پی‌پینگ برای این آموزشگاه تنظیم نشده است");
            }

            var cb = gateways.Config["PaymentGateway:CallbackUrl"] ?? $"{gateways.PublicBaseUrl}/api/v1/finance/payments/callback";
            intent = await gateways.PayPing.CreatePaymentIntentAsync(attempt.Amount, cb, meta, apiKey, activeConfig?.IsSandbox ?? false, ct);
        }
        else
        {
            intent = await gateways.Sandbox.CreatePaymentIntentAsync(attempt.Amount, "/api/v1/finance/payments/callback", meta, "SANDBOX", true, ct);
        }
        if (intent.IsFailure)
        {
            attempt.MarkFailed(intent.Error.Code);
            await db.SaveChangesAsync(ct);
            return Json(502, "payment.gateway_error", intent.Error.Message);
        }
        var code = intent.Value.PaymentCode ?? intent.Value.Authority;
        attempt.SetAuthority(intent.Value.Authority, code);
        var redirect = provider == SizPayPaymentGateway.Provider
            ? $"{gateways.PublicBaseUrl}{SizPayStartPath}?token={Uri.EscapeDataString(code)}"
            : intent.Value.RedirectUrl;
        var response = StartResponse(attempt, gateways, redirect);
        db.IdempotencyRecords.Add(new IdempotencyRecord
        {
            TenantId = tenant.TenantId, IdempotencyKey = key, RequestPath = InitiatePath, StatusCode = 200,
            ResponseBody = JsonSerializer.Serialize(response), CreatedAtUtc = now
        });
        await db.SaveChangesAsync(ct);
        return Results.Ok(response);
    }

    /// <summary>
    /// Authenticated verify (the app returns from the gateway). PayPing/sandbox: verifies with the gateway now. SizPay:
    /// settlement needs the gateway's return first (it carries the result); before that the attempt is reported as
    /// Pending instead of being failed prematurely.
    /// </summary>
    public static async Task<IResult> VerifyAsync(AppDbContext db, IAccessScope scope, ITenantContext tenant, IClock clock, PaymentGatewayRegistry gateways,
        bool sandboxAllowed, string? paymentCode, string? refId, string? idempotencyKey, Func<Guid, string, object, Task> dispatchWebhook, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(paymentCode))
            return Error400("payment.missing_code", "شناسه یا کد پرداخت الزامی است");
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var replay = await ReplayAsync(db, tenant.TenantId, idempotencyKey.Trim(), VerifyPath, ct);
            if (replay != null) return replay;
        }
        var attempt = await db.PaymentTransactions.FirstOrDefaultAsync(t => t.PaymentCode == paymentCode || t.Authority == paymentCode, ct);
        if (attempt == null || !await scope.CanAccessInvoiceAsync(db, attempt.InvoiceId, ct))
            return Json(404, "payment.transaction_not_found", "تراکنش پرداخت یافت نشد");

        if (attempt.Status == PaymentStatus.Verified)
            return Results.Ok(await StatusAsync(db, attempt, "payment.already_processed", ct));
        if (attempt.GatewayProvider == PaymentGatewayRegistry.PayPingSandbox && !sandboxAllowed)
            return Error400("payment.sandbox_not_allowed", "تراکنش آزمایشی در این محیط قابل تأیید نیست");

        if (attempt.GatewayProvider == SizPayPaymentGateway.Provider && attempt.GatewayCallbackAtUtc == null)
        {
            if (attempt.Status == PaymentStatus.Pending && attempt.CreatedAtUtc <= clock.UtcNow - PendingWindow)
            {
                attempt.Expire();
                await db.SaveChangesAsync(ct);
            }
            return Results.Json(await StatusAsync(db, attempt, null, ct), statusCode: StatusCodes.Status202Accepted);
        }
        if (attempt.Status == PaymentStatus.Failed || attempt.Status == PaymentStatus.Cancelled && attempt.GatewayProvider == SizPayPaymentGateway.Provider)
            return Results.Json(await StatusAsync(db, attempt, "payment.failed", ct), statusCode: StatusCodes.Status402PaymentRequired);

        var verification = await VerifyWithGatewayAsync(db, gateways, attempt, refId, ct);
        if (verification.IsFailure)
            return Json(502, "payment.gateway_unreachable", verification.Error.Message); // stays Pending; retry later
        if (!verification.Value.IsSuccess)
        {
            attempt.MarkFailed(verification.Value.ErrorMessage ?? "verification_failed");
            await db.SaveChangesAsync(ct);
            return Results.Json(await StatusAsync(db, attempt, "payment.failed", ct), statusCode: StatusCodes.Status402PaymentRequired);
        }

        var settled = await SettleAsync(db, attempt.Id, verification.Value, tenant.UserId, clock.UtcNow, dispatchWebhook, ct);
        var result = await StatusAsync(db, settled, null, ct);
        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            db.IdempotencyRecords.Add(new IdempotencyRecord
            {
                TenantId = tenant.TenantId, IdempotencyKey = idempotencyKey.Trim(), RequestPath = VerifyPath, StatusCode = 200,
                ResponseBody = JsonSerializer.Serialize(result), CreatedAtUtc = clock.UtcNow
            });
            try { await db.SaveChangesAsync(ct); } catch (DbUpdateException) { /* a concurrent replay stored it first */ }
        }
        return Results.Ok(result);
    }

    /// <summary>
    /// SizPay return (anonymous browser POST). The posted Token + OrderID must match an attempt this server created;
    /// the result is then taken only from the server-to-server Confirm (amount and order are re-checked there).
    /// Repeated callbacks for the same attempt are harmless (settlement is idempotent).
    /// </summary>
    public static async Task<(PaymentTransaction? Attempt, string Outcome)> HandleSizPayCallbackAsync(AppDbContext db, TenantContext tenantContext, IClock clock,
        PaymentGatewayRegistry gateways, string? token, string? orderId, int? resCod, Func<Guid, string, object, Task> dispatchWebhook, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(token))
            return (null, "invalid");

        PaymentTransaction? attempt = null;
        if (!string.IsNullOrWhiteSpace(orderId))
        {
            if (Guid.TryParse(orderId, out var attemptId))
            {
                attempt = await db.PaymentTransactions.IgnoreQueryFilters()
                    .FirstOrDefaultAsync(t => t.Id == attemptId && t.PaymentCode == token && t.DeletedAtUtc == null && t.GatewayProvider == SizPayPaymentGateway.Provider, ct);
            }
            if (attempt == null) return (null, "invalid");
        }
        else
        {
            attempt = await db.PaymentTransactions.IgnoreQueryFilters()
                .FirstOrDefaultAsync(t => t.PaymentCode == token && t.DeletedAtUtc == null && t.GatewayProvider == SizPayPaymentGateway.Provider, ct);
        }
        if (attempt == null) return (null, "invalid");

        // From here on the request works inside the attempt's tenant (query filters + RLS tenant).
        tenantContext.TenantId = attempt.TenantId;
        attempt.RecordGatewayCallback(clock.UtcNow);
        if (attempt.Status == PaymentStatus.Verified)
        {
            await db.SaveChangesAsync(ct);
            return (attempt, "succeeded");
        }
        if (resCod != 0)
        {
            attempt.MarkFailed($"sizpay_rescod_{resCod}");
            await db.SaveChangesAsync(ct);
            return (attempt, "failed");
        }
        await db.SaveChangesAsync(ct);
        var verification = await VerifyWithGatewayAsync(db, gateways, attempt, null, ct);
        if (verification.IsFailure) return (attempt, "pending");
        if (!verification.Value.IsSuccess)
        {
            attempt.MarkFailed(verification.Value.ErrorMessage ?? "verification_failed");
            await db.SaveChangesAsync(ct);
            return (attempt, "failed");
        }
        var settled = await SettleAsync(db, attempt.Id, verification.Value, null, clock.UtcNow, dispatchWebhook, ct);
        return (settled, settled.Status == PaymentStatus.Verified ? "succeeded" : "failed");
    }

    /// <summary>
    /// The single settlement: attempt row locked and re-read; if still unsettled → Verified + invoice payment + ledger
    /// credit + registration reaction, all in one transaction. A second caller finds it Verified and changes nothing.
    /// </summary>
    public static async Task<PaymentTransaction> SettleAsync(AppDbContext db, Guid attemptId, PaymentVerificationResult verification, Guid? actorUserId,
        DateTime utcNow, Func<Guid, string, object, Task> dispatchWebhook, CancellationToken ct = default)
    {
        Invoice? invoice = null;
        PaymentTransaction attempt;
        await using (var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null)
        {
            await RegistrationWorkflow.LockRowAsync(db, "payment_transaction", attemptId, ct);
            attempt = await db.PaymentTransactions.FirstAsync(t => t.Id == attemptId, ct);
            await db.Entry(attempt).ReloadAsync(ct);
            if (attempt.Status == PaymentStatus.Verified) return attempt;
            attempt.Verify(verification.TrackingCode, verification.ReferenceId, verification.CardNumberMasked);
            invoice = await db.Invoices.FirstOrDefaultAsync(i => i.Id == attempt.InvoiceId, ct);
            if (invoice != null)
            {
                var recorded = invoice.RecordPayment(attempt.Amount, utcNow);
                if (recorded.IsSuccess)
                {
                    var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId, ct);
                    account?.RecordTransaction(LedgerEntryType.Credit, attempt.Amount, LedgerCategory.Payment,
                        $"پرداخت آنلاین {attempt.GatewayProvider} (کد رهگیری: {verification.TrackingCode})", "PaymentTransaction", attempt.Id);
                    await RegistrationWorkflow.OnInvoicePaymentRecordedAsync(db, invoice, actorUserId, utcNow, ct);
                }
                else
                {
                    // Money was captured for an invoice that can no longer take it (e.g. cancelled meanwhile): keep the
                    // captured attempt and raise a finance event so the amount is refunded by a person.
                    db.OutboxMessages.Add(new OutboxMessage
                    {
                        TenantId = attempt.TenantId, EventType = "payment.captured_unapplied", OccurredAtUtc = utcNow,
                        Payload = JsonSerializer.Serialize(new { transactionId = attempt.Id, invoiceId = attempt.InvoiceId, amountRials = attempt.Amount.Rials })
                    });
                }
            }
            await db.SaveChangesAsync(ct);
            if (tx != null) await tx.CommitAsync(ct);
        }
        if (invoice?.Status == InvoiceStatus.Paid)
            await dispatchWebhook(attempt.TenantId, "invoice.paid", new
            {
                invoiceId = invoice.Id, paidAmountTomans = attempt.Amount.ToTomans(), trackingCode = attempt.TrackingCode,
                gateway = attempt.GatewayProvider, paidAtUtc = utcNow
            });
        return attempt;
    }

    /// <summary>Server-side payment view for the app (never computed on the client).</summary>
    public static async Task<object> StatusAsync(AppDbContext db, PaymentTransaction attempt, string? code, CancellationToken ct = default)
    {
        var invoice = await db.Invoices.AsNoTracking().FirstOrDefaultAsync(i => i.Id == attempt.InvoiceId, ct);
        RegistrationApplication? registration = invoice?.RegistrationId is { } rid
            ? await db.Registrations.AsNoTracking().FirstOrDefaultAsync(r => r.Id == rid, ct)
            : null;
        var state = attempt.Status switch
        {
            PaymentStatus.Verified => "PaymentSucceeded",
            PaymentStatus.Failed => "PaymentFailed",
            PaymentStatus.Cancelled => "PaymentExpired",
            _ => "PaymentPending"
        };
        return new
        {
            isSuccess = attempt.Status == PaymentStatus.Verified,
            code,
            // Clients map non-2xx bodies by "error": failed → payment.failed (402); success replays carry no error.
            error = attempt.Status == PaymentStatus.Verified ? null : code,
            paymentState = state,
            status = attempt.Status.ToString(),
            transactionId = attempt.Id,
            paymentCode = attempt.PaymentCode,
            gateway = attempt.GatewayProvider,
            amountRials = attempt.Amount.Rials,
            paidAmountTomans = attempt.Status == PaymentStatus.Verified ? attempt.Amount.ToTomans() : 0,
            trackingCode = attempt.TrackingCode,
            referenceId = attempt.ReferenceId,
            cardNumberMasked = attempt.CardNumberMasked,
            invoiceId = attempt.InvoiceId,
            invoiceStatus = invoice?.Status.ToString(),
            invoiceRemainingRials = invoice?.RemainingAmount.Rials,
            registrationId = registration?.Id,
            registrationStatus = registration?.Status.ToString(),
            enrollmentId = registration?.EnrollmentId
        };
    }

    private static async Task<Result<PaymentVerificationResult>> VerifyWithGatewayAsync(AppDbContext db, PaymentGatewayRegistry gateways, PaymentTransaction attempt, string? refId, CancellationToken ct)
    {
        var code = attempt.PaymentCode ?? attempt.Authority ?? string.Empty;
        var tenantId = attempt.TenantId;

        // Phase 6 (§32): verify with the attempt tenant's own configuration for the attempt's provider — never another
        // provider's row and never the server-wide credentials (except the demo tenant in Development/Testing).
        if (attempt.GatewayProvider == SizPayPaymentGateway.Provider)
        {
            var sizPayConfig = await PaymentGatewayRegistry.ActiveConfigAsync(db, tenantId, PaymentGatewayProvider.SizPay, ct);
            var resolvedSizPay = gateways.SizPayCredentialsFor(sizPayConfig, tenantId, gateways.LocalEnvironment);
            return await gateways.SizPay.VerifyPaymentAsync(code, attempt.Amount, resolvedSizPay, attempt.Id.ToString(), ct);
        }

        if (attempt.GatewayProvider == PaymentGatewayRegistry.PayPingSandbox)
        {
            if (!gateways.LocalEnvironment)
                return Error.Failure("payment.sandbox_not_allowed", "تراکنش آزمایشی در این محیط قابل تأیید نیست");
            return await gateways.Sandbox.VerifyPaymentAsync(code, attempt.Amount, "SANDBOX", refId, true, ct);
        }

        var payPingConfig = await PaymentGatewayRegistry.ActiveConfigAsync(db, tenantId, PaymentGatewayProvider.PayPing, ct);
        var apiKey = gateways.PayPingApiKeyFor(payPingConfig, tenantId, gateways.LocalEnvironment);
        if (string.IsNullOrWhiteSpace(apiKey))
            return Error.Failure("payment.gateway_not_configured", "درگاه پرداخت آنلاین پیکربندی نشده است");
        // Same environment as the initiation (the tenant's own sandbox flag), not a hard-coded production call.
        return await gateways.PayPing.VerifyPaymentAsync(code, attempt.Amount, apiKey, refId, payPingConfig?.IsSandbox ?? false, ct);
    }

    /// <summary>
    /// Families pay what is due now (next open installment, else the remaining balance). Collectors (finance.collect)
    /// may take a partial amount up to the remaining balance. Never more than the remaining balance.
    /// </summary>
    public static Money AmountToCharge(Invoice invoice, long requestedRials, bool isCollector)
    {
        var remaining = invoice.RemainingAmount;
        if (isCollector && requestedRials > 0 && requestedRials <= remaining.Rials) return Money.FromRials(requestedRials);
        var nextInstallment = invoice.Installments.OrderBy(i => i.InstallmentNumber).FirstOrDefault(i => i.PaidAmount < i.Amount);
        if (nextInstallment != null)
        {
            var due = nextInstallment.Amount - nextInstallment.PaidAmount;
            return due < remaining ? due : remaining;
        }
        return remaining;
    }

    private static bool IsCollector(ClaimsPrincipal user) => RegistrationWorkflow.HasPermission(user, AppPermissions.FinanceCollect);

    /// <summary>Phase 4 contract rule: a registration whose contract is unsigned cannot be paid online (sign first).</summary>
    private static async Task<IResult?> ContractBlocksPaymentAsync(AppDbContext db, Invoice invoice, CancellationToken ct)
    {
        if (!invoice.RegistrationId.HasValue) return null;
        var contractId = await db.Registrations.Where(r => r.Id == invoice.RegistrationId.Value).Select(r => r.ContractId).FirstOrDefaultAsync(ct);
        if (!contractId.HasValue) return null;
        var status = await db.DigitalEnrollmentContracts.Where(c => c.Id == contractId.Value).Select(c => (ContractStatus?)c.Status).FirstOrDefaultAsync(ct);
        return status is ContractStatus.PendingSignature or ContractStatus.Declined
            ? Json(409, "contract.signature_required", "ابتدا قرارداد ثبت‌نام را امضا کنید", new { contractId })
            : null;
    }

    private static object StartResponse(PaymentTransaction attempt, PaymentGatewayRegistry gateways, string? redirectUrl) => new
    {
        transactionId = attempt.Id,
        paymentCode = attempt.PaymentCode,
        authority = attempt.Authority,
        redirectUrl,
        amountRials = attempt.Amount.Rials,
        amountTomans = attempt.Amount.ToTomans(),
        gateway = attempt.GatewayProvider,
        idempotencyKey = attempt.IdempotencyKey,
        paymentState = "PaymentPending",
        expiresAtUtc = attempt.CreatedAtUtc + PendingWindow
    };

    private static async Task<IResult?> ReplayAsync(AppDbContext db, Guid tenantId, string key, string path, CancellationToken ct)
    {
        var record = await db.IdempotencyRecords.AsNoTracking().FirstOrDefaultAsync(r => r.TenantId == tenantId && r.IdempotencyKey == key, ct);
        if (record == null) return null;
        if (!string.Equals(record.RequestPath, path, StringComparison.Ordinal))
            return Json(409, "payment.idempotency_conflict", "این Idempotency-Key قبلاً برای درخواست دیگری استفاده شده است");
        return Results.Content(record.ResponseBody, "application/json", statusCode: record.StatusCode);
    }

    private static IResult Error400(string code, string message) => Json(400, code, message);

    public static IResult Json(int status, string code, string message, object? details = null) =>
        Results.Json(new { isSuccess = false, error = code, message, details }, statusCode: status);
}
