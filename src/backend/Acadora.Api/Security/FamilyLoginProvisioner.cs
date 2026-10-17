using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Acadora.SharedKernel.IranLocale;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Security;

/// <summary>One family login as shown to reception after a registration (never contains a password hash).</summary>
public sealed record FamilyLoginInfo(Guid PersonId, string Role, string FullName, string Username, bool IsNew, string? InitialPassword);

/// <summary>
/// Login accounts for students and guardians created by reception (registration wizard, student/guardian forms).
/// <list type="bullet">
/// <item><b>Username:</b> the person's own mobile when it is not already some other account's username, otherwise the
/// national code. A student whose mobile is the guardian's mobile therefore signs in with the national code, and the
/// guardian keeps the mobile.</item>
/// <item><b>Password:</b> the academy's initial password (<c>Auth:FamilyLogin:InitialPassword</c>, default 123456) — a
/// deliberate product decision. Login reports <c>mustChangePassword</c> while it is still in use, and change-password
/// refuses to set it again.</item>
/// <item><b>Never takes over an existing account</b> (SEC-05): a person who already has a login keeps it; a username that
/// belongs to someone else is skipped.</item>
/// </list>
/// </summary>
public static class FamilyLoginProvisioner
{
    public const string InitialPasswordSetting = "Auth:FamilyLogin:InitialPassword";
    public const string ForceChangeSetting = "Auth:FamilyLogin:ForcePasswordChange";
    public const string DefaultInitialPassword = "123456";
    public const string StudentRole = "Student";
    public const string GuardianRole = "Guardian";

    /// <summary>Server-wide budget of failed logins that use the initial password (anti-spraying, SEC-03).</summary>
    public const string InitialPasswordFailureKey = "login:initial-password-failures";
    public const int InitialPasswordFailureLimit = 30;
    public const int InitialPasswordFailureWindowSeconds = 300;

    public static string InitialPassword(IConfiguration config)
    {
        var value = config[InitialPasswordSetting];
        return string.IsNullOrWhiteSpace(value) ? DefaultInitialPassword : value.Trim();
    }

    public static bool ForcePasswordChange(IConfiguration config) => config.GetValue(ForceChangeSetting, true);

    /// <summary>
    /// Ensures <paramref name="person"/> has a login. Returns the existing or new account, or <c>null</c> when the person
    /// has neither a free mobile nor a valid national code to sign in with. Changes are added to the context, not saved.
    /// </summary>
    public static async Task<FamilyLoginInfo?> EnsureAsync(
        AppDbContext db, IPasswordHasher hasher, IConfiguration config, Guid tenantId, Person person, string roleName,
        string? excludedMobile = null, CancellationToken ct = default)
    {
        var existing = db.Users.Local.FirstOrDefault(u => u.PersonId == person.Id && u.DeletedAtUtc == null)
                       ?? await db.Users.IgnoreQueryFilters()
                           .FirstOrDefaultAsync(u => u.TenantId == tenantId && u.PersonId == person.Id && u.DeletedAtUtc == null, ct);
        if (existing != null)
            return new FamilyLoginInfo(person.Id, roleName, person.FullName, existing.Username, false, null);

        foreach (var candidate in Candidates(person, excludedMobile))
        {
            if (await IsTakenAsync(db, tenantId, candidate, ct)) continue;

            var role = db.Roles.Local.FirstOrDefault(r => r.TenantId == tenantId && r.DeletedAtUtc == null && r.Name.Equals(roleName, StringComparison.OrdinalIgnoreCase))
                ?? await db.Roles.IgnoreQueryFilters()
                    .FirstOrDefaultAsync(r => r.TenantId == tenantId && r.DeletedAtUtc == null && r.Name.ToLower() == roleName.ToLower(), ct);

            if (role == null)
            {
                var sysRoles = AppRole.CreateDefaultSystemRoles(tenantId);
                var matching = sysRoles.FirstOrDefault(r => r.Name.Equals(roleName, StringComparison.OrdinalIgnoreCase));
                if (matching != null)
                {
                    db.Roles.Add(matching);
                    role = matching;
                }
            }

            var initialPassword = InitialPassword(config);
            var user = AppUser.Create(tenantId, person.Id, candidate, hasher.HashPassword(initialPassword), person.Email,
                role != null ? [role.Id] : null);
            if (user.IsFailure) return null;
            db.Users.Add(user.Value);
            return new FamilyLoginInfo(person.Id, roleName, person.FullName, user.Value.Username, true, initialPassword);
        }
        return null;
    }

