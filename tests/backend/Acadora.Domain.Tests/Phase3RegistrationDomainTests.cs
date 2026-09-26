using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;

namespace Acadora.Domain.Tests;

/// <summary>Phase 3 — Registration state machine, enrollment-from-registration and guarded waitlist transitions.</summary>
public class Phase3RegistrationDomainTests
{
    private static readonly Guid Tenant = Guid.NewGuid();
    private static readonly Guid Actor = Guid.NewGuid();
    private static readonly DateTime Now = new(2026, 9, 26, 8, 0, 0, DateTimeKind.Utc);

    private static RegistrationApplication NewRegistration(long discountRials = 0, RegistrationPaymentPlan plan = RegistrationPaymentPlan.Full, int installments = 1)
    {
        var catalog = new RegistrationCatalogSnapshot(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), "دوره", "سطح", "کلاس", null);
        var price = new RegistrationPriceSnapshot(Money.FromRials(80_000_000), Money.FromRials(5_000_000), Money.FromRials(3_000_000),
            Money.FromRials(discountRials), discountRials > 0 ? RegistrationDiscountKind.Manual : RegistrationDiscountKind.None, null, null,
            discountRials > 0 ? "دلیل" : null, discountRials > 0 ? Actor : null, plan, installments);
        return RegistrationApplication.Create(Tenant, "REG-1405-TEST", Guid.NewGuid(), RegistrationChannel.Staff, Actor, null, catalog, price, "key-1", "hash", Now).Value;
    }

    [Fact]
    public void Create_SnapshotsServerPrice_AndStartsAsDraftWithHistory()
    {
        var r = NewRegistration(discountRials: 8_000_000);
        Assert.Equal(RegistrationApplicationStatus.Draft, r.Status);
        Assert.Equal(88_000_000, r.TotalAmount.Rials);
        Assert.Equal(80_000_000, r.FinalAmount.Rials);
        Assert.Single(r.History());
    }

    [Fact]
    public void Create_RejectsDiscountAboveTotal_AndMissingIdempotencyKey()
    {
        var catalog = new RegistrationCatalogSnapshot(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), null, Guid.NewGuid(), null, "د", "س", "ک", null);
        var tooMuch = new RegistrationPriceSnapshot(Money.FromRials(10), Money.Zero, Money.Zero, Money.FromRials(11), RegistrationDiscountKind.Manual, null, null, "x", Actor, RegistrationPaymentPlan.Full, 1);
        Assert.True(RegistrationApplication.Create(Tenant, "REG-1", Guid.NewGuid(), RegistrationChannel.Staff, Actor, null, catalog, tooMuch, "k", "h", Now).IsFailure);
        var ok = tooMuch with { Discount = Money.Zero };
        Assert.True(RegistrationApplication.Create(Tenant, "REG-1", Guid.NewGuid(), RegistrationChannel.Staff, Actor, null, catalog, ok, " ", "h", Now).IsFailure);
    }

    [Fact]
    public void HappyPath_Draft_PendingPayment_Approved()
    {
        var r = NewRegistration();
        Assert.True(r.AwaitPayment(Guid.NewGuid(), Actor, Now).IsSuccess);
        Assert.Equal(RegistrationApplicationStatus.PendingPayment, r.Status);
        Assert.True(r.Approve(Guid.NewGuid(), null, Actor, Now, "payment_received").IsSuccess);
        Assert.Equal(RegistrationApplicationStatus.Approved, r.Status);
        Assert.NotNull(r.EnrollmentId);
        Assert.Equal(3, r.History().Count);
    }

    [Theory]
    [InlineData(RegistrationApplicationStatus.Cancelled, RegistrationApplicationStatus.Approved)]
    [InlineData(RegistrationApplicationStatus.Rejected, RegistrationApplicationStatus.Approved)]
    [InlineData(RegistrationApplicationStatus.Rejected, RegistrationApplicationStatus.PendingPayment)]
    [InlineData(RegistrationApplicationStatus.Approved, RegistrationApplicationStatus.Cancelled)]
    [InlineData(RegistrationApplicationStatus.PendingPayment, RegistrationApplicationStatus.Rejected)]
    [InlineData(RegistrationApplicationStatus.PendingPayment, RegistrationApplicationStatus.PendingApproval)]
    public void InvalidTransitions_AreRejected(RegistrationApplicationStatus from, RegistrationApplicationStatus to) =>
        Assert.False(RegistrationApplication.CanTransition(from, to));

    [Fact]
    public void CancelledRegistration_CannotBeApproved_AndReasonIsRequired()
    {
        var r = NewRegistration();
        Assert.True(r.Cancel(Actor, " ", Now).IsFailure);
        Assert.True(r.Cancel(Actor, "انصراف", Now).IsSuccess);
        var approve = r.Approve(Guid.NewGuid(), null, Actor, Now, "x");
        Assert.True(approve.IsFailure);
        Assert.Equal("registration.invalid_transition", approve.Error.Code);
        Assert.Equal(RegistrationApplicationStatus.Cancelled, r.Status);
    }

    [Fact]
    public void RejectedRegistration_CannotBecomeEnrollment()
    {
        var r = NewRegistration();
        Assert.True(r.SendForApproval(Actor, Now).IsSuccess);
        Assert.True(r.Reject(Actor, "عدم احراز شرایط", Now).IsSuccess);
        Assert.True(r.Approve(Guid.NewGuid(), null, Actor, Now, "x").IsFailure);
        Assert.Null(r.EnrollmentId);
    }

    [Fact]
    public void Waitlisted_CanContinueToPayment_OrBeCancelled_ButNotRejected()
    {
        var r = NewRegistration();
        Assert.True(r.MarkWaitlisted(Guid.NewGuid(), Actor, Now).IsSuccess);
        Assert.False(RegistrationApplication.CanTransition(RegistrationApplicationStatus.Waitlisted, RegistrationApplicationStatus.Rejected));
        Assert.True(r.AwaitPayment(Guid.NewGuid(), Actor, Now).IsSuccess);
    }

    [Fact]
    public void EnrollmentFromApprovedRegistration_IsConfirmedAndTraceable()
    {
        var registrationId = Guid.NewGuid();
        var e = Enrollment.CreateFromApprovedRegistration(Tenant, registrationId, Guid.NewGuid(), Guid.NewGuid(), Money.FromRials(80_000_000), Money.FromRials(8_000_000), 12, Now).Value;
        Assert.Equal(EnrollmentStatus.Confirmed, e.Status);
        Assert.Equal(registrationId, e.RegistrationId);
        Assert.Equal(Now, e.EnrolledAtUtc);
        Assert.True(Enrollment.CreateFromApprovedRegistration(Tenant, Guid.Empty, Guid.NewGuid(), Guid.NewGuid(), Money.Zero, Money.Zero, 12, Now).IsFailure);
    }

    [Fact]
    public void WaitlistEntry_Transitions_AreGuarded_AndOfferHoldsSeatUntilExpiry()
    {
        var entry = CourseWaitlistEntry.Create(Tenant, Guid.NewGuid(), Guid.NewGuid(), 1, Guid.NewGuid());
        Assert.True(entry.OfferSeat(TimeSpan.FromHours(48), Now).IsSuccess);
        Assert.True(entry.HoldsSeat(Now.AddHours(47)));
        Assert.False(entry.HoldsSeat(Now.AddHours(49)));
        Assert.True(entry.OfferSeat(TimeSpan.FromHours(1), Now).IsFailure); // already offered
        Assert.True(entry.MarkEnrolled(Now).IsSuccess);
        Assert.True(entry.MarkExpired(Now).IsFailure);                        // accepted entries cannot expire
        Assert.True(entry.Cancel(Now).IsFailure);
    }
}
