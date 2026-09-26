using Acadora.Api.Authorization;
using Acadora.Api.Security;
using Acadora.Infrastructure.Adapters;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Api.Endpoints;

public sealed record GeneratePresignedUrlRequestDto(
    string Mode, // "upload" or "download"
    string? Category,
    string? FileName,
    string? ContentType,
    Guid? FileId,
    int? ExpiryMinutes);

public static class StorageEndpoints
{
    // Phase 2 (P0): every read/delete goes through FileAccessPolicy against the stored_file ownership row.
    // A file id that is unknown, in another tenant, deleted or outside the caller's scope is always 404 — the
    // same answer — so file ids cannot be probed. Storage file names / presigned URLs are never authorization.
    private static IResult FileNotFound() =>
        Results.NotFound(new { error = "storage.not_found", message = "فایل یافت نشد" });

    /// <summary>
    /// Loads the ownership row and checks read access. Files uploaded before Phase 2 have no row ("legacy"): only
    /// academy-wide staff with files.manage may open them; that first access records a staff-only ownership row.
    /// </summary>
    private static async Task<StoredFileRecord?> LoadReadableAsync(
        Guid fileId, ITenantContext tenant, IAccessScope scope, AppDbContext db, IFileStorage storage, CancellationToken ct)
    {
        var record = await db.StoredFiles.FirstOrDefaultAsync(f => f.Id == fileId, ct);
        if (record != null)
            return await FileAccessPolicy.CanReadAsync(record, scope, db, ct) ? record : null;

        // A soft-deleted row is hidden by the query filter; never fall back to the legacy path for it.
        if (await db.StoredFiles.IgnoreQueryFilters().AnyAsync(f => f.Id == fileId, ct))
            return null;
        if (!scope.IsAcademyWide || !tenant.HasPermission(AppPermissions.FilesManage))
            return null;

        var meta = await storage.GetMetadataAsync(tenant.TenantId, fileId, ct);
        if (meta.IsFailure)
            return null;
        var d = meta.Value;
        var legacy = StoredFileRecord.Create(tenant.TenantId, d.FileId, d.Category, d.FileName, d.ContentType,
            d.SizeBytes, d.Sha256Hash, d.StorageKey, scope.UserId, scope.PersonId,
            ownerPersonId: null, classGroupId: null, branchId: null, StoredFileVisibility.StaffOnly);
        if (legacy.IsFailure)
            return null;
        db.StoredFiles.Add(legacy.Value);
        await db.SaveChangesAsync(ct);
        return legacy.Value;
    }

    private static object ToJson(StoredFileRecord f) => new
    {
        fileId = f.Id,
        category = f.Category,
        fileName = f.OriginalFileName,
        contentType = f.ContentType,
        sizeBytes = f.SizeBytes,
        sha256Hash = f.Sha256Hash,
        ownerPersonId = f.OwnerPersonId,
        classGroupId = f.ClassGroupId,
        branchId = f.BranchId,
        visibility = f.Visibility.ToString(),
        createdAtUtc = f.CreatedAtUtc,
        downloadUrl = $"/api/v1/storage/download/{f.Id}"
    };

    private static IResult ToHttp(Error error) => error.Type switch
    {
        ErrorType.NotFound => Results.NotFound(new { error = error.Code, message = error.Message }),
        ErrorType.Forbidden => Results.Json(new { error = error.Code, message = error.Message }, statusCode: StatusCodes.Status403Forbidden),
        ErrorType.Unauthorized => Results.Unauthorized(),
        _ => Results.BadRequest(new { error = error.Code, message = error.Message })
    };

    public static RouteGroupBuilder MapStorageEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/v1/storage")
            .WithTags("File Storage & Document Management");

