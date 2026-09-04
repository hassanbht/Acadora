using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Infrastructure.Services;

public sealed record ScheduledReminderRunResult(int ClassReminders, int InstallmentDueReminders, int PackageExhaustedReminders);

/// <summary>
/// P1-057 (باقی‌مانده زمان‌محور): یادآوری کلاس، سررسید قسط، اتمام بسته/اعتبار جلسه. هیچ‌کدام قبلاً
/// وجود نداشت چون به یک نقطه درخواست موجود گره نمی‌خورند — نیاز به job زمان‌بندی‌شده واقعی دارند.
/// Idempotency بدون migration/جدول جدید: کلید یکتای هر رویداد در NotificationMessage.TemplateKey
/// کدگذاری می‌شود (مثلاً "class.reminder:{sessionId}") و قبل از ارسال چک می‌شود که تکراری نباشد.
/// </summary>
public sealed class ScheduledReminderEngine
{
    public static readonly TimeSpan ClassReminderWindow = TimeSpan.FromMinutes(60);

    public async Task<ScheduledReminderRunResult> RunOnceAsync(AppDbContext db, DateTime nowUtc, CancellationToken ct = default)
    {
        var classReminders = await SendClassRemindersAsync(db, nowUtc, ct);
        var installmentReminders = await SendInstallmentDueRemindersAsync(db, nowUtc, ct);
        var packageReminders = await SendPackageExhaustedRemindersAsync(db, ct);

        await db.SaveChangesAsync(ct);

        return new ScheduledReminderRunResult(classReminders, installmentReminders, packageReminders);
    }

    private static async Task<int> SendClassRemindersAsync(AppDbContext db, DateTime nowUtc, CancellationToken ct)
    {
        var windowEnd = nowUtc.Add(ClassReminderWindow);
        var upcomingSessions = await db.ClassSessions
            .Where(s => s.Status == SessionStatus.Scheduled && s.ScheduledStartUtc > nowUtc && s.ScheduledStartUtc <= windowEnd)
            .ToListAsync(ct);

        if (upcomingSessions.Count == 0)
            return 0;

        var reminderKeys = upcomingSessions.Select(s => ReminderKey.ClassReminder(s.Id)).ToList();
        var alreadyReminded = (await db.NotificationMessages
            .Where(m => m.TemplateKey != null && reminderKeys.Contains(m.TemplateKey))
            .Select(m => m.TemplateKey!)
            .ToListAsync(ct)).ToHashSet();

        var dueSessions = upcomingSessions.Where(s => !alreadyReminded.Contains(ReminderKey.ClassReminder(s.Id))).ToList();
        if (dueSessions.Count == 0)
            return 0;

        var classGroupIds = dueSessions.Select(s => s.ClassGroupId).Distinct().ToList();
        var enrollments = await db.Enrollments
            .Where(e => classGroupIds.Contains(e.ClassGroupId) && (e.Status == EnrollmentStatus.Confirmed || e.Status == EnrollmentStatus.PendingPayment))
            .ToListAsync(ct);
        var studentIds = enrollments.Select(e => e.StudentPersonId).Distinct().ToList();
        var guardianLinks = await db.GuardianStudentLinks
            .Where(l => studentIds.Contains(l.StudentPersonId))
            .ToListAsync(ct);

        var sentCount = 0;
        foreach (var session in dueSessions)
        {
            var minutesUntilStart = (int)Math.Round((session.ScheduledStartUtc - nowUtc).TotalMinutes);
            var studentIdsForClass = enrollments.Where(e => e.ClassGroupId == session.ClassGroupId).Select(e => e.StudentPersonId).Distinct().ToList();
            if (studentIdsForClass.Count == 0)
                continue;

            var reminderKey = ReminderKey.ClassReminder(session.Id);
            foreach (var studentId in studentIdsForClass)
            {
                db.NotificationMessages.Add(NotificationMessage.Create(
                    session.TenantId, studentId, NotificationChannel.InApp, "یادآوری کلاس",
                    $"کلاس شما تا {minutesUntilStart} دقیقه دیگر شروع می‌شود.",
                    NotificationPriority.Normal, templateKey: reminderKey));

                foreach (var guardianId in guardianLinks.Where(l => l.StudentPersonId == studentId).Select(l => l.GuardianPersonId).Distinct())
                {
                    db.NotificationMessages.Add(NotificationMessage.Create(
                        session.TenantId, guardianId, NotificationChannel.InApp, "یادآوری کلاس",
                        $"کلاس فرزند شما تا {minutesUntilStart} دقیقه دیگر شروع می‌شود.",
                        NotificationPriority.Normal, templateKey: reminderKey));
                }
            }

            sentCount++;
        }

        return sentCount;
    }

