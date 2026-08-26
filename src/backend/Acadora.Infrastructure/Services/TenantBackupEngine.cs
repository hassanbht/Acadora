using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Infrastructure.Services;

public sealed class TenantBackupManifest
{
    public Guid TenantId { get; set; }
    public DateTime ExportedAtUtc { get; set; }
    public int StudentsCount { get; set; }
    public int TeachersCount { get; set; }
    public int CoursesCount { get; set; }
    public int InvoicesCount { get; set; }
    public string Sha256Checksum { get; set; } = string.Empty;
    public string DataPayloadJson { get; set; } = string.Empty;
}

public sealed class TenantBackupEngine
{
    private readonly AppDbContext _db;

    public TenantBackupEngine(AppDbContext db)
    {
        _db = db;
    }

    public async Task<TenantBackupManifest> CreateIsolatedBackupArchiveAsync(Guid tenantId, CancellationToken cancellationToken = default)
    {
        // 1. Query isolated tenant data
        var students = await _db.StudentProfiles
            .Where(s => s.TenantId == tenantId && s.DeletedAtUtc == null)
            .ToListAsync(cancellationToken);

        var teachers = await _db.TeacherProfiles
            .Where(t => t.TenantId == tenantId && t.DeletedAtUtc == null)
            .ToListAsync(cancellationToken);

        var courses = await _db.Courses
            .Where(c => c.TenantId == tenantId && c.DeletedAtUtc == null)
            .ToListAsync(cancellationToken);

        var invoices = await _db.Invoices
            .Where(i => i.TenantId == tenantId && i.DeletedAtUtc == null)
            .ToListAsync(cancellationToken);

        var exportPayload = new
        {
            tenantId,
            exportedAtUtc = DateTime.UtcNow,
            students = students.Select(s => new { s.Id, s.PersonId, s.Status, s.SchoolName, s.GradeLevel }),
            teachers = teachers.Select(t => new { t.Id, t.PersonId, t.PaymentModel, t.Bio }),
            courses = courses.Select(c => new { c.Id, c.Title, c.Code, c.DefaultSessionsCount }),
            invoices = invoices.Select(i => new { i.Id, i.InvoiceNumber, totalTomans = i.TotalAmount.ToTomans(), paidTomans = i.PaidAmount.ToTomans(), status = i.Status.ToString() })
        };

        var payloadJson = JsonSerializer.Serialize(exportPayload, new JsonSerializerOptions { WriteIndented = true });
        var checksum = ComputeSha256(payloadJson);

        return new TenantBackupManifest
        {
            TenantId = tenantId,
            ExportedAtUtc = DateTime.UtcNow,
            StudentsCount = students.Count,
            TeachersCount = teachers.Count,
            CoursesCount = courses.Count,
            InvoicesCount = invoices.Count,
            Sha256Checksum = checksum,
            DataPayloadJson = payloadJson
        };
    }

    public static bool VerifyBackupIntegrity(TenantBackupManifest manifest)
    {
        if (string.IsNullOrWhiteSpace(manifest.DataPayloadJson) || string.IsNullOrWhiteSpace(manifest.Sha256Checksum))
            return false;

        var recalculatedChecksum = ComputeSha256(manifest.DataPayloadJson);
        return string.Equals(manifest.Sha256Checksum, recalculatedChecksum, StringComparison.OrdinalIgnoreCase);
    }

    private static string ComputeSha256(string content)
    {
        using var sha256 = SHA256.Create();
        var bytes = Encoding.UTF8.GetBytes(content);
        var hash = sha256.ComputeHash(bytes);
        return Convert.ToHexString(hash).ToLowerInvariant();
    }
}
