using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;

namespace Acadora.Modules.Core.Services;

public enum DuplicateRiskLevel
{
    None = 0,
    Low = 1,
    Medium = 2,
    High = 3,
    ExactMatch = 4
}

public sealed record DuplicateCheckRequest(
    string FirstName,
    string LastName,
    string? NationalCode = null,
    string? MobilePhone = null,
    Guid? ExcludePersonId = null);

public sealed record DuplicateMatchCandidate(
    Guid PersonId,
    string FullName,
    string? NationalCodeMasked,
    string? MobilePhoneMasked,
    string MatchReason,
    DuplicateRiskLevel RiskLevel,
    int ConfidenceScore);

public sealed record DuplicateCheckResult(
    bool HasPotentialDuplicate,
    DuplicateRiskLevel HighestRiskLevel,
    List<DuplicateMatchCandidate> Candidates);

public static class StudentDuplicateDetectionEngine
{
    public static DuplicateCheckResult Evaluate(
        DuplicateCheckRequest request,
        IEnumerable<Person> existingPersons)
    {
        var candidates = new List<DuplicateMatchCandidate>();

        var cleanNationalCode = !string.IsNullOrWhiteSpace(request.NationalCode)
            ? PersianTextNormalizer.ToEnglishDigits(request.NationalCode.Trim())
            : null;

        string? cleanMobile = null;
        if (!string.IsNullOrWhiteSpace(request.MobilePhone))
        {
            var phoneRes = PhoneNumber.Create(request.MobilePhone);
            if (phoneRes.IsSuccess)
                cleanMobile = phoneRes.Value.Value;
        }

        var normFirst = PersianTextNormalizer.NormalizeForSearch(request.FirstName);
        var normLast = PersianTextNormalizer.NormalizeForSearch(request.LastName);

        foreach (var person in existingPersons)
        {
            if (request.ExcludePersonId.HasValue && person.Id == request.ExcludePersonId.Value)
                continue;
            if (person.Type != PersonType.Student)
                continue;

            var existingNationalCode = !string.IsNullOrWhiteSpace(person.NationalCode)
                ? PersianTextNormalizer.ToEnglishDigits(person.NationalCode.Trim())
                : null;

            var pFirst = PersianTextNormalizer.NormalizeForSearch(person.FirstName);
            var pLast = PersianTextNormalizer.NormalizeForSearch(person.LastName);

            // 1. Exact National Code
            if (!string.IsNullOrEmpty(cleanNationalCode) &&
                !string.IsNullOrEmpty(existingNationalCode) &&
                string.Equals(cleanNationalCode, existingNationalCode, StringComparison.OrdinalIgnoreCase))
            {
                candidates.Add(new DuplicateMatchCandidate(
                    person.Id,
                    person.FullName,
                    MaskNationalCode(person.NationalCode),
                    MaskMobilePhone(person.MobilePhone?.Value),
                    "تطابق دقیق کدملی",
                    DuplicateRiskLevel.ExactMatch,
                    100));
                continue;
            }

            // 2. Exact Mobile Phone
            if (!string.IsNullOrEmpty(cleanMobile) &&
                person.MobilePhone != null &&
                string.Equals(cleanMobile, person.MobilePhone.Value, StringComparison.OrdinalIgnoreCase))
            {
                candidates.Add(new DuplicateMatchCandidate(
                    person.Id,
                    person.FullName,
                    MaskNationalCode(person.NationalCode),
                    MaskMobilePhone(person.MobilePhone?.Value),
                    "تطابق دقیق شماره همراه",
                    DuplicateRiskLevel.High,
                    85));
                continue;
            }

            // 3. Exact Full Name
            if (string.Equals(normFirst, pFirst, StringComparison.OrdinalIgnoreCase) &&
                string.Equals(normLast, pLast, StringComparison.OrdinalIgnoreCase))
            {
                candidates.Add(new DuplicateMatchCandidate(
                    person.Id,
                    person.FullName,
                    MaskNationalCode(person.NationalCode),
                    MaskMobilePhone(person.MobilePhone?.Value),
                    "تطابق کامل نام و نام خانوادگی",
                    DuplicateRiskLevel.Medium,
                    65));
                continue;
            }

            // 4. Fuzzy Name Match (Same last name + first name starts with or distance <= 1)
            if (string.Equals(normLast, pLast, StringComparison.OrdinalIgnoreCase) &&
                (normFirst.StartsWith(pFirst) || pFirst.StartsWith(normFirst) || ComputeLevenshtein(normFirst, pFirst) <= 1))
            {
                candidates.Add(new DuplicateMatchCandidate(
                    person.Id,
                    person.FullName,
                    MaskNationalCode(person.NationalCode),
                    MaskMobilePhone(person.MobilePhone?.Value),
                    "تشابه اسمی با نام‌خانوادگی یکسان",
                    DuplicateRiskLevel.Low,
                    40));
            }
        }

        var highestRisk = candidates.Count > 0
            ? candidates.Max(c => c.RiskLevel)
            : DuplicateRiskLevel.None;

        return new DuplicateCheckResult(
            HasPotentialDuplicate: candidates.Count > 0,
            HighestRiskLevel: highestRisk,
            Candidates: candidates.OrderByDescending(c => c.ConfidenceScore).ToList());
    }

    private static string? MaskNationalCode(string? code)
    {
        if (string.IsNullOrWhiteSpace(code) || code.Length < 6) return code;
        return code[..3] + "****" + code[^3..];
    }

    private static string? MaskMobilePhone(string? phone)
    {
        if (string.IsNullOrWhiteSpace(phone) || phone.Length < 7) return phone;
        return phone[..4] + "***" + phone[^4..];
    }

    private static int ComputeLevenshtein(string s, string t)
    {
        if (string.IsNullOrEmpty(s)) return t?.Length ?? 0;
        if (string.IsNullOrEmpty(t)) return s.Length;

        var d = new int[s.Length + 1, t.Length + 1];
        for (var i = 0; i <= s.Length; i++) d[i, 0] = i;
        for (var j = 0; j <= t.Length; j++) d[0, j] = j;

        for (var i = 1; i <= s.Length; i++)
        {
            for (var j = 1; j <= t.Length; j++)
            {
                var cost = s[i - 1] == t[j - 1] ? 0 : 1;
                d[i, j] = Math.Min(
                    Math.Min(d[i - 1, j] + 1, d[i, j - 1] + 1),
                    d[i - 1, j - 1] + cost);
            }
        }
        return d[s.Length, t.Length];
    }
}
