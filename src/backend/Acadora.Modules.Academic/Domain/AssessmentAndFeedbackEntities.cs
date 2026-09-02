using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public enum AssessmentType
{
    MidtermExam = 1,
    FinalExam = 2,
    PracticalProject = 3,
    Classwork = 4,
    Homework = 5
}

public sealed class StudentAssessment : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public Guid CourseId { get; private set; }
    public string Title { get; private set; } = string.Empty;
    public AssessmentType Type { get; private set; }
    public double Score { get; private set; }
    public double MaxScore { get; private set; } = 100.0;
    public double ScorePercent => MaxScore > 0 ? (Score / MaxScore) * 100.0 : 0;
    public string? FeedbackNotes { get; private set; }
    public Guid AssessedByTeacherPersonId { get; private set; }
    public DateTime AssessedAtUtc { get; private set; }

    private StudentAssessment() { }

    public static Result<StudentAssessment> Create(
        Guid tenantId,
        Guid studentPersonId,
        Guid classGroupId,
        Guid courseId,
        string title,
        AssessmentType type,
        double score,
        double maxScore,
        Guid assessedByTeacherPersonId,
        string? feedbackNotes = null)
    {
        if (string.IsNullOrWhiteSpace(title))
            return Error.Validation("assessment.title_empty", "عنوان ارزیابی الزامی است");
        if (score < 0 || score > maxScore)
            return Error.Validation("assessment.invalid_score", "نمره وارد شده در بازه معتبر نیست");

        return new StudentAssessment
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            ClassGroupId = classGroupId,
            CourseId = courseId,
            Title = title.Trim(),
            Type = type,
            Score = score,
            MaxScore = maxScore > 0 ? maxScore : 100.0,
            AssessedByTeacherPersonId = assessedByTeacherPersonId,
            FeedbackNotes = feedbackNotes?.Trim(),
            AssessedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class ProgressReportCard : AggregateRoot<Guid>
{
    public Guid StudentPersonId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public string TermTitle { get; private set; } = string.Empty;
    public double AttendancePercentage { get; private set; }
    public double AverageGradePercent { get; private set; }
    public int TotalAssessmentsCount { get; private set; }
    public string? TeacherSummaryNotes { get; private set; }
    public DateTime GeneratedAtUtc { get; private set; }

    private ProgressReportCard() { }

    public static ProgressReportCard Generate(
        Guid tenantId,
        Guid studentPersonId,
        Guid classGroupId,
        string termTitle,
        double attendancePercentage,
        double averageGradePercent,
        int totalAssessmentsCount,
        string? teacherSummaryNotes = null)
    {
        return new ProgressReportCard
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            StudentPersonId = studentPersonId,
            ClassGroupId = classGroupId,
            TermTitle = termTitle.Trim(),
            AttendancePercentage = attendancePercentage,
            AverageGradePercent = averageGradePercent,
            TotalAssessmentsCount = totalAssessmentsCount,
            TeacherSummaryNotes = teacherSummaryNotes?.Trim(),
            GeneratedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class TeacherPrivateFeedback : AggregateRoot<Guid>
{
    public Guid TeacherPersonId { get; private set; }
    public Guid CourseId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public int MasteryScore { get; private set; } // 1-5
    public int TeachingDeliveryScore { get; private set; } // 1-5
    public int EthicsAndCommunicationScore { get; private set; } // 1-5
    public int PunctualityScore { get; private set; } // 1-5
    public int HomeworkFollowUpScore { get; private set; } // 1-5
    public double AverageScore => (MasteryScore + TeachingDeliveryScore + EthicsAndCommunicationScore + PunctualityScore + HomeworkFollowUpScore) / 5.0;
    public string? PrivateNotes { get; private set; }
    public DateTime SubmittedAtUtc { get; private set; }

    private TeacherPrivateFeedback() { }

    public static Result<TeacherPrivateFeedback> Submit(
        Guid tenantId,
        Guid teacherPersonId,
        Guid courseId,
        Guid classGroupId,
        Guid studentPersonId,
        int masteryScore,
        int teachingDeliveryScore,
        int ethicsAndCommunicationScore,
        int punctualityScore,
        int homeworkFollowUpScore,
        string? privateNotes = null)
    {
        if (masteryScore < 1 || masteryScore > 5 ||
            teachingDeliveryScore < 1 || teachingDeliveryScore > 5 ||
            ethicsAndCommunicationScore < 1 || ethicsAndCommunicationScore > 5 ||
            punctualityScore < 1 || punctualityScore > 5 ||
            homeworkFollowUpScore < 1 || homeworkFollowUpScore > 5)
        {
            return Error.Validation("feedback.invalid_score_range", "امتیازات باید در بازه ۱ تا ۵ ستاره باشند");
        }

        return new TeacherPrivateFeedback
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TeacherPersonId = teacherPersonId,
            CourseId = courseId,
            ClassGroupId = classGroupId,
            StudentPersonId = studentPersonId,
            MasteryScore = masteryScore,
            TeachingDeliveryScore = teachingDeliveryScore,
            EthicsAndCommunicationScore = ethicsAndCommunicationScore,
            PunctualityScore = punctualityScore,
            HomeworkFollowUpScore = homeworkFollowUpScore,
            PrivateNotes = privateNotes?.Trim(),
            SubmittedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public enum FeedbackTargetType
{
    Course = 1,
    Academy = 2,
    Environment = 3,
    Support = 4
}

public sealed class GeneralFeedback : AggregateRoot<Guid>
{
    public FeedbackTargetType TargetType { get; private set; }
    public int Rating { get; private set; } // 1-5
    public string? Comment { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public Guid? CourseOfferingId { get; private set; }
    public DateTime SubmittedAtUtc { get; private set; }

    private GeneralFeedback() { }

    public static Result<GeneralFeedback> Submit(
        Guid tenantId,
        FeedbackTargetType targetType,
        int rating,
        Guid studentPersonId,
        Guid? courseOfferingId = null,
        string? comment = null)
    {
        if (rating < 1 || rating > 5)
            return Error.Validation("general_feedback.invalid_rating_range", "امتیاز باید بین ۱ تا ۵ باشد");

        if (targetType == FeedbackTargetType.Course && courseOfferingId is null)
            return Error.Validation("general_feedback.course_offering_required", "برای بازخورد دوره، شناسه ارائه دوره الزامی است");

        if (targetType != FeedbackTargetType.Course && courseOfferingId is not null)
            return Error.Validation("general_feedback.course_offering_not_allowed", "شناسه ارائه دوره فقط برای بازخورد نوع دوره مجاز است");

        return new GeneralFeedback
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            TargetType = targetType,
            Rating = rating,
            StudentPersonId = studentPersonId,
            CourseOfferingId = courseOfferingId,
            Comment = comment?.Trim(),
            SubmittedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public enum NpsCategory
{
    Promoter = 1, // 9-10
    Passive = 2,  // 7-8
    Detractor = 3 // 0-6
}

public sealed class CourseNpsSurvey : AggregateRoot<Guid>
{
    public Guid CourseId { get; private set; }
    public Guid StudentPersonId { get; private set; }
    public int NpsScore { get; private set; } // 0-10
    public NpsCategory Category => NpsScore >= 9 ? NpsCategory.Promoter : (NpsScore >= 7 ? NpsCategory.Passive : NpsCategory.Detractor);
    public string? FeedbackReason { get; private set; }
    public DateTime SubmittedAtUtc { get; private set; }

    private CourseNpsSurvey() { }

    public static Result<CourseNpsSurvey> Submit(
        Guid tenantId,
        Guid courseId,
        Guid studentPersonId,
        int npsScore,
        string? feedbackReason = null)
    {
        if (npsScore < 0 || npsScore > 10)
            return Error.Validation("nps.invalid_score", "امتیاز NPS باید بین ۰ تا ۱۰ باشد");

        return new CourseNpsSurvey
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            CourseId = courseId,
            StudentPersonId = studentPersonId,
            NpsScore = npsScore,
            FeedbackReason = feedbackReason?.Trim(),
            SubmittedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}
