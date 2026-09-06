using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Modules.Core.Domain;
using Acadora.SharedKernel;
using Microsoft.Extensions.DependencyInjection;

namespace Acadora.Api.Tests;

public class FileStorageIntegrationTests : IClassFixture<AcadoraApiTestFactory>
{
    private readonly HttpClient _client;
    private readonly AcadoraApiTestFactory _factory;

    public FileStorageIntegrationTests(AcadoraApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> GetAdminTokenAsync()
    {
        var loginPayload = new { username = "admin", password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        loginRes.EnsureSuccessStatusCode();
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return loginData.GetProperty("accessToken").GetString()!;
    }

    private async Task<(string Token, Guid TenantId)> CreateAndLoginTenantBAsync()
    {
        using var scope = _factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var hasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();

        var tenantBId = Guid.NewGuid();
        var tenantB = Tenant.Create(
            "آموزشگاه ماهان",
            "شعبه غرب",
            "mahan-" + Guid.NewGuid().ToString("N")[..6],
            "02188888888",
            "info@mahan.ir").Value;
        typeof(Entity<Guid>).GetProperty("Id")!.SetValue(tenantB, tenantBId);
        db.Tenants.Add(tenantB);

        var adminRoleB = AppRole.CreateCustom(tenantBId, "AcademyOwner", "مدیر ماهان", "دسترسی کامل", AppPermissions.All).Value;
        db.Roles.Add(adminRoleB);

        var passwordHash = hasher.HashPassword("Admin@123456");
        var adminPersonB = Person.Create(tenantBId, "مدیر", "ماهانی", PersonType.Staff, PhoneNumber.Create("09127770001").Value).Value;
        db.Persons.Add(adminPersonB);

        var usernameB = "admin_tenant_b_" + Guid.NewGuid().ToString("N")[..6];
        var userB = AppUser.Create(tenantBId, adminPersonB.Id, usernameB, passwordHash, "admin_b@mahan.ir", new[] { adminRoleB.Id }, Array.Empty<Guid>()).Value;
        db.Users.Add(userB);
        await db.SaveChangesAsync();

        var loginPayload = new { username = usernameB, password = "Admin@123456", role = "AcademyOwner" };
        var loginRes = await _client.PostAsJsonAsync("/api/v1/auth/login", loginPayload);
        loginRes.EnsureSuccessStatusCode();
        var loginData = await loginRes.Content.ReadFromJsonAsync<JsonElement>();
        return (loginData.GetProperty("accessToken").GetString()!, tenantBId);
    }

    [Fact]
    public async Task Upload_And_Download_File_WorksSeamlesslyWithSha256Checksum()
    {
        // 1. Authenticate
        var token = await GetAdminTokenAsync();

        // 2. Upload sample binary file
        var rawContent = Encoding.UTF8.GetBytes("محتوای نمونه تمرین طراحی دیجیتال هنرجو در آکادورا 2026");
        var expectedSha256 = Convert.ToHexString(SHA256.HashData(rawContent)).ToLowerInvariant();

        using var content = new MultipartFormDataContent();
        var fileContent = new ByteArrayContent(rawContent);
        fileContent.Headers.ContentType = new MediaTypeHeaderValue("image/png");
        content.Add(fileContent, "file", "artwork_sample.png");
        content.Add(new StringContent("artworks"), "category");

        using var uploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/upload")
        {
            Content = content
        };
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var uploadRes = await _client.SendAsync(uploadReq);
        Assert.Equal(HttpStatusCode.Created, uploadRes.StatusCode);

        var json = await uploadRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(json.TryGetProperty("fileId", out var fileIdProp));
        var fileId = fileIdProp.GetGuid();
        Assert.NotEqual(Guid.Empty, fileId);

        Assert.Equal("artwork_sample.png", json.GetProperty("fileName").GetString());
        Assert.Equal("artworks", json.GetProperty("category").GetString());
        Assert.Equal(rawContent.Length, json.GetProperty("sizeBytes").GetInt64());
        Assert.Equal(expectedSha256, json.GetProperty("sha256Hash").GetString());

        // 3. Download the uploaded file
        using var downloadReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/storage/download/{fileId}");
        downloadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var downloadRes = await _client.SendAsync(downloadReq);
        Assert.Equal(HttpStatusCode.OK, downloadRes.StatusCode);
        Assert.Equal("image/png", downloadRes.Content.Headers.ContentType?.MediaType);

        var downloadedBytes = await downloadRes.Content.ReadAsByteArrayAsync();
        Assert.Equal(rawContent, downloadedBytes);

        // 4. Check Metadata endpoint
        using var metaReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/storage/files/{fileId}/metadata");
        metaReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var metaRes = await _client.SendAsync(metaReq);
        Assert.Equal(HttpStatusCode.OK, metaRes.StatusCode);
        var metaJson = await metaRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(fileId, metaJson.GetProperty("fileId").GetGuid());
        Assert.Equal(expectedSha256, metaJson.GetProperty("sha256Hash").GetString());
    }

    [Fact]
    public async Task TenantIsolation_TenantBCannotDownloadTenantAFiles()
    {
        // 1. Tenant A uploads a file
        var tokenA = await GetAdminTokenAsync();
        var fileBytes = Encoding.UTF8.GetBytes("فایل کاملاً خصوصی و محرمانه متعلق به تنانت الف");

        using var content = new MultipartFormDataContent();
        var fileContent = new ByteArrayContent(fileBytes);
        fileContent.Headers.ContentType = new MediaTypeHeaderValue("application/pdf");
        content.Add(fileContent, "file", "secret_contract.pdf");
        content.Add(new StringContent("documents"), "category");

        using var uploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/upload") { Content = content };
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenA);

        var uploadRes = await _client.SendAsync(uploadReq);
        Assert.Equal(HttpStatusCode.Created, uploadRes.StatusCode);
        var uploadJson = await uploadRes.Content.ReadFromJsonAsync<JsonElement>();
        var fileId = uploadJson.GetProperty("fileId").GetGuid();

        // 2. Tenant B authenticates
        var (tokenB, _) = await CreateAndLoginTenantBAsync();

        // 3. Tenant B tries to download Tenant A's file
        using var illegalDownloadReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/storage/download/{fileId}");
        illegalDownloadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenB);

        var illegalDownloadRes = await _client.SendAsync(illegalDownloadReq);
        Assert.Equal(HttpStatusCode.NotFound, illegalDownloadRes.StatusCode);

        // 4. Tenant B tries to view Tenant A's metadata
        using var illegalMetaReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/storage/files/{fileId}/metadata");
        illegalMetaReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokenB);

