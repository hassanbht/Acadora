using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed class OnlinePlacementQuestion : Entity<Guid>
{
    public Guid QuizId { get; private set; }
    public string QuestionText { get; private set; } = string.Empty;
    public List<string> Options { get; private set; } = new();
    public int CorrectOptionIndex { get; private set; }
    public int Points { get; private set; } = 10;

    internal OnlinePlacementQuestion() { }

    public static OnlinePlacementQuestion Create(
        Guid tenantId,
        Guid quizId,
        string questionText,
        List<string> options,
        int correctOptionIndex,
        int points = 10)
    {
        return new OnlinePlacementQuestion
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            QuizId = quizId,
            QuestionText = questionText.Trim(),
            Options = options,
            CorrectOptionIndex = correctOptionIndex,
            Points = points,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed class OnlinePlacementQuiz : AggregateRoot<Guid>
{
    private readonly List<OnlinePlacementQuestion> _questions = new();

    public string Title { get; private set; } = string.Empty;
    public string Subject { get; private set; } = string.Empty; // e.g. "DigitalArt", "Animation", "Programming"
    public int TotalScore => _questions.Sum(q => q.Points);
    public bool IsActive { get; private set; } = true;

    public IReadOnlyCollection<OnlinePlacementQuestion> Questions => _questions.AsReadOnly();

    private OnlinePlacementQuiz() { }

    public static OnlinePlacementQuiz Create(
        Guid tenantId,
        string title,
        string subject)
    {
        return new OnlinePlacementQuiz
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            Title = title.Trim(),
            Subject = subject.Trim(),
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void AddQuestion(string questionText, List<string> options, int correctIndex, int points = 10)
    {
        var q = OnlinePlacementQuestion.Create(TenantId, Id, questionText, options, correctIndex, points);
        _questions.Add(q);
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

public sealed record PlacementEvaluationResult(
    int TotalQuestions,
    int CorrectAnswers,
    int TotalScoreEarned,
    double ScorePercentage,
    string RecommendedLevel,
    string RecommendationNotes);

public sealed class LevelRecommendationEngine
{
    public PlacementEvaluationResult EvaluateSubmission(
        OnlinePlacementQuiz quiz,
        Dictionary<Guid, int> selectedOptions)
    {
        var totalQuestions = quiz.Questions.Count;
        var correctAnswers = 0;
        var scoreEarned = 0;

        foreach (var q in quiz.Questions)
        {
            if (selectedOptions.TryGetValue(q.Id, out var selectedIndex) && selectedIndex == q.CorrectOptionIndex)
            {
                correctAnswers++;
                scoreEarned += q.Points;
            }
        }

        var totalPossible = quiz.TotalScore > 0 ? quiz.TotalScore : 1;
        var percentage = Math.Round((scoreEarned / (double)totalPossible) * 100, 1);

        string level;
        string notes;

        if (percentage >= 80)
        {
            level = "پیشرفته (Advanced)";
            notes = "داوطلب تسلط کامل بر مفاهیم پایه و میانی دارد و برای ورود به دوره‌های پیشرفته و پروژه‌محور مناسب است.";
        }
        else if (percentage >= 50)
        {
            level = "متوسط (Intermediate)";
            notes = "داوطلب دارای دانش پایه‌ای مناسب بوده و ورود به دوره‌های سطح ۲ و تکمیلی پیشنهاد می‌گردد.";
        }
        else
        {
            level = "مقدماتی (Beginner)";
            notes = "پیشنهاد می‌شود داوطلب از دوره‌های پایه و مقدماتی یادگیری را آغاز نماید.";
        }

        return new PlacementEvaluationResult(totalQuestions, correctAnswers, scoreEarned, percentage, level, notes);
    }
}
