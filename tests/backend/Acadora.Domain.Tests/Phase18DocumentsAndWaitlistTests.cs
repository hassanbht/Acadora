using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase18DocumentsAndWaitlistTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void PersonDocument_ApproveAndReject_UpdatesStatusAndAudits()
    {
        // Arrange
        var personId = Guid.NewGuid();
        var doc = PersonDocument.Create(
            _tenantId,
            personId,
            DocumentType.MedicalCertificate,
            "گواهی سلامت پزشکی",
            "/storage/docs/med-01.pdf",
            "hash-sha256-abc",
            DateOnly.FromDateTime(DateTime.UtcNow.AddMonths(6)));

        Assert.Equal(DocumentVerificationStatus.Pending, doc.Status);

        // Act 1: Approve
        var verifierId = Guid.NewGuid();
        var approveResult = doc.Approve(verifierId);

        Assert.True(approveResult.IsSuccess);
        Assert.Equal(DocumentVerificationStatus.Approved, doc.Status);
        Assert.Equal(verifierId, doc.VerifiedByUserId);
        Assert.NotNull(doc.VerifiedAtUtc);

        // Act 2: Reject with reason
        var rejectResult = doc.Reject(verifierId, "مهر و امضای پزشک ناخوانا است");
        Assert.True(rejectResult.IsSuccess);
        Assert.Equal(DocumentVerificationStatus.Rejected, doc.Status);
        Assert.Equal("مهر و امضای پزشک ناخوانا است", doc.RejectionReason);

        // Act 3: Reject with empty reason fails
        var emptyRejectResult = doc.Reject(verifierId, "");
        Assert.True(emptyRejectResult.IsFailure);
        Assert.Equal("document.rejection_reason_required", emptyRejectResult.Error.Code);
    }

    [Fact]
    public void DocumentExpiryChecker_IdentifiesExpiringDocumentsAccurately()
    {
        // Arrange
        var checker = new DocumentExpiryChecker();
        var refDate = new DateOnly(2026, 8, 26);

        var docExpired = PersonDocument.Create(
            _tenantId, Guid.NewGuid(), DocumentType.MedicalCertificate, "گواهی منقضی", "p1", "h1",
            expiryDate: new DateOnly(2026, 8, 10)); // Expired

        var docExpiringSoon = PersonDocument.Create(
            _tenantId, Guid.NewGuid(), DocumentType.TeacherDegree, "قرارداد در آستانه انقضا", "p2", "h2",
            expiryDate: new DateOnly(2026, 9, 15)); // Expiring in 20 days (<= 30 days)

        var docValidFuture = PersonDocument.Create(
            _tenantId, Guid.NewGuid(), DocumentType.BirthCertificate, "شناسنامه معتبر", "p3", "h3",
            expiryDate: new DateOnly(2027, 8, 26)); // 1 year future

        var documents = new[] { docExpired, docExpiringSoon, docValidFuture };

        // Act
        var report = checker.CheckExpiringDocuments(documents, refDate, thresholdDays: 30);

        // Assert
        Assert.Single(report.ExpiredDocuments);
        Assert.Equal(docExpired.Id, report.ExpiredDocuments[0].Id);

        Assert.Single(report.ExpiringSoonDocuments);
        Assert.Equal(docExpiringSoon.Id, report.ExpiringSoonDocuments[0].Id);
    }

    [Fact]
    public void CourseWaitlistManager_PromotesNextCandidateWith24hOffer()
    {
        // Arrange
        var manager = new CourseWaitlistManager();
        var courseId = Guid.NewGuid();

        var entry1 = CourseWaitlistEntry.Create(_tenantId, courseId, Guid.NewGuid(), priorityIndex: 1);
        var entry2 = CourseWaitlistEntry.Create(_tenantId, courseId, Guid.NewGuid(), priorityIndex: 2);
        var entry3 = CourseWaitlistEntry.Create(_tenantId, courseId, Guid.NewGuid(), priorityIndex: 3);

        var waitlist = new[] { entry1, entry2, entry3 };

        // Act 1: Promote next (entry1 should be chosen)
        var promoted1 = manager.PromoteNextCandidate(waitlist, TimeSpan.FromHours(24));

        Assert.NotNull(promoted1);
        Assert.Equal(entry1.Id, promoted1.Id);
        Assert.Equal(WaitlistStatus.OfferedSeat, promoted1.Status);
        Assert.NotNull(promoted1.SeatOfferExpiryUtc);

        // Entry1 successfully enrolls
        entry1.MarkEnrolled();
        Assert.Equal(WaitlistStatus.Enrolled, entry1.Status);

        // Act 2: Next seat becomes available -> promotes entry2
        var promoted2 = manager.PromoteNextCandidate(waitlist, TimeSpan.FromHours(24));
        Assert.NotNull(promoted2);
        Assert.Equal(entry2.Id, promoted2.Id);
        Assert.Equal(WaitlistStatus.OfferedSeat, promoted2.Status);
    }

    [Fact]
    public void PublicArtExhibitionGatekeeper_AllowsOnlyWithTeacherApprovalAndParentConsent()
    {
        // Arrange
        var gatekeeper = new PublicArtExhibitionGatekeeper();

        // 1. Approved by teacher + FullMarketing consent -> Allowed
        var result1 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: true, MediaConsentScope.FullMarketing);
        Assert.True(result1.IsSuccess);

        // 2. Approved by teacher + SocialMedia consent -> Allowed
        var result2 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: true, MediaConsentScope.SocialMedia);
        Assert.True(result2.IsSuccess);
    }

    [Fact]
    public void PublicArtExhibitionGatekeeper_BlocksWhenConsentIsInternalOrDenied()
    {
        // Arrange
        var gatekeeper = new PublicArtExhibitionGatekeeper();

        // 1. Approved by teacher BUT only InternalOnly consent -> Blocked
        var result1 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: true, MediaConsentScope.InternalOnly);
        Assert.True(result1.IsFailure);
        Assert.Equal("exhibition.media_consent_denied", result1.Error.Code);

        // 2. Approved by teacher BUT No consent (None) -> Blocked
        var result2 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: true, MediaConsentScope.None);
        Assert.True(result2.IsFailure);
        Assert.Equal("exhibition.media_consent_denied", result2.Error.Code);

        // 3. Not approved by teacher EVEN IF FullMarketing consent -> Blocked
        var result3 = gatekeeper.CanPublishToPublicExhibition(isApprovedByTeacher: false, MediaConsentScope.FullMarketing);
        Assert.True(result3.IsFailure);
        Assert.Equal("exhibition.teacher_approval_required", result3.Error.Code);
    }
}