        var illegalMetaRes = await _client.SendAsync(illegalMetaReq);
        Assert.Equal(HttpStatusCode.NotFound, illegalMetaRes.StatusCode);
    }

    [Fact]
    public async Task Upload_DisallowedExecutableExtension_ReturnsBadRequest()
    {
        var token = await GetAdminTokenAsync();
        var exeBytes = new byte[] { 0x4D, 0x5A, 0x90, 0x00 }; // MZ DOS header

        using var content = new MultipartFormDataContent();
        var fileContent = new ByteArrayContent(exeBytes);
        content.Add(fileContent, "file", "dangerous_payload.exe");

        using var uploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/upload") { Content = content };
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var uploadRes = await _client.SendAsync(uploadReq);
        Assert.Equal(HttpStatusCode.BadRequest, uploadRes.StatusCode);

        var body = await uploadRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("storage.disallowed_extension", body.GetProperty("error").GetString());
    }

    [Fact]
    public async Task GeneratePresignedUrl_UploadAndDownload_ReturnsValidUrls()
    {
        var token = await GetAdminTokenAsync();

        // 1. Presigned Upload URL
        var uploadPayload = new
        {
            mode = "upload",
            category = "assignments",
            fileName = "homework_project.zip",
            contentType = "application/zip",
            expiryMinutes = 15
        };

        using var presignUploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/presigned-url")
        {
            Content = JsonContent.Create(uploadPayload)
        };
        presignUploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var presignUploadRes = await _client.SendAsync(presignUploadReq);
        Assert.Equal(HttpStatusCode.OK, presignUploadRes.StatusCode);
        var uploadJson = await presignUploadRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(uploadJson.TryGetProperty("url", out var uploadUrlProp));
        Assert.Contains("homework_project.zip", uploadUrlProp.GetString());

        // 2. Presigned Download URL for uploaded file
        var rawContent = Encoding.UTF8.GetBytes("پروژه فشرده");
        using var content = new MultipartFormDataContent();
        content.Add(new ByteArrayContent(rawContent), "file", "temp_doc.pdf");

        using var uploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/upload") { Content = content };
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var uploadRes = await _client.SendAsync(uploadReq);
        var fileId = (await uploadRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("fileId").GetGuid();

        var downloadPayload = new
        {
            mode = "download",
            fileId = fileId,
            expiryMinutes = 60
        };

        using var presignDownloadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/presigned-url")
        {
            Content = JsonContent.Create(downloadPayload)
        };
        presignDownloadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);

        var presignDownloadRes = await _client.SendAsync(presignDownloadReq);
        Assert.Equal(HttpStatusCode.OK, presignDownloadRes.StatusCode);
        var downloadJson = await presignDownloadRes.Content.ReadFromJsonAsync<JsonElement>();
        Assert.True(downloadJson.TryGetProperty("url", out var downloadUrlProp));
        Assert.Contains(fileId.ToString(), downloadUrlProp.GetString());
    }

    [Fact]
    public async Task DeleteFile_RemovesFileAndPreventsSubsequentAccess()
    {
        var token = await GetAdminTokenAsync();

        // 1. Upload
        using var content = new MultipartFormDataContent();
        content.Add(new ByteArrayContent(Encoding.UTF8.GetBytes("فایلی که حذف خواهد شد")), "file", "to_delete.txt");

        using var uploadReq = new HttpRequestMessage(HttpMethod.Post, "/api/v1/storage/upload") { Content = content };
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var uploadRes = await _client.SendAsync(uploadReq);
        var fileId = (await uploadRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("fileId").GetGuid();

        // 2. Delete
        using var deleteReq = new HttpRequestMessage(HttpMethod.Delete, $"/api/v1/storage/files/{fileId}");
        deleteReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var deleteRes = await _client.SendAsync(deleteReq);
        Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);

        // 3. Subsequent download returns 404
        using var downloadReq = new HttpRequestMessage(HttpMethod.Get, $"/api/v1/storage/download/{fileId}");
        downloadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var downloadRes = await _client.SendAsync(downloadReq);
        Assert.Equal(HttpStatusCode.NotFound, downloadRes.StatusCode);
    }
}
