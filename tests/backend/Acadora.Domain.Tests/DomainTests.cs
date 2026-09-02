using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class DomainTests
{
    private class FakeClock : IClock
    {
        public DateTime UtcNow { get; set; } = new(2026, 8, 25, 12, 0, 0, DateTimeKind.Utc);
    }

    [Fact]
    public void Money_Operations_AdhereToRialsAndTomansConversion()
    {
        // 50,000 Tomans = 500,000 Rials
        var moneyFromTomans = Money.FromTomans(50_000);
        var moneyFromRials = Money.FromRials(500_000);

        Assert.Equal(moneyFromTomans, moneyFromRials);
        Assert.Equal(500_000, moneyFromTomans.Rials);
        Assert.Equal(50_000, moneyFromTomans.ToTomans());

        var sum = moneyFromRials + Money.FromRials(200_000);
        Assert.Equal(700_000, sum.Rials);

        var multiplied = moneyFromRials * 1.5m;
        Assert.Equal(750_000, multiplied.Rials);
    }

    [Fact]
    public void Money_CannotBeNegative()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => Money.FromRials(-100));
        
        var m1 = Money.FromRials(100);
        var m2 = Money.FromRials(200);
        Assert.Throws<InvalidOperationException>(() => _ = m1 - m2);
    }

    [Fact]
    public void PhoneNumber_ValidatesAndNormalizesIranianMobiles()
    {
        var valid1 = PhoneNumber.Create("09123456789");
        Assert.True(valid1.IsSuccess);
        Assert.Equal("09123456789", valid1.Value.Value);

        var valid2 = PhoneNumber.Create("+989351112233");
        Assert.True(valid2.IsSuccess);
        Assert.Equal("09351112233", valid2.Value.Value);

        var invalid = PhoneNumber.Create("12345");
        Assert.True(invalid.IsFailure);
        Assert.Equal("phone.invalid", invalid.Error.Code);
    }

    [Fact]
    public void JalaliDate_ConvertsCorrectly()
    {
        // 2026-03-21 is approximately 1405/01/01
        var gDate = new DateTime(2026, 3, 21, 0, 0, 0, DateTimeKind.Utc);
        var jDate = JalaliDate.FromDateTimeUtc(gDate);

        Assert.Equal(1405, jDate.Year);
        Assert.Equal(1, jDate.Month);
        Assert.Equal(1, jDate.Day);
    }

    [Fact]
    public void JalaliDate_ParsesLatinAndPersianDigitStrings_ThenRoundTripsToSameGregorianDate()
    {
        var original = new DateTime(2026, 9, 2, 0, 0, 0, DateTimeKind.Utc);
        var jalali = JalaliDate.FromDateTimeUtc(original);

        var parsedLatin = JalaliDate.Parse(jalali.ToString());
        Assert.Equal(jalali, parsedLatin);

        var persianDigits = jalali.ToPersianDigitsString();
        var parsedPersian = JalaliDate.Parse(persianDigits);
        Assert.Equal(jalali, parsedPersian);

        // برعکس: شمسی به میلادی — باید همان روز (بدون در نظر گرفتن ساعت) را بازگرداند
        var backToGregorianUtc = parsedLatin.ToDateTimeUtc();
        Assert.Equal(DateTimeKind.Utc, backToGregorianUtc.Kind);
        Assert.Equal(JalaliDate.FromDateTimeUtc(original), JalaliDate.FromDateTimeUtc(backToGregorianUtc));
    }

    [Theory]
    [InlineData("")]
    [InlineData("1405/13/01")]
    [InlineData("1405/06/40")]
    [InlineData("not-a-date")]
    public void JalaliDate_TryParse_RejectsInvalidInput(string invalidText)
    {
        Assert.False(JalaliDate.TryParse(invalidText, out _));
    }

    [Fact]
    public void ClassSession_Finalize_EmitsSessionFinalizedDomainEvent_OnlyWhenAttendanceRecorded()
    {
        var tenantId = Guid.NewGuid();
        var classGroupId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var student1 = Guid.NewGuid();
        var student2 = Guid.NewGuid();
        var clock = new FakeClock();

        var sessionResult = ClassSession.Create(
            tenantId,
            classGroupId,
            1,
            clock.UtcNow,
            clock.UtcNow.AddHours(2),
            teacherId,
            roomId: null,
            roomName: "Room A");

        Assert.True(sessionResult.IsSuccess);
        var session = sessionResult.Value;

        // Invariant: Finalize fails if no attendance recorded
        var finalizeWithoutAttendance = session.FinalizeSession(clock);
        Assert.True(finalizeWithoutAttendance.IsFailure);
        Assert.Equal("session.no_attendance", finalizeWithoutAttendance.Error.Code);

        // Mark attendance
        session.MarkAttendance(student1, AttendanceStatus.Present);
        session.MarkAttendance(student2, AttendanceStatus.Absent);

        // Finalize session
        var finalizeResult = session.FinalizeSession(clock);
        Assert.True(finalizeResult.IsSuccess);
        Assert.Equal(SessionStatus.Finalized, session.Status);

        // Invariant Rule #6: Event emitted on finalization
        Assert.Single(session.DomainEvents);
        var domainEvent = Assert.IsType<SessionFinalizedDomainEvent>(session.DomainEvents.First());
        Assert.Equal(session.Id, domainEvent.SessionId);
        Assert.Single(domainEvent.PresentStudentIds);
        Assert.Contains(student1, domainEvent.PresentStudentIds);

        // Invariant: Cannot modify attendance after finalization
        var modifyAfterFinalized = session.MarkAttendance(student1, AttendanceStatus.Late);
        Assert.True(modifyAfterFinalized.IsFailure);
        Assert.Equal("attendance.session_finalized", modifyAfterFinalized.Error.Code);
    }

    [Fact]
    public void Invoice_RecalculatesTotals_AndRecordsPaymentsCorrectly()
    {
        var tenantId = Guid.NewGuid();
        var billingAccountId = Guid.NewGuid();
        var discount = Money.FromRials(500_000);

        var studentPersonId = Guid.NewGuid();
        var invoiceResult = Invoice.Create(tenantId, billingAccountId, studentPersonId, "INV-001", discount);
        Assert.True(invoiceResult.IsSuccess);
        var invoice = invoiceResult.Value;

        // Add 2 items: 2,000,000 each = 4,000,000 - 500,000 discount = 3,500,000 Total
        invoice.AddItem("کتاب آموزشی", Money.FromRials(2_000_000), 2);
        Assert.Equal(3_500_000, invoice.TotalAmount.Rials);

        // Record partial payment
        invoice.RecordPayment(Money.FromRials(1_500_000), DateTime.UtcNow);
        Assert.Equal(InvoiceStatus.PartiallyPaid, invoice.Status);
        Assert.Equal(1_500_000, invoice.PaidAmount.Rials);

        // Complete payment
        invoice.RecordPayment(Money.FromRials(2_000_000), DateTime.UtcNow);
        Assert.Equal(InvoiceStatus.Paid, invoice.Status);
        Assert.Equal(3_500_000, invoice.PaidAmount.Rials);
    }
}