    /// <summary>Existing logins of the given people (for the registration detail shown to staff; no passwords).</summary>
    public static async Task<List<FamilyLoginInfo>> DescribeAsync(AppDbContext db, IEnumerable<(Guid PersonId, string Role)> people, CancellationToken ct = default)
    {
        var list = people.Where(p => p.PersonId != Guid.Empty).DistinctBy(p => p.PersonId).ToList();
        var ids = list.Select(p => p.PersonId).ToList();
        var users = await db.Users.AsNoTracking().Where(u => ids.Contains(u.PersonId) && u.DeletedAtUtc == null)
            .Select(u => new { u.PersonId, u.Username }).ToListAsync(ct);
        var names = await db.Persons.AsNoTracking().Where(p => ids.Contains(p.Id))
            .Select(p => new { p.Id, p.FirstName, p.LastName }).ToListAsync(ct);
        return list
            .Select(p => (p, user: users.FirstOrDefault(u => u.PersonId == p.PersonId), name: names.FirstOrDefault(n => n.Id == p.PersonId)))
            .Where(x => x.user != null)
            .Select(x => new FamilyLoginInfo(x.p.PersonId, x.p.Role, x.name == null ? string.Empty : $"{x.name.FirstName} {x.name.LastName}",
                x.user!.Username, false, null))
            .ToList();
    }

    /// <summary>
    /// Sign-in identifier as typed (Persian/Arabic digits, +98/9xx mobile forms) → the stored username form
    /// (lower-case; mobile as 09xxxxxxxxx; national code as 10 ASCII digits).
    /// </summary>
    public static string NormalizeIdentifier(string? raw)
    {
        var clean = PersianTextNormalizer.ToEnglishDigits((raw ?? string.Empty).Trim()).ToLowerInvariant();
        var phone = PhoneNumber.Create(clean);
        return phone.IsSuccess ? phone.Value.Value : clean;
    }

    /// <summary>
    /// Every stored form the typed identifier may correspond to. "9123456789" is both a mobile without its leading 0 and
    /// a valid national code starting with 9, so both are tried.
    /// </summary>
    public static IReadOnlyList<string> IdentifierForms(string? raw)
    {
        var clean = PersianTextNormalizer.ToEnglishDigits((raw ?? string.Empty).Trim()).ToLowerInvariant();
        var forms = new List<string> { clean };
        var normalized = NormalizeIdentifier(raw);
        if (normalized != clean) forms.Add(normalized);
        return forms;
    }

    private static IEnumerable<string> Candidates(Person person, string? excludedMobile)
    {
        var mobile = person.MobilePhone?.Value;
        if (!string.IsNullOrWhiteSpace(mobile) && mobile != excludedMobile) yield return mobile;
        var nationalCode = string.IsNullOrWhiteSpace(person.NationalCode) ? null : PersianTextNormalizer.ToEnglishDigits(person.NationalCode.Trim());
        if (nationalCode != null && IranIdentityValidators.IsValidNationalCode(nationalCode)) yield return nationalCode;
    }

    private static async Task<bool> IsTakenAsync(AppDbContext db, Guid tenantId, string username, CancellationToken ct) =>
        db.Users.Local.Any(u => u.TenantId == tenantId && u.Username == username)
        || await db.Users.IgnoreQueryFilters().AnyAsync(u => u.TenantId == tenantId && u.Username == username, ct);
}
