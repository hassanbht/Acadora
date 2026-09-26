using Acadora.Api.Registration;
using Acadora.Api.Security;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Payments;

/// <summary>
/// Phase 4: one implementation for the two staff "pay installment at the counter" endpoints. Before, one paid the full
/// installment again even when already paid and skipped the ledger; the other accepted any amount (overpayment) and a
/// replayed key returned HTTP 500. Now: Idempotency-Key required (replay = same result), installment and invoice
/// row-locked, amount ≤ what is still due on the installment, invoice payment + ledger credit + registration reaction
/// in one transaction.
/// </summary>
public static class CounterInstallmentPayment
{
    public static async Task<IResult> PayAsync(AppDbContext db, IAccessScope scope, ITenantContext tenant, IClock clock, Guid installmentId,
        long requestedRials, string? idempotencyKey, Func<Guid, string, object, Task> dispatchWebhook, CancellationToken ct = default)
    {
        var key = idempotencyKey?.Trim();
        if (string.IsNullOrWhiteSpace(key) || key.Length > 128)
            return Json(400, "payment.idempotency_required", "ارسال کلید یکتایی (Idempotency-Key) برای ثبت پرداخت الزامی است");
        var installmentRow = await db.Installments.AsNoTracking().FirstOrDefaultAsync(i => i.Id == installmentId, ct);
        if (installmentRow == null || !await scope.CanAccessInvoiceAsync(db, installmentRow.InvoiceId, ct))
            return Json(404, "installment.not_found", "قسط یافت نشد");

        var replay = await db.PaymentTransactions.AsNoTracking().FirstOrDefaultAsync(t => t.IdempotencyKey == key, ct);
        if (replay != null)
            return replay.InvoiceId == installmentRow.InvoiceId
                ? Results.Ok(await ResponseAsync(db, installmentId, replay, ct))
                : Json(409, "payment.idempotency_conflict", "این Idempotency-Key قبلاً برای پرداخت دیگری استفاده شده است");

        var now = clock.UtcNow;
        Installment installment;
        Invoice invoice;
        PaymentTransaction payment;
        await using (var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null)
        {
            try
            {
                await RegistrationWorkflow.LockRowAsync(db, "invoice", installmentRow.InvoiceId, ct);
                await RegistrationWorkflow.LockRowAsync(db, "installment", installmentId, ct);
                installment = await db.Installments.FirstAsync(i => i.Id == installmentId, ct);
                await db.Entry(installment).ReloadAsync(ct);
                var loaded = await db.Invoices.FirstOrDefaultAsync(i => i.Id == installment.InvoiceId, ct);
                if (loaded == null) return Json(404, "installment.not_found", "قسط یافت نشد");
                invoice = loaded;
                if (invoice.Status is InvoiceStatus.Cancelled or InvoiceStatus.Draft or InvoiceStatus.Refunded)
                    return Json(409, "invoice.not_payable", "این فاکتور قابل پرداخت نیست");
                if (installment.Status == InstallmentStatus.Paid || installment.PaidAmount >= installment.Amount)
                    return Json(409, "payment.already_processed", "این قسط قبلاً تسویه شده است");

                var due = installment.Amount - installment.PaidAmount;
                if (invoice.RemainingAmount < due) due = invoice.RemainingAmount;
                if (due.Rials <= 0) return Json(409, "payment.already_processed", "این فاکتور قبلاً تسویه شده است");
                if (requestedRials > due.Rials)
                    return Json(422, "invoice.overpayment", "مبلغ از مانده قسط بیشتر است", new { dueRials = due.Rials });
                var amount = requestedRials > 0 ? Money.FromRials(requestedRials) : due;

                installment.RecordPayment(amount, now);
                var recorded = invoice.RecordPayment(amount, now);
                if (recorded.IsFailure) return Json(409, recorded.Error.Code, recorded.Error.Message);
                var created = PaymentTransaction.Initiate(tenant.TenantId, invoice.Id, amount, key, gateway: "Counter");
                if (created.IsFailure) return Json(400, created.Error.Code, created.Error.Message);
                payment = created.Value;
                payment.Verify($"CNT-{installment.InstallmentNumber}-{now:yyyyMMddHHmmss}", null);
                db.PaymentTransactions.Add(payment);
                var account = await db.BillingAccounts.FirstOrDefaultAsync(a => a.Id == invoice.BillingAccountId, ct);
                account?.RecordTransaction(LedgerEntryType.Credit, amount, LedgerCategory.Payment,
                    $"پرداخت قسط شماره {installment.InstallmentNumber} فاکتور {invoice.InvoiceNumber}", "PaymentTransaction", payment.Id);
                await RegistrationWorkflow.OnInvoicePaymentRecordedAsync(db, invoice, tenant.UserId, now, ct);
                await db.SaveChangesAsync(ct);
                if (tx != null) await tx.CommitAsync(ct);
            }
            catch (DbUpdateException)
            {
                if (tx != null) await tx.RollbackAsync(ct);
                db.ChangeTracker.Clear();
                var winner = await db.PaymentTransactions.AsNoTracking().FirstOrDefaultAsync(t => t.IdempotencyKey == key, ct);
                return winner == null
                    ? Json(409, "payment.concurrent", "پرداخت هم‌زمان دیگری ثبت شد؛ دوباره بررسی کنید")
                    : Results.Ok(await ResponseAsync(db, installmentId, winner, ct));
            }
        }
        await dispatchWebhook(tenant.TenantId, "installment.paid", new { installmentId, invoiceId = invoice.Id, paidAmountTomans = payment.Amount.ToTomans() });
        return Results.Ok(await ResponseAsync(db, installmentId, payment, ct));
    }

    private static async Task<object> ResponseAsync(AppDbContext db, Guid installmentId, PaymentTransaction payment, CancellationToken ct)
    {
        var installment = await db.Installments.AsNoTracking().FirstAsync(i => i.Id == installmentId, ct);
        var invoice = await db.Invoices.AsNoTracking().FirstAsync(i => i.Id == installment.InvoiceId, ct);
        return new
        {
            installmentId,
            transactionId = payment.Id,
            status = installment.Status.ToString(),
            installmentStatus = installment.Status.ToString(),
            paidAmountTomans = payment.Amount.ToTomans(),
            paidAmountRials = payment.Amount.Rials,
            remainingAmountTomans = (installment.Amount - installment.PaidAmount).ToTomans(),
            invoiceStatus = invoice.Status.ToString(),
            message = "قسط با موفقیت پرداخت و در دفتر حساب ثبت شد"
        };
    }

    private static IResult Json(int status, string code, string message, object? details = null) =>
        Results.Json(new { error = code, message, details }, statusCode: status);
}
