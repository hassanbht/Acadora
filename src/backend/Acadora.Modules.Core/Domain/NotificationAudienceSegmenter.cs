namespace Acadora.Modules.Core.Domain;

public sealed record AudienceMember(
    Guid PersonId,
    string FullName,
    string PhoneNumber,
    string Role,
    Guid? BranchId,
    Guid? CourseCategoryId,
    long OutstandingDebtRials);

public sealed record AudienceSegmentFilter(
    bool? HasDebtOnly = null,
    Guid? BranchId = null,
    Guid? CourseCategoryId = null,
    string? Role = null);

public sealed class NotificationAudienceSegmenter
{
    public IReadOnlyList<AudienceMember> FilterAudience(
        IEnumerable<AudienceMember> allMembers,
        AudienceSegmentFilter filter)
    {
        var query = allMembers.AsQueryable();

        if (filter.HasDebtOnly.HasValue && filter.HasDebtOnly.Value)
        {
            query = query.Where(m => m.OutstandingDebtRials > 0);
        }

        if (filter.BranchId.HasValue)
        {
            query = query.Where(m => m.BranchId == filter.BranchId.Value);
        }

        if (filter.CourseCategoryId.HasValue)
        {
            query = query.Where(m => m.CourseCategoryId == filter.CourseCategoryId.Value);
        }

        if (!string.IsNullOrWhiteSpace(filter.Role))
        {
            query = query.Where(m => string.Equals(m.Role, filter.Role.Trim(), StringComparison.OrdinalIgnoreCase));
        }

        return query.ToList();
    }
}
