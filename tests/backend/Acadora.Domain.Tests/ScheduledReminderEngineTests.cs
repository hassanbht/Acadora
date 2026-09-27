using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Acadora.Domain.Tests;

/// <summary>
/// P1-057 (باقی‌مانده زمان‌محور): تا قبل از این، هیچ کد یا تستی برای یادآوری کلاس/سررسید قسط/
/// اتمام بسته وجود نداشت.
/// </summary>
public class ScheduledReminderEngineTests
{
    private readonly AppDbContext _db;
    private readonly Guid _tenantId = Guid.NewGuid();

    public ScheduledReminderEngineTests()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        var tenantContext = new TenantContext { TenantId = Guid.Empty, IsSystemContext = true };
        _db = new AppDbContext(options, tenantContext, new FakeClock());
    }

    [Fact]
    public async Task RunOnceAsync_NotifiesEnrolledStudentAndGuardian_ForSessionStartingWithinWindow()
    {
        var classGroup = ClassGroup.Create(_tenantId, Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(),
            "کلاس تست یادآوری", "CLS-REM", 1, 20, DateTime.UtcNow.AddDays(-10)).Value;
        _db.ClassGroups.Add(classGroup);

        var nowUtc = DateTime.UtcNow;
        var session = ClassSession.Create(_tenantId, classGroup.Id, 1, nowUtc.AddMinutes(30), nowUtc.AddMinutes(90), classGroup.TeacherPersonId).Value;
        _db.ClassSessions.Add(session);

        var student = Person.Create(_tenantId, "هنرجو", "تست‌یادآوری", PersonType.Student, PhoneNumber.Create("09121113301").Value).Value;
        var guardian = Person.Create(_tenantId, "ولی", "تست‌یادآوری", PersonType.Guardian, PhoneNumber.Create("09121113302").Value).Value;
        _db.Persons.AddRange(student, guardian);
        _db.GuardianStudentLinks.Add(GuardianStudentLink.Create(_tenantId, guardian.Id, student.Id));

        var enrollment = Enrollment.Create(_tenantId, student.Id, classGroup.Id, EnrollmentType.FullCourse, Money.FromTomans(1_000_000), 10).Value;
        enrollment.Confirm();
        _db.Enrollments.Add(enrollment);
        await _db.SaveChangesAsync();

        var engine = new ScheduledReminderEngine();
        var result = await engine.RunOnceAsync(_db, nowUtc);

        Assert.Equal(1, result.ClassReminders);
        var messages = await _db.NotificationMessages.Where(m => m.TemplateKey == $"class.reminder:{session.Id}").ToListAsync();
        Assert.Contains(messages, m => m.RecipientPersonId == student.Id);
        Assert.Contains(messages, m => m.RecipientPersonId == guardian.Id);

        // Idempotency: running again must not duplicate the reminder for the same session.
        var second = await engine.RunOnceAsync(_db, nowUtc);
        Assert.Equal(0, second.ClassReminders);
    }

    [Fact]
    public async Task RunOnceAsync_DoesNotRemindSession_OutsideReminderWindow()
    {
        var classGroup = ClassGroup.Create(_tenantId, Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(),
            "کلاس تست خارج پنجره", "CLS-REM2", 1, 20, DateTime.UtcNow.AddDays(-10)).Value;
        _db.ClassGroups.Add(classGroup);

        var nowUtc = DateTime.UtcNow;
        var farSession = ClassSession.Create(_tenantId, classGroup.Id, 1, nowUtc.AddHours(5), nowUtc.AddHours(6), classGroup.TeacherPersonId).Value;
        _db.ClassSessions.Add(farSession);
        await _db.SaveChangesAsync();

        var engine = new ScheduledReminderEngine();
        var result = await engine.RunOnceAsync(_db, nowUtc);

        Assert.Equal(0, result.ClassReminders);
    }

    [Fact]
    public async Task RunOnceAsync_NotifiesStudent_ForInstallmentDueToday_ButNotForFutureInstallment()
    {
        var account = BillingAccount.Create(_tenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "حساب تست").Value;
        _db.BillingAccounts.Add(account);

        var student = Person.Create(_tenantId, "هنرجو", "تست‌قسط", PersonType.Student, PhoneNumber.Create("09121113303").Value).Value;
        _db.Persons.Add(student);

        var invoice = Invoice.Create(_tenantId, account.Id, student.Id, "INV-REM-" + Guid.NewGuid().ToString("N")[..6]).Value;
        _db.Invoices.Add(invoice);

        var nowUtc = DateTime.UtcNow;
        var dueToday = new Installment(_tenantId, invoice.Id, 1, nowUtc.Date, Money.FromTomans(1_000_000));
        var dueNextMonth = new Installment(_tenantId, invoice.Id, 2, nowUtc.Date.AddMonths(1), Money.FromTomans(1_000_000));
        _db.Installments.AddRange(dueToday, dueNextMonth);
        await _db.SaveChangesAsync();

        var engine = new ScheduledReminderEngine();
        var result = await engine.RunOnceAsync(_db, nowUtc);

        Assert.Equal(1, result.InstallmentDueReminders);
        var messages = await _db.NotificationMessages.Where(m => m.TemplateKey == $"installment.due:{dueToday.Id}").ToListAsync();
        Assert.Contains(messages, m => m.RecipientPersonId == student.Id);

        var futureMessages = await _db.NotificationMessages.Where(m => m.TemplateKey == $"installment.due:{dueNextMonth.Id}").ToListAsync();
        Assert.Empty(futureMessages);
    }

    [Fact]
    public async Task RunOnceAsync_InstallmentReminder_JobExecutedTwice_SendsExactlyOneReminder_NoFinancialEffect()
    {
        // Phase 7 (§31): a repeated job run (restart, overlapping cycle) must not duplicate the payment reminder.
        var account = BillingAccount.Create(_tenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "حساب تست تکرار").Value;
        _db.BillingAccounts.Add(account);
        var student = Person.Create(_tenantId, "هنرجو", "تست‌تکرار", PersonType.Student, PhoneNumber.Create("09121113309").Value).Value;
        _db.Persons.Add(student);
        var invoice = Invoice.Create(_tenantId, account.Id, student.Id, "INV-REM2-" + Guid.NewGuid().ToString("N")[..6]).Value;
        _db.Invoices.Add(invoice);
        var nowUtc = DateTime.UtcNow;
        var dueToday = new Installment(_tenantId, invoice.Id, 1, nowUtc.Date, Money.FromTomans(750_000));
        _db.Installments.Add(dueToday);
        await _db.SaveChangesAsync();

        var engine = new ScheduledReminderEngine();
        var first = await engine.RunOnceAsync(_db, nowUtc);
        var second = await engine.RunOnceAsync(_db, nowUtc.AddMinutes(5));

        Assert.Equal(1, first.InstallmentDueReminders);
        Assert.Equal(0, second.InstallmentDueReminders);
        Assert.Single(await _db.NotificationMessages.Where(m => m.TemplateKey == $"installment.due:{dueToday.Id}").ToListAsync());
        var reloaded = await _db.Installments.SingleAsync(i => i.Id == dueToday.Id);
        Assert.Equal(0, reloaded.PaidAmount.Rials);
        Assert.Empty(await _db.AccountLedgerEntries.ToListAsync());
    }

    [Fact]
    public async Task RunOnceAsync_NotifiesStudent_WhenSessionCreditBalanceReachesZero()
    {
        var studentId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();

        _db.SessionCreditLedgers.Add(new SessionCreditLedgerEntry
        {
            TenantId = _tenantId, StudentId = studentId, ClassGroupId = classGroupId,
            CreditDelta = 10, Reason = "خرید بسته", CreatedAtUtc = DateTime.UtcNow.AddDays(-30)
        });
        _db.SessionCreditLedgers.Add(new SessionCreditLedgerEntry
        {
            TenantId = _tenantId, StudentId = studentId, ClassGroupId = classGroupId,
            CreditDelta = -10, Reason = "مصرف تمام جلسات", CreatedAtUtc = DateTime.UtcNow
        });
        await _db.SaveChangesAsync();

        var engine = new ScheduledReminderEngine();
        var result = await engine.RunOnceAsync(_db, DateTime.UtcNow);

        Assert.Equal(1, result.PackageExhaustedReminders);
        var messages = await _db.NotificationMessages
            .Where(m => m.TemplateKey == $"package.exhausted:{studentId}:{classGroupId}")
            .ToListAsync();
        Assert.Single(messages);
        Assert.Equal(studentId, messages[0].RecipientPersonId);
    }

    private sealed class FakeClock : IClock
    {
        public DateTime UtcNow => DateTime.UtcNow;
    }
}