        // 1. Upload File (Multipart / Form-Data)
        // Optional form fields ownerPersonId, classGroupId, branchId, visibility (Private|StaffOnly|Academy) are
        // requests authorized by FileAccessPolicy.DecideUploadAsync; the uploader always comes from the token.
        group.MapPost("/upload", async (
            HttpRequest request,
            ITenantContext tenant,
            IAccessScope scope,
            AppDbContext db,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty || !scope.IsAuthenticated)
                return Results.Unauthorized();

            if (!request.HasFormContentType)
                return Results.BadRequest(new { error = "storage.invalid_content_type", message = "درخواست باید از نوع multipart/form-data باشد" });

            var form = await request.ReadFormAsync(ct);
            var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault();

            if (file == null || file.Length == 0)
                return Results.BadRequest(new { error = "storage.file_empty", message = "فایلی جهت آپلود انتخاب نشده یا فایل خالی است" });

            var category = form["category"].FirstOrDefault() ?? "general";
            static Guid? ParseGuid(string? v) => Guid.TryParse(v, out var g) ? g : null;
            StoredFileVisibility? visibility =
                Enum.TryParse<StoredFileVisibility>(form["visibility"].FirstOrDefault(), true, out var vis) && Enum.IsDefined(vis)
                    ? vis
                    : null;

            var decision = await FileAccessPolicy.DecideUploadAsync(scope, db,
                ParseGuid(form["ownerPersonId"].FirstOrDefault()),
                ParseGuid(form["classGroupId"].FirstOrDefault()),
                ParseGuid(form["branchId"].FirstOrDefault()),
                visibility, ct);
            if (decision.IsFailure)
                return ToHttp(decision.Error);

            await using var stream = file.OpenReadStream();
            var result = await storage.SaveAsync(
                tenant.TenantId,
                category,
                file.FileName,
                file.ContentType,
                stream,
                ct);

            if (result.IsFailure)
            {
                return Results.BadRequest(new
                {
                    error = result.Error.Code,
                    message = result.Error.Message
                });
            }

            var descriptor = result.Value;
            var owned = decision.Value;
            var record = StoredFileRecord.Create(tenant.TenantId, descriptor.FileId, descriptor.Category, descriptor.FileName,
                descriptor.ContentType, descriptor.SizeBytes, descriptor.Sha256Hash, descriptor.StorageKey,
                scope.UserId, scope.PersonId, owned.OwnerPersonId, owned.ClassGroupId, owned.BranchId, owned.Visibility);
            if (record.IsFailure)
                return ToHttp(record.Error);
            db.StoredFiles.Add(record.Value);
            await db.SaveChangesAsync(ct);

            return Results.Created(descriptor.DownloadUrl, new
            {
                fileId = descriptor.FileId,
                tenantId = descriptor.TenantId,
                category = descriptor.Category,
                storageKey = descriptor.StorageKey,
                fileName = descriptor.FileName,
                contentType = descriptor.ContentType,
                sizeBytes = descriptor.SizeBytes,
                sha256Hash = descriptor.Sha256Hash,
                createdAtUtc = descriptor.CreatedAtUtc,
                downloadUrl = descriptor.DownloadUrl,
                ownerPersonId = owned.OwnerPersonId,
                classGroupId = owned.ClassGroupId,
                branchId = owned.BranchId,
                visibility = owned.Visibility.ToString()
            });
        })
        .DisableAntiforgery()
        .RequireAuthorization();

        // 2. Download / Preview (inline=true). Ownership is re-checked on every request, also for presigned links.
        group.MapGet("/download/{fileId:guid}", async (
            Guid fileId,
            [FromQuery] bool? inline,
            ITenantContext tenant,
            IAccessScope scope,
            AppDbContext db,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var record = await LoadReadableAsync(fileId, tenant, scope, db, storage, ct);
            if (record == null)
                return FileNotFound();

            var result = await storage.OpenReadAsync(tenant.TenantId, fileId, ct);
            if (result.IsFailure)
                return FileNotFound();

            var streamPayload = result.Value;
            var dispositionName = inline == true ? null : streamPayload.FileName;

            return Results.File(
                streamPayload.Content,
                contentType: streamPayload.ContentType,
                fileDownloadName: dispositionName,
                enableRangeProcessing: true);
        })
        .RequireAuthorization()
        .DeclaresDataScope("FileAccessPolicy");

        // 3. Get File Metadata
        group.MapGet("/files/{fileId:guid}/metadata", async (
            Guid fileId,
            ITenantContext tenant,
            IAccessScope scope,
            AppDbContext db,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var record = await LoadReadableAsync(fileId, tenant, scope, db, storage, ct);
            return record == null ? FileNotFound() : Results.Ok(ToJson(record));
        })
        .RequireAuthorization()
        .DeclaresDataScope("FileAccessPolicy");

        // 4. Delete File — soft delete of the ownership row (AGENTS.md rule 4, audited by AuditSaveChangesInterceptor);
        // the blob is retained. Allowed for the uploader, or staff with files.manage whose scope covers the file.
        // SEC-12 (Phase 0) restricted this to files.manage; Phase 2 keeps that for other people's files and lets an
        // uploader withdraw their own upload. No actor/owner id is accepted from the request.
        group.MapDelete("/files/{fileId:guid}", async (
            Guid fileId,
            ITenantContext tenant,
            IAccessScope scope,
            AppDbContext db,
            IFileStorage storage,
            IClock clock,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var record = await db.StoredFiles.FirstOrDefaultAsync(f => f.Id == fileId, ct);
            var isOwnUpload = record != null && record.UploadedByUserId == scope.UserId;
            // Without files.manage only one's own upload can be withdrawn: anything else is 403 whether or not the
            // file exists (SEC-12 contract; existence is not revealed). Staff with files.manage get 404 out of scope.
            if (!isOwnUpload && !tenant.HasPermission(AppPermissions.FilesManage))
                return PrivilegeGuard.Forbidden("auth.forbidden", "مجوز حذف این فایل را ندارید");

            record ??= await LoadReadableAsync(fileId, tenant, scope, db, storage, ct); // legacy: academy-wide files.manage only
            if (record == null || !await FileAccessPolicy.CanDeleteAsync(record, scope, tenant, db, ct))
                return FileNotFound();

            record.MarkDeleted(scope.UserId, clock.UtcNow);
            await db.SaveChangesAsync(ct);

            return Results.Ok(new { message = "فایل با موفقیت حذف گردید" });
        })
        .RequireAuthorization()
        .DeclaresDataScope("FileAccessPolicy");

        // 5. Generate Presigned URL. A download link is issued only for a file the caller may read; the download
        // endpoint re-checks ownership anyway, so the signature is never treated as authorization.
        group.MapPost("/presigned-url", async (
            GeneratePresignedUrlRequestDto dto,
            ITenantContext tenant,
            IAccessScope scope,
            AppDbContext db,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var expiry = TimeSpan.FromMinutes(Math.Clamp(dto.ExpiryMinutes ?? 30, 1, 1440));

            if (string.Equals(dto.Mode, "download", StringComparison.OrdinalIgnoreCase))
            {
                if (!dto.FileId.HasValue)
                    return Results.BadRequest(new { error = "storage.file_id_required", message = "برای دریافت لینک دانلود مستقیم، FileId الزامی است" });

                var record = await LoadReadableAsync(dto.FileId.Value, tenant, scope, db, storage, ct);
                if (record == null)
                    return FileNotFound();

                var presignedDownload = await storage.GeneratePresignedDownloadUrlAsync(tenant.TenantId, dto.FileId.Value, expiry, ct);
                if (presignedDownload.IsFailure)
                    return FileNotFound();

                return Results.Ok(presignedDownload.Value);
            }
            else
            {
                if (string.IsNullOrWhiteSpace(dto.FileName))
                    return Results.BadRequest(new { error = "storage.file_name_required", message = "برای ایجاد لینک آپلود مستقیم، نام فایل الزامی است" });

                var presignedUpload = await storage.GeneratePresignedUploadUrlAsync(
                    tenant.TenantId,
                    dto.Category ?? "general",
                    dto.FileName,
                    dto.ContentType ?? "application/octet-stream",
                    expiry,
                    ct);

                if (presignedUpload.IsFailure)
                    return Results.BadRequest(new { error = presignedUpload.Error.Code, message = presignedUpload.Error.Message });

                // The URL targets POST /upload, which requires the caller's token and runs the same ownership decision.
                return Results.Ok(presignedUpload.Value);
            }
        })
        .RequireAuthorization()
        .DeclaresDataScope("FileAccessPolicy");

        return group;
    }
}
