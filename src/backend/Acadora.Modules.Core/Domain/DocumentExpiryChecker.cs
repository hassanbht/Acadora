namespace Acadora.Modules.Core.Domain;

public sealed record DocumentExpiryReport(
    IReadOnlyList<PersonDocument> ExpiredDocuments,
    IReadOnlyList<PersonDocument> ExpiringSoonDocuments);

public sealed class DocumentExpiryChecker
{
    public DocumentExpiryReport CheckExpiringDocuments(
        IEnumerable<PersonDocument> documents,
        DateOnly referenceDate,
        int thresholdDays = 30)
    {
        var thresholdDate = referenceDate.AddDays(thresholdDays);

        var docsWithExpiry = documents
            .Where(d => d.IsActive && d.ExpiryDate.HasValue)
            .ToList();

        var expired = docsWithExpiry
            .Where(d => d.ExpiryDate!.Value < referenceDate)
            .ToList();

        var expiringSoon = docsWithExpiry
            .Where(d => d.ExpiryDate!.Value >= referenceDate && d.ExpiryDate!.Value <= thresholdDate)
            .ToList();

        return new DocumentExpiryReport(expired, expiringSoon);
    }
}
