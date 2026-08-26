using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record TeacherRatingSummary(
    double OverallAverage,
    double MasteryAverage,
    double TeachingDeliveryAverage,
    double EthicsAndCommunicationAverage,
    double PunctualityAverage,
    double HomeworkFollowUpAverage,
    int TotalFeedbacksCount);

public sealed record NpsScoreSummary(
    double NetPromoterScore,
    double PromoterPercentage,
    double PassivePercentage,
    double DetractorPercentage,
    int TotalResponsesCount);

public sealed class AcademicAssessmentService
{
    public ProgressReportCard GenerateReportCard(
        Guid tenantId,
        Guid studentPersonId,
        Guid classGroupId,
        string termTitle,
        double attendancePercentage,
        IReadOnlyCollection<StudentAssessment> assessments,
        string? teacherNotes = null)
    {
        var totalAssessments = assessments.Count;
        var avgGradePercent = totalAssessments > 0
            ? assessments.Average(a => a.ScorePercent)
            : 0.0;

        return ProgressReportCard.Generate(
            tenantId,
            studentPersonId,
            classGroupId,
            termTitle,
            attendancePercentage,
            Math.Round(avgGradePercent, 2),
            totalAssessments,
            teacherNotes);
    }

    public TeacherRatingSummary CalculateTeacherRating(IReadOnlyCollection<TeacherPrivateFeedback> feedbacks)
    {
        if (feedbacks.Count == 0)
            return new TeacherRatingSummary(0, 0, 0, 0, 0, 0, 0);

        var overall = feedbacks.Average(f => f.AverageScore);
        var mastery = feedbacks.Average(f => f.MasteryScore);
        var delivery = feedbacks.Average(f => f.TeachingDeliveryScore);
        var ethics = feedbacks.Average(f => f.EthicsAndCommunicationScore);
        var punctuality = feedbacks.Average(f => f.PunctualityScore);
        var homework = feedbacks.Average(f => f.HomeworkFollowUpScore);

        return new TeacherRatingSummary(
            Math.Round(overall, 2),
            Math.Round(mastery, 2),
            Math.Round(delivery, 2),
            Math.Round(ethics, 2),
            Math.Round(punctuality, 2),
            Math.Round(homework, 2),
            feedbacks.Count);
    }

    public NpsScoreSummary CalculateNetPromoterScore(IReadOnlyCollection<CourseNpsSurvey> surveys)
    {
        if (surveys.Count == 0)
            return new NpsScoreSummary(0, 0, 0, 0, 0);

        var total = (double)surveys.Count;
        var promoters = surveys.Count(s => s.Category == NpsCategory.Promoter);
        var passives = surveys.Count(s => s.Category == NpsCategory.Passive);
        var detractors = surveys.Count(s => s.Category == NpsCategory.Detractor);

        var promoterPct = (promoters / total) * 100.0;
        var passivePct = (passives / total) * 100.0;
        var detractorPct = (detractors / total) * 100.0;

        var npsScore = promoterPct - detractorPct;

        return new NpsScoreSummary(
            Math.Round(npsScore, 2),
            Math.Round(promoterPct, 2),
            Math.Round(passivePct, 2),
            Math.Round(detractorPct, 2),
            surveys.Count);
    }

    public PublicCertificateVerificationDto VerifyCertificate(Certificate certificate)
    {
        var isValid = certificate.Status == CertificateStatus.Valid &&
                      (!certificate.ExpiryDateUtc.HasValue || certificate.ExpiryDateUtc.Value > DateTime.UtcNow);

        return new PublicCertificateVerificationDto(
            certificate.VerificationCode,
            certificate.StudentFullName,
            certificate.CourseTitle,
            certificate.TeacherFullName,
            certificate.FinalGrade,
            certificate.ScorePercent,
            certificate.IssueDateUtc,
            certificate.Status.ToString(),
            isValid,
            certificate.RevocationReason);
    }
}
