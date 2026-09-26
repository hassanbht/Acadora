using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Payments;

/// <summary>
/// Refund command (Phase 4). The invoice decides everything; <c>BillingAccountId</c>/<c>StudentPersonId</c> are optional
/// consistency checks only, and there is no client-supplied approver any more (the approver is the caller).
/// </summary>
public sealed record CreateRefundRequestDto(
    Guid InvoiceId,
    long AmountRials,
    string? Reason,
    Guid? PaymentTransactionId = null,
    Guid? BillingAccountId = null,
    Guid? StudentPersonId = null,
    string? IdempotencyKey = null);

/// <summary>
/// Phase 4 — refund accounting (docs/registration-domain-decision.md §16):
/// <list type="bullet">
/// <item><b>Model:</b> net paid (<c>Invoice.PaidAmount</c>) = captured payments − refunds; <c>Invoice.RefundedAmount</c> keeps the
/// total. A refund is an append-only event: a <c>RefundRecord</c> + a ledger <b>debit</b> (category Refund) on the invoice's
/// billing account. Payments and invoices are never deleted or rewritten.</item>
/// <item><b>Limits (checked atomically under a row lock on the invoice):</b> amount &gt; 0; amount ≤ invoice net paid; with a
/// payment reference, amount ≤ that verified payment minus what was already refunded against it. Draft/cancelled invoices and
/// unverified/deleted payments are not refundable.</item>
/// <item><b>Idempotency:</b> Idempotency-Key required; the same key and body replays the first result, another body is 409.</item>
/// <item><b>Separation:</b> a refund never cancels the registration or the enrollment and never releases the seat — those
/// stay separate, explicit actions (cancel registration / drop enrollment).</item>
/// <item><b>Authorization:</b> capability <c>finance.refund</c> (Accountant / Owner by default) + the invoice's financial scope.</item>
/// </list>
/// </summary>
public static class RefundService
{
    public static async Task<IResult> CreateAsync(AppDbContext db, IAccessScope scope, ITenantContext tenant, IClock clock, Guid? callerPersonId,
        string? idempotencyHeader, CreateRefundRequestDto dto, Func<Guid, string, object, Task> dispatchWebhook, CancellationToken ct = default)
    {
        var key = (idempotencyHeader ?? dto.IdempotencyKey)?.Trim();
        if (string.IsNullOrWhiteSpace(key) || key.Length > 128)
            return Json(400, "refund.idempotency_required", "ارسال کلید یکتایی (Idempotency-Key) برای استرداد الزامی است");
        if (dto.InvoiceId == Guid.Empty)
            return Json(400, "refund.invoice_required", "فاکتور الزامی است");
        if (dto.AmountRials <= 0)
            return Json(400, "refund.amount_invalid", "مبلغ استرداد باید بیشتر از صفر باشد");
        if (string.IsNullOrWhiteSpace(dto.Reason) || dto.Reason.Trim().Length < 3)
            return Json(400, "refund.reason_required", "علت استرداد الزامی است");
        var userId = tenant.UserId ?? Guid.Empty;
        var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new { dto.InvoiceId, dto.AmountRials, reason = dto.Reason.Trim(), dto.PaymentTransactionId, userId }))));

        var replay = await ReplayAsync(db, key, hash, userId, ct);
        if (replay != null) return replay;

        if (!await scope.CanAccessInvoiceAsync(db, dto.InvoiceId, ct))
            return Json(404, "refund.invoice_not_found", "فاکتور یافت نشد");

        var amount = Money.FromRials(dto.AmountRials);
        var now = clock.UtcNow;
        RefundRecord refund;
        Invoice invoice;
        await using (var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null)
        {
            try
            {
                await RegistrationWorkflow.LockRowAsync(db, "invoice", dto.InvoiceId, ct);
                var loaded = await db.Invoices.FirstOrDefaultAsync(i => i.Id == dto.InvoiceId, ct);
                if (loaded == null) return Json(404, "refund.invoice_not_found", "فاکتور یافت نشد");
                invoice = loaded;
                await db.Entry(invoice).ReloadAsync(ct);
                if ((dto.BillingAccountId.HasValue && dto.BillingAccountId != invoice.BillingAccountId)
                    || (dto.StudentPersonId.HasValue && dto.StudentPersonId != invoice.StudentPersonId))
                    return Json(422, "refund.invoice_mismatch", "حساب یا هنرجوی ارسال‌شده با فاکتور مطابقت ندارد");

                if (dto.PaymentTransactionId.HasValue)
                {
                    var payment = await db.PaymentTransactions.FirstOrDefaultAsync(t => t.Id == dto.PaymentTransactionId.Value, ct);
                    if (payment == null || payment.InvoiceId != invoice.Id || payment.Status != PaymentStatus.Verified)
                        return Json(409, "refund.invalid_refund", "این پرداخت تأییدشده و متعلق به این فاکتور نیست یا حذف شده است");
                    var refundedOnPayment = await db.RefundRecords.Where(r => r.PaymentTransactionId == payment.Id && r.Status == RefundStatus.Completed)
                        .Select(r => r.Amount).ToListAsync(ct);
                    var already = refundedOnPayment.Aggregate(Money.Zero, (a, b) => a + b);
                    if (already + amount > payment.Amount)
                        return Json(409, "refund.limit_exceeded", "مبلغ استرداد از مبلغ قابل استرداد این پرداخت بیشتر است",
                            new { refundableRials = payment.Amount.Rials - already.Rials });
                }

                var refunded = invoice.RecordRefund(amount, now);
                if (refunded.IsFailure)
                    return Json(409, refunded.Error.Code, refunded.Error.Message, new { refundableRials = invoice.PaidAmount.Rials });

                var created = RefundRecord.Create(tenant.TenantId, invoice.Id, invoice.BillingAccountId, invoice.StudentPersonId, amount, dto.Reason.Trim(),
                    callerPersonId ?? Guid.Empty, Guid.NewGuid(), dto.PaymentTransactionId, key, hash, userId);
                if (created.IsFailure) return Json(400, created.Error.Code, created.Error.Message);
                refund = created.Value;

                var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId, ct);
                if (account == null) return Json(409, "refund.account_missing", "حساب مالی فاکتور یافت نشد");
                Result ledger;
                try
                {
                    ledger = account.RecordTransaction(LedgerEntryType.Debit, amount, LedgerCategory.Refund,
                        $"استرداد وجه فاکتور {invoice.InvoiceNumber} — {refund.Reason}", "RefundRecord", refund.Id, refund.CorrelationId);
                }
                catch (InvalidOperationException)
                {
                    // The account ledger never goes negative; a mismatch means a payment path did not credit the ledger.
                    return Json(409, "refund.ledger_inconsistent", "موجودی دفتر حساب با پرداخت‌های فاکتور هم‌خوان نیست؛ ابتدا حساب را تطبیق دهید");
                }
                if (ledger.IsFailure) return Json(409, ledger.Error.Code, ledger.Error.Message);

                db.RefundRecords.Add(refund);
                if (invoice.RegistrationId.HasValue)
                {
                    var registration = await db.Registrations.FirstOrDefaultAsync(r => r.Id == invoice.RegistrationId.Value, ct);
                    registration?.RecordEvent(userId, now, $"refund_recorded:{amount.Rials}");
                }
                await db.SaveChangesAsync(ct);
                if (tx != null) await tx.CommitAsync(ct);
            }
            catch (DbUpdateException)
            {
                if (tx != null) await tx.RollbackAsync(ct);
                db.ChangeTracker.Clear();
                var again = await ReplayAsync(db, key, hash, userId, ct);
                return again ?? Json(409, "refund.concurrent", "استرداد هم‌زمان دیگری ثبت شد؛ دوباره بررسی کنید");
            }
        }

        await dispatchWebhook(tenant.TenantId, "refund.issued", new
        {
            refundId = refund.Id, invoiceId = invoice.Id, studentPersonId = invoice.StudentPersonId, amountTomans = amount.ToTomans(), reason = refund.Reason
        });
        return Results.Ok(Response(refund, invoice));
    }

    private static async Task<IResult?> ReplayAsync(AppDbContext db, string key, string hash, Guid userId, CancellationToken ct)
    {
        var existing = await db.RefundRecords.AsNoTracking().FirstOrDefaultAsync(r => r.IdempotencyKey == key, ct);
        if (existing == null) return null;
        if (existing.RequestHash != hash || existing.CreatedByUserId != userId)
            return Json(409, "refund.idempotency_conflict", "این Idempotency-Key قبلاً برای استرداد دیگری استفاده شده است");
        var invoice = await db.Invoices.AsNoTracking().FirstAsync(i => i.Id == existing.InvoiceId, ct);
        return Results.Ok(Response(existing, invoice));
    }

    private static object Response(RefundRecord refund, Invoice invoice) => new
    {
        id = refund.Id,
        invoiceId = invoice.Id,
        paymentTransactionId = refund.PaymentTransactionId,
        amountRials = refund.Amount.Rials,
        amountTomans = refund.Amount.ToTomans(),
        correlationId = refund.CorrelationId,
        status = refund.Status.ToString(),
        invoice = new
        {
            status = invoice.Status.ToString(),
            totalRials = invoice.TotalAmount.Rials,
            netPaidRials = invoice.PaidAmount.Rials,
            refundedRials = invoice.RefundedAmount.Rials,
            remainingRials = invoice.RemainingAmount.Rials
        },
        message = "استرداد ثبت شد و سند بدهکار در دفتر حساب درج گردید"
    };

    private static IResult Json(int status, string code, string message, object? details = null) =>
        Results.Json(new { error = code, message, details }, statusCode: status);
}