    private static async Task<int> SendInstallmentDueRemindersAsync(AppDbContext db, DateTime nowUtc, CancellationToken ct)
    {
        var today = nowUtc.Date;
        var dueInstallments = await db.Installments
            .Where(i => i.Status != InstallmentStatus.Paid && i.DueDateUtc.Date == today)
            .ToListAsync(ct);

        if (dueInstallments.Count == 0)
            return 0;

        var reminderKeys = dueInstallments.Select(i => ReminderKey.InstallmentDue(i.Id)).ToList();
        var alreadyReminded = (await db.NotificationMessages
            .Where(m => m.TemplateKey != null && reminderKeys.Contains(m.TemplateKey))
            .Select(m => m.TemplateKey!)
            .ToListAsync(ct)).ToHashSet();

        var dueToRemind = dueInstallments.Where(i => !alreadyReminded.Contains(ReminderKey.InstallmentDue(i.Id))).ToList();
        if (dueToRemind.Count == 0)
            return 0;

        var invoiceIds = dueToRemind.Select(i => i.InvoiceId).Distinct().ToList();
        var invoicesById = await db.Invoices.Where(i => invoiceIds.Contains(i.Id)).ToDictionaryAsync(i => i.Id, ct);

        var sentCount = 0;
        foreach (var installment in dueToRemind)
        {
            if (!invoicesById.TryGetValue(installment.InvoiceId, out var invoice))
                continue;

            db.NotificationMessages.Add(NotificationMessage.Create(
                installment.TenantId, invoice.StudentPersonId, NotificationChannel.InApp, "سررسید قسط",
                $"قسط شماره {installment.InstallmentNumber} فاکتور شما امروز سررسید است.",
                NotificationPriority.High, templateKey: ReminderKey.InstallmentDue(installment.Id)));

            sentCount++;
        }

        return sentCount;
    }

    private static async Task<int> SendPackageExhaustedRemindersAsync(AppDbContext db, CancellationToken ct)
    {
        var balances = await db.SessionCreditLedgers
            .GroupBy(l => new { l.TenantId, l.StudentId, l.ClassGroupId })
            .Select(g => new { g.Key.TenantId, g.Key.StudentId, g.Key.ClassGroupId, Balance = g.Sum(x => x.CreditDelta) })
            .Where(b => b.Balance <= 0)
            .ToListAsync(ct);

        if (balances.Count == 0)
            return 0;

        var reminderKeys = balances.Select(b => ReminderKey.PackageExhausted(b.StudentId, b.ClassGroupId)).ToList();
        var alreadyReminded = (await db.NotificationMessages
            .Where(m => m.TemplateKey != null && reminderKeys.Contains(m.TemplateKey))
            .Select(m => m.TemplateKey!)
            .ToListAsync(ct)).ToHashSet();

        var sentCount = 0;
        foreach (var balance in balances)
        {
            var key = ReminderKey.PackageExhausted(balance.StudentId, balance.ClassGroupId);
            if (alreadyReminded.Contains(key))
                continue;

            db.NotificationMessages.Add(NotificationMessage.Create(
                balance.TenantId, balance.StudentId, NotificationChannel.InApp, "پایان اعتبار جلسات",
                "اعتبار جلسات شما در این کلاس به پایان رسیده است. برای ادامه، بسته جدید تهیه کنید.",
                NotificationPriority.High, templateKey: key));

            sentCount++;
        }

        return sentCount;
    }

    private static class ReminderKey
    {
        public static string ClassReminder(Guid sessionId) => $"class.reminder:{sessionId}";
        public static string InstallmentDue(Guid installmentId) => $"installment.due:{installmentId}";
        public static string PackageExhausted(Guid studentId, Guid classGroupId) => $"package.exhausted:{studentId}:{classGroupId}";
    }
}
