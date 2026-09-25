using Acadora.Api.Authorization;
using Acadora.Infrastructure.Adapters;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Mvc;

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
    public static RouteGroupBuilder MapStorageEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/v1/storage")
            .WithTags("File Storage & Document Management");

        // 1. Upload File (Multipart / Form-Data)
        group.MapPost("/upload", async (
            HttpRequest request,
            ITenantContext tenant,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            if (!request.HasFormContentType)
                return Results.BadRequest(new { error = "storage.invalid_content_type", message = "درخواست باید از نوع multipart/form-data باشد" });

            var form = await request.ReadFormAsync(ct);
            var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault();

            if (file == null || file.Length == 0)
                return Results.BadRequest(new { error = "storage.file_empty", message = "فایلی جهت آپلود انتخاب نشده یا فایل خالی است" });

            var category = form["category"].FirstOrDefault() ?? "general";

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
            return Results.Created(descriptor.DownloadUrl, descriptor);
        })
        .DisableAntiforgery()
        .RequireAuthorization();

        // 2. Download File
        group.MapGet("/download/{fileId:guid}", async (
            Guid fileId,
            [FromQuery] bool? inline,
            ITenantContext tenant,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var result = await storage.OpenReadAsync(tenant.TenantId, fileId, ct);
            if (result.IsFailure)
            {
                if (result.Error.Code.Contains("not_found"))
                    return Results.NotFound(new { error = result.Error.Code, message = result.Error.Message });

                return Results.BadRequest(new { error = result.Error.Code, message = result.Error.Message });
            }

            var streamPayload = result.Value;
            var dispositionName = inline == true ? null : streamPayload.FileName;

            return Results.File(
                streamPayload.Content,
                contentType: streamPayload.ContentType,
                fileDownloadName: dispositionName,
                enableRangeProcessing: true);
        })
        .RequireAuthorization();

        // 3. Get File Metadata
        group.MapGet("/files/{fileId:guid}/metadata", async (
            Guid fileId,
            ITenantContext tenant,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var result = await storage.GetMetadataAsync(tenant.TenantId, fileId, ct);
            if (result.IsFailure)
            {
                return Results.NotFound(new { error = result.Error.Code, message = result.Error.Message });
            }

            return Results.Ok(result.Value);
        })
        .RequireAuthorization();

        // 4. Delete File
        group.MapDelete("/files/{fileId:guid}", async (
            Guid fileId,
            ITenantContext tenant,
            IFileStorage storage,
            CancellationToken ct) =>
        {
            if (tenant.TenantId == Guid.Empty)
                return Results.Unauthorized();

            var result = await storage.DeleteAsync(tenant.TenantId, fileId, ct);
            if (result.IsFailure)
            {
                return Results.NotFound(new { error = result.Error.Code, message = result.Error.Message });
            }

            return Results.Ok(new { message = "فایل با موفقیت حذف گردید" });
        })
        // SEC-12: حذف فایل قبلاً برای هر کاربر واردشده (روی فایل هر کسی) باز بود؛ اکنون فقط کارمند دارای files.manage.
        .RequireCapability(AppPermissions.FilesManage);

        // 5. Generate Presigned URL
        group.MapPost("/presigned-url", async (
            GeneratePresignedUrlRequestDto dto,
            ITenantContext tenant,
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

                var presignedDownload = await storage.GeneratePresignedDownloadUrlAsync(tenant.TenantId, dto.FileId.Value, expiry, ct);
                if (presignedDownload.IsFailure)
                    return Results.NotFound(new { error = presignedDownload.Error.Code, message = presignedDownload.Error.Message });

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

                return Results.Ok(presignedUpload.Value);
            }
        })
        .RequireAuthorization();

        return group;
    }
}
