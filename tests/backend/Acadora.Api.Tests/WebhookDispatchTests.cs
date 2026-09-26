using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace Acadora.Api.Tests;

/// <summary>
/// Captures every outbound HTTP request instead of hitting a real network endpoint, so tests can
/// assert on what WebhookDispatcherEngine actually sent without any external dependency.
/// </summary>
public sealed class CapturingHttpMessageHandler : HttpMessageHandler
{
    public List<(HttpRequestMessage Request, string Body)> CapturedRequests { get; } = new();

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var body = request.Content != null ? await request.Content.ReadAsStringAsync(cancellationToken) : string.Empty;
        CapturedRequests.Add((request, body));
        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("{}") };
    }
}

/// <summary>
/// Same InMemory-DB startup as <see cref="AcadoraApiTestFactory"/>, but swaps the real
/// <see cref="WebhookDispatcherEngine"/> HttpClient for one backed by <see cref="CapturingHttpMessageHandler"/>
/// so webhook delivery can be asserted in-process without any real network I/O.
/// </summary>
public sealed class WebhookCapturingApiTestFactory : WebApplicationFactory<Program>
{
    private readonly string _dbName = "AcadoraWebhookTestDb_" + Guid.NewGuid();
    public CapturingHttpMessageHandler Handler { get; } = new();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.ConfigureAppConfiguration((_, config) =>
        {
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["UseInMemoryDatabase"] = "true",
                ["InMemoryDbName"] = _dbName
            });
        });
        builder.ConfigureTestServices(services =>
        {
            services.RemoveAll<WebhookDispatcherEngine>();
            services.AddSingleton(new WebhookDispatcherEngine(new HttpClient(Handler)));
            AcadoraApiTestFactory.UseSystemContextOutsideHttpRequests(services);
        });
    }
}

public class WebhookDispatchTests : IClassFixture<WebhookCapturingApiTestFactory>
{
    private readonly WebhookCapturingApiTestFactory _factory;
    private readonly HttpClient _client;

    public WebhookDispatchTests(WebhookCapturingApiTestFactory factory)
    {
        _factory = factory;
        _client = factory.CreateClient();
    }

    private async Task<string> AuthenticateAsync()
    {
        var response = await _client.PostAsJsonAsync("/api/v1/auth/login",
            new { username = "admin", password = "Admin@123456", role = "AcademyOwner" });
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        var token = body.GetProperty("accessToken").GetString()!;
        _client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return token;
    }

    [Fact]
    public async Task CreatingStudent_WithActiveSubscription_ActuallyDeliversSignedWebhook()
    {
        await AuthenticateAsync();

        const string secret = "webhook-test-secret";
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var sub = WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/hook", "student.created", secret);
            db.WebhookSubscriptions.Add(sub);
            await db.SaveChangesAsync();
        }

        var uniqueName = "وبهوک-تست-" + Guid.NewGuid().ToString("N")[..8];
        var createRes = await _client.PostAsJsonAsync("/api/v1/people/students", new { firstName = uniqueName, lastName = "تست" });
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        var delivered = _factory.Handler.CapturedRequests.FirstOrDefault(r => r.Request.Headers.GetValues("X-Acadora-Event").Contains("student.created"));
        Assert.NotNull(delivered.Request);
        Assert.Equal("https://partner.example.test/hook", delivered.Request!.RequestUri!.ToString());

        var signature = delivered.Request.Headers.GetValues("X-Acadora-Signature").Single();
        Assert.True(WebhookDispatcherEngine.VerifyHmacSignature(delivered.Body, signature, secret));
        var payload = JsonSerializer.Deserialize<JsonElement>(delivered.Body);
        Assert.Contains(uniqueName, payload.GetProperty("fullName").GetString());
    }

    [Fact]
    public async Task CreatingStudent_WithNoMatchingSubscription_DeliversNothing()
    {
        await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            // Subscribed to a different event only — should never receive student.created.
            var sub = WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/other-hook", "invoice.paid", "secret2");
            db.WebhookSubscriptions.Add(sub);
            await db.SaveChangesAsync();
        }

        var beforeCount = _factory.Handler.CapturedRequests.Count;
        var createRes = await _client.PostAsJsonAsync("/api/v1/people/students", new { firstName = "بی‌اشتراک", lastName = "تست" });
        Assert.Equal(HttpStatusCode.Created, createRes.StatusCode);

        Assert.Equal(beforeCount, _factory.Handler.CapturedRequests.Count(r => r.Request.RequestUri!.ToString() == "https://partner.example.test/other-hook"));
    }

    [Fact]
    public async Task ApprovingManualReceipt_ThatSettlesInvoice_DeliversInvoicePaidWebhook()
    {
        var token = await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/finance-hook", "invoice.paid", "secret-invoice"));
            await db.SaveChangesAsync();
        }

        Guid billingAccountId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var account = BillingAccount.Create(DbSeeder.DemoTenantId, BillingAccountOwnerType.Student, Guid.NewGuid(), "Webhook Test Account").Value;
            db.BillingAccounts.Add(account);
            await db.SaveChangesAsync();
            billingAccountId = account.Id;
        }

        var studentPersonId = Guid.NewGuid();
        var createRes = await _client.PostAsJsonAsync("/api/v1/finance/invoices",
            new { billingAccountId, studentPersonId, invoiceNumber = "INV-WEBHOOK-" + Guid.NewGuid().ToString("N")[..6] });
        var invoiceId = (await createRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        await _client.PostAsJsonAsync($"/api/v1/finance/invoices/{invoiceId}/items",
            new { description = "شهریه", unitPriceRials = 2_000_000L, quantity = 1, discountRials = 0L });
        await _client.PostAsJsonAsync($"/api/v1/finance/invoices/{invoiceId}/issue", new { dueDateUtc = DateTime.UtcNow.AddDays(30) });

        var submitRes = await _client.PostAsJsonAsync("/api/v1/finance/payments/receipts", new
        {
            invoiceId,
            billingAccountId,
            studentPersonId,
            amountRials = 2_000_000L,
            method = (int)ManualPaymentMethod.CardToCard,
            trackingNumber = "TRK-WEBHOOK-" + Guid.NewGuid().ToString("N")[..8],
            paidAtUtc = DateTime.UtcNow
        });
        var receiptId = (await submitRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        var reviewRes = await _client.PostAsJsonAsync($"/api/v1/finance/payments/receipts/{receiptId}/review",
            new { isApproved = true, staffPersonId = Guid.NewGuid() });
        Assert.Equal(HttpStatusCode.OK, reviewRes.StatusCode);

        var delivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/finance-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("invoice.paid"));
        Assert.NotNull(delivered.Request);
        var payload = JsonSerializer.Deserialize<JsonElement>(delivered.Body);
        Assert.Equal(invoiceId, payload.GetProperty("invoiceId").GetGuid());
        Assert.Equal(200_000, payload.GetProperty("paidAmountTomans").GetInt64());
    }

    /// <summary>
    /// Phase 4 (P10): migrated from the retired <c>POST /academic/enrollments</c> (410 since Phase 3) to the canonical
    /// flow. The behaviour still exists: an Enrollment created by an approved Registration emits <c>enrollment.created</c>
    /// through the transactional outbox, and the outbox processor delivers it to the tenant's webhook subscription. The old
    /// test also relied on a seeded class that the seeder never creates (it failed with "Sequence contains no elements"),
    /// so the catalog is seeded here explicitly.
    /// </summary>
    [Fact]
    public async Task CreatingEnrollment_DeliversEnrollmentCreatedWebhook()
    {
        var token = await AuthenticateAsync();
        Guid classGroupId, studentPersonId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/enroll-hook", "enrollment.created", "secret-enroll"));
            var t = DbSeeder.DemoTenantId;
            var branch = Branch.Create(t, "شعبه وبهوک", "BR-WH", "آدرس", "02100000061").Value;
            var teacher = Person.Create(t, "مدرس", "وبهوک", PersonType.Teacher, PhoneNumber.Create("09121112298").Value).Value;
            var course = Course.Create(t, "دوره وبهوک", "CRS-WH").Value;
            var level = CourseLevel.Create(t, course.Id, "سطح وبهوک", "LVL-WH", 1, 10, Money.FromTomans(1_000_000)).Value;
            var classGroup = ClassGroup.Create(t, branch.Id, level.Id, teacher.Id, "کلاس وبهوک", "CLS-WH", 1, 10, DateTime.UtcNow.AddDays(5)).Value;
            var student = Person.Create(t, "ثبت‌نام", "تست‌وبهوک", PersonType.Student, PhoneNumber.Create("09121112299").Value, birthDateUtc: DateTime.UtcNow.AddYears(-25)).Value;
            var profile = StudentProfile.Create(t, student.Id, StudentStatus.Active).Value;
            profile.AssignHomeBranch(branch.Id);
            db.AddRange(branch, teacher, course, level, classGroup, student, profile);
            await db.SaveChangesAsync();
            classGroupId = classGroup.Id;
            studentPersonId = student.Id;
        }

        // Canonical registration (owner: staff with finance.invoices.manage → PayLater exception approves at once).
        using var request = new HttpRequestMessage(HttpMethod.Post, "/api/v1/registrations/")
        {
            Content = JsonContent.Create(new { studentPersonId, classGroupId, paymentPlan = "PayLater" })
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        request.Headers.Add("Idempotency-Key", "wh-enroll-" + Guid.NewGuid());
        var registerRes = await _client.SendAsync(request);
        Assert.Equal(HttpStatusCode.Created, registerRes.StatusCode);
        var registration = JsonSerializer.Deserialize<JsonElement>(await registerRes.Content.ReadAsStringAsync());
        Assert.Equal("Approved", registration.GetProperty("status").GetString());

        // Deliver the outbox exactly as the background processor does.
        using (var scope = _factory.Services.CreateScope())
        {
            scope.ServiceProvider.GetRequiredService<TenantContext>().IsSystemContext = true;
            await Acadora.Infrastructure.BackgroundJobs.OutboxProcessorBackgroundService.ProcessPendingMessagesAsync(
                scope.ServiceProvider.GetRequiredService<AppDbContext>(), scope.ServiceProvider.GetRequiredService<WebhookDispatcherEngine>());
        }

        var delivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/enroll-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("enrollment.created"));
        Assert.NotNull(delivered.Request);
        var payload = JsonSerializer.Deserialize<JsonElement>(delivered.Body);
        Assert.Equal(studentPersonId, payload.GetProperty("studentPersonId").GetGuid());
        Assert.Equal(registration.GetProperty("enrollment").GetProperty("id").GetGuid(), payload.GetProperty("enrollmentId").GetGuid());
    }

    [Fact]
    public async Task IssuingCertificate_ActuallyPersistsIt_AndDeliversWebhook()
    {
        var token = await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/cert-hook", "certificate.issued", "secret-cert"));
            await db.SaveChangesAsync();
        }

        var studentPersonId = Guid.NewGuid();
        var issueRes = await _client.PostAsJsonAsync("/api/v1/certificates", new
        {
            studentPersonId,
            studentFullName = "هنرجوی تست گواهی وبهوک",
            courseId = Guid.NewGuid(),
            courseTitle = "دوره تست وبهوک",
            finalGrade = "عالی"
        });
        Assert.Equal(HttpStatusCode.Created, issueRes.StatusCode);
        var certId = (await issueRes.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetGuid();

        // اصلاح بحرانی که همراه این کار پیدا شد: قبلاً این endpoint اصلاً AppDbContext نداشت —
        // گواهینامه هرگز در دیتابیس ذخیره نمی‌شد، فقط یک پاسخ ۲۰۱ ساختگی برمی‌گشت.
        using (var verifyScope = _factory.Services.CreateScope())
        {
            var db = verifyScope.ServiceProvider.GetRequiredService<AppDbContext>();
            var persisted = await db.Certificates.FirstOrDefaultAsync(c => c.Id == certId);
            Assert.NotNull(persisted);
            Assert.Equal(studentPersonId, persisted!.StudentPersonId);
        }

        var delivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/cert-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("certificate.issued"));
        Assert.NotNull(delivered.Request);
        var payload = JsonSerializer.Deserialize<JsonElement>(delivered.Body);
        Assert.Equal(certId, payload.GetProperty("certificateId").GetGuid());
    }

    [Fact]
    public async Task ConvertingLead_DeliversLeadConvertedWebhook()
    {
        var token = await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/lead-hook", "lead.converted", "secret-lead"));
            await db.SaveChangesAsync();
        }

        Guid leadId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var lead = Lead.Create(DbSeeder.DemoTenantId, "سرنخ تست وبهوک", PhoneNumber.Create("09121112288").Value, LeadSource.Instagram).Value;
            db.Leads.Add(lead);
            await db.SaveChangesAsync();
            leadId = lead.Id;
        }

        var convertRes = await _client.PostAsJsonAsync($"/api/v1/crm/leads/{leadId}/convert",
            new { nationalId = "0012345678" });
        Assert.Equal(HttpStatusCode.OK, convertRes.StatusCode);

        var delivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/lead-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("lead.converted"));
        Assert.NotNull(delivered.Request);
        var payload = JsonSerializer.Deserialize<JsonElement>(delivered.Body);
        Assert.Equal(leadId, payload.GetProperty("leadId").GetGuid());
    }

    [Fact]
    public async Task ReschedulingSession_AndApprovingMakeup_DeliverBothWebhooks()
    {
        var token = await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/reschedule-hook", "session.rescheduled", "secret-resched"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/makeup-hook", "makeup.approved", "secret-makeup"));
            await db.SaveChangesAsync();
        }

        Guid sessionId, makeupRequestId, studentPersonId, targetSessionId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var classGroup = await EnsureClassGroupAsync(db, DbSeeder.DemoTenantId);
            var session = ClassSession.Create(classGroup.TenantId, classGroup.Id, new Random().Next(10000, 99999),
                DateTime.UtcNow.AddDays(2), DateTime.UtcNow.AddDays(2).AddHours(2), classGroup.TeacherPersonId).Value;
            db.ClassSessions.Add(session);
            sessionId = session.Id;

            var otherSession = ClassSession.Create(classGroup.TenantId, classGroup.Id, new Random().Next(10000, 99999),
                DateTime.UtcNow.AddDays(3), DateTime.UtcNow.AddDays(3).AddHours(2), classGroup.TeacherPersonId).Value;
            db.ClassSessions.Add(otherSession);
            targetSessionId = otherSession.Id;

            var student = Person.Create(classGroup.TenantId, "هنرجو", "تست‌وبهوک۲", PersonType.Student,
                PhoneNumber.Create("09121112277").Value).Value;
            db.Persons.Add(student);
            studentPersonId = student.Id;
            await db.SaveChangesAsync();

            var makeupReq = MakeupSessionRequest.Create(classGroup.TenantId, student.Id, otherSession.Id).Value;
            db.MakeupSessionRequests.Add(makeupReq);
            await db.SaveChangesAsync();
            makeupRequestId = makeupReq.Id;
        }

        var rescheduleRes = await _client.PostAsJsonAsync($"/api/v1/academic/classes/sessions/{sessionId}/reschedule",
            new { newStartUtc = DateTime.UtcNow.AddDays(5), newEndUtc = DateTime.UtcNow.AddDays(5).AddHours(2), reason = "تغییر برنامه" });
        Assert.Equal(HttpStatusCode.OK, rescheduleRes.StatusCode);

        var rescheduleDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/reschedule-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("session.rescheduled"));
        Assert.NotNull(rescheduleDelivered.Request);

        var approveRes = await _client.PostAsJsonAsync($"/api/v1/academic/makeup/requests/{makeupRequestId}/approve",
            new { targetClassSessionId = targetSessionId });
        Assert.Equal(HttpStatusCode.OK, approveRes.StatusCode);

        var makeupDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/makeup-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("makeup.approved"));
        Assert.NotNull(makeupDelivered.Request);
        var makeupPayload = JsonSerializer.Deserialize<JsonElement>(makeupDelivered.Body);
        Assert.Equal(studentPersonId, makeupPayload.GetProperty("studentPersonId").GetGuid());
    }

    [Fact]
    public async Task SubmittingAndReviewingHomework_DeliversWebhooks()
    {
        await AuthenticateAsync();

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/hw-sub-hook", "homework.submitted", "secret-hw-sub"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/hw-rev-hook", "homework.reviewed", "secret-hw-rev"));
            await db.SaveChangesAsync();
        }

        Guid assignmentId, studentPersonId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var classGroup = await EnsureClassGroupAsync(db, DbSeeder.DemoTenantId);
            var assignment = HomeworkAssignment.Create(
                DbSeeder.DemoTenantId,
                classGroup.Id,
                Guid.NewGuid(),
                Guid.NewGuid(),
                "تمرین نقاشی رنگ روغن",
                "ترسیم منظره با تکنیک لایه‌گذاری",
                DateTime.UtcNow.AddDays(7),
                100,
                "https://cdn.example.test/hw1.pdf").Value;
            db.HomeworkAssignments.Add(assignment);

            var student = Person.Create(DbSeeder.DemoTenantId, "هنرجو", "تکلیف‌دار", PersonType.Student,
                PhoneNumber.Create("09123334455").Value).Value;
            db.Persons.Add(student);
            await db.SaveChangesAsync();

            assignmentId = assignment.Id;
            studentPersonId = student.Id;
        }

        var submitRes = await _client.PostAsJsonAsync("/api/v1/academic/homework/submissions", new
        {
            homeworkAssignmentId = assignmentId,
            studentPersonId = studentPersonId,
            fileAttachmentUrl = "https://cdn.example.test/art1.png",
            studentNotes = "با رنگ روغن کار شده است"
        });
        Assert.Equal(HttpStatusCode.Created, submitRes.StatusCode);

        var subDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/hw-sub-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("homework.submitted"));
        Assert.NotNull(subDelivered.Request);
        var subPayload = JsonSerializer.Deserialize<JsonElement>(subDelivered.Body);
        var submissionId = subPayload.GetProperty("submissionId").GetGuid();
        Assert.Equal(assignmentId, subPayload.GetProperty("assignmentId").GetGuid());
        Assert.Equal(studentPersonId, subPayload.GetProperty("studentPersonId").GetGuid());

        var reviewRes = await _client.PostAsJsonAsync($"/api/v1/academic/homework/submissions/{submissionId}/review", new
        {
            score = 95,
            feedback = "ترکیب‌بندی و پالت رنگی فوق‌العاده است",
            sticker = HomeworkStickerReward.Creative
        });
        Assert.Equal(HttpStatusCode.OK, reviewRes.StatusCode);

        var revDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/hw-rev-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("homework.reviewed"));
        Assert.NotNull(revDelivered.Request);
        var revPayload = JsonSerializer.Deserialize<JsonElement>(revDelivered.Body);
        Assert.Equal(submissionId, revPayload.GetProperty("submissionId").GetGuid());
        Assert.Equal(95, revPayload.GetProperty("score").GetInt32());
    }

    [Fact]
    public async Task BookingRoom_AndPublishingAnnouncement_DeliverWebhooks()
    {
        await AuthenticateAsync();

        Guid branchId, roomId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/room-hook", "room.booked", "secret-room"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/announce-hook", "announcement.published", "secret-announce"));

            var branch = await db.Branches.FirstAsync();
            branchId = branch.Id;
            var room = Room.Create(DbSeeder.DemoTenantId, branch.Id, "اتاق انیمیشن ۱", "ROOM-ANIM-1", 15, RoomType.ComputerLab).Value;
            db.Rooms.Add(room);
            await db.SaveChangesAsync();
            roomId = room.Id;
        }

        var bookingRes = await _client.PostAsJsonAsync("/api/v1/facilities/room-bookings", new
        {
            roomId = roomId,
            branchId = branchId,
            title = "کارگاه طراحی دیجیتال",
            startTimeUtc = DateTime.UtcNow.AddHours(2),
            endTimeUtc = DateTime.UtcNow.AddHours(4),
            purpose = RoomBookingPurpose.RegularClass,
            notes = "رزرو اتاق اصلی"
        });
        Assert.Equal(HttpStatusCode.Created, bookingRes.StatusCode);

        var roomDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/room-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("room.booked"));
        Assert.NotNull(roomDelivered.Request);
        var roomPayload = JsonSerializer.Deserialize<JsonElement>(roomDelivered.Body);
        Assert.Equal(roomId, roomPayload.GetProperty("roomId").GetGuid());

        var announceRes = await _client.PostAsJsonAsync("/api/v1/messaging/announcements", new
        {
            title = "تعطیلی روز پنج‌شنبه به علت آلودگی هوا",
            content = "کلیه کلاس‌های حضوری تعطیل و آنلاین برگزار خواهند شد.",
            category = AnnouncementCategory.General,
            isUrgent = true,
            targetBranchId = (Guid?)null,
            targetClassGroupId = (Guid?)null,
            expiresAtUtc = (DateTime?)null
        });
        Assert.Equal(HttpStatusCode.Created, announceRes.StatusCode);

        var annDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/announce-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("announcement.published"));
        Assert.NotNull(annDelivered.Request);
        var annPayload = JsonSerializer.Deserialize<JsonElement>(annDelivered.Body);
        Assert.Equal("تعطیلی روز پنج‌شنبه به علت آلودگی هوا", annPayload.GetProperty("title").GetString());
    }

    [Fact]
    public async Task AwardingPoints_AndRedeemingReward_DeliverWebhooksAndPersistState()
    {
        await AuthenticateAsync();

        Guid studentPersonId, rewardItemId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/points-hook", "gamification.points_awarded", "secret-pts"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/reward-hook", "gamification.reward_redeemed", "secret-rew"));

            var student = Person.Create(DbSeeder.DemoTenantId, "مهدی", "قهرمان", PersonType.Student,
                PhoneNumber.Create("09124445566").Value).Value;
            db.Persons.Add(student);
            studentPersonId = student.Id;

            var reward = RewardStoreItem.Create(DbSeeder.DemoTenantId, "ست آبرنگ ۲۴ رنگ سن پترزبورگ", 250, 10);
            db.RewardStoreItems.Add(reward);
            await db.SaveChangesAsync();
            rewardItemId = reward.Id;
        }

        var awardRes = await _client.PostAsJsonAsync("/api/v1/gamification/award-points", new
        {
            studentPersonId = studentPersonId,
            points = 500,
            reason = "پروژه برتر ماه"
        });
        Assert.Equal(HttpStatusCode.OK, awardRes.StatusCode);

        var ptsDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/points-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("gamification.points_awarded"));
        Assert.NotNull(ptsDelivered.Request);
        var ptsPayload = JsonSerializer.Deserialize<JsonElement>(ptsDelivered.Body);
        Assert.Equal(500, ptsPayload.GetProperty("points").GetInt32());

        var redeemRes = await _client.PostAsJsonAsync("/api/v1/gamification/redeem-reward", new
        {
            studentPersonId = studentPersonId,
            rewardItemId = rewardItemId
        });
        Assert.Equal(HttpStatusCode.OK, redeemRes.StatusCode);

        var rewDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/reward-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("gamification.reward_redeemed"));
        Assert.NotNull(rewDelivered.Request);
        var rewPayload = JsonSerializer.Deserialize<JsonElement>(rewDelivered.Body);
        Assert.Equal(rewardItemId, rewPayload.GetProperty("rewardId").GetGuid());
        Assert.Equal(250, rewPayload.GetProperty("pointsSpent").GetInt32());

        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var profile = await db.StudentGamificationProfiles.FirstAsync(p => p.StudentPersonId == studentPersonId);
            Assert.Equal(250, profile.CurrentAvailablePoints);
            var item = await db.RewardStoreItems.FirstAsync(r => r.Id == rewardItemId);
            Assert.Equal(9, item.AvailableStock);
        }
    }

    [Fact]
    public async Task EquipmentCheckoutAndReturn_DeliverWebhooks()
    {
        await AuthenticateAsync();

        Guid borrowerId, assetId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/checkout-hook", "equipment.checked_out", "secret-checkout"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/return-hook", "equipment.returned", "secret-return"));

            var student = Person.Create(DbSeeder.DemoTenantId, "سارا", "امانت‌گیرنده", PersonType.Student,
                PhoneNumber.Create("09125556677").Value).Value;
            db.Persons.Add(student);
            borrowerId = student.Id;
            assetId = Guid.NewGuid();
            await db.SaveChangesAsync();
        }

        var checkoutRes = await _client.PostAsJsonAsync("/api/v1/equipment/loans/checkout", new
        {
            assetId = assetId,
            borrowerPersonId = borrowerId,
            loanDaysCount = 7,
            depositAmountTomans = 50_000
        });
        Assert.Equal(HttpStatusCode.Created, checkoutRes.StatusCode);

        var checkoutDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/checkout-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("equipment.checked_out"));
        Assert.NotNull(checkoutDelivered.Request);
        var checkoutPayload = JsonSerializer.Deserialize<JsonElement>(checkoutDelivered.Body);
        var loanId = checkoutPayload.GetProperty("loanId").GetGuid();
        Assert.Equal(assetId, checkoutPayload.GetProperty("assetId").GetGuid());

        var returnRes = await _client.PostAsJsonAsync($"/api/v1/equipment/loans/{loanId}/return", new { });
        Assert.Equal(HttpStatusCode.OK, returnRes.StatusCode);

        var returnDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/return-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("equipment.returned"));
        Assert.NotNull(returnDelivered.Request);
        var returnPayload = JsonSerializer.Deserialize<JsonElement>(returnDelivered.Body);
        Assert.Equal(loanId, returnPayload.GetProperty("loanId").GetGuid());
    }

    [Fact]
    public async Task WorkflowTransitionAndChequeStatus_DeliverWebhooks()
    {
        await AuthenticateAsync();

        Guid instanceId, chequeId, actorPersonId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/wf-hook", "workflow.transitioned", "secret-wf"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/cheque-hook", "cheque.status_changed", "secret-chq"));

            var staff = await db.Persons.FirstAsync(p => p.Type == PersonType.Staff);
            actorPersonId = staff.Id;

            var wf = WorkflowInstance.Start(DbSeeder.DemoTenantId, "student.refund_approval", Guid.NewGuid(), "مالی", 48, "RefundRequest");
            db.WorkflowInstances.Add(wf);
            instanceId = wf.Id;

            var cheque = SayadCheque.Create(DbSeeder.DemoTenantId, Guid.NewGuid(), "1234567890123456", "بانک ملت", Money.FromTomans(500_000), DateOnly.FromDateTime(DateTime.UtcNow.AddMonths(1))).Value;
            db.SayadCheques.Add(cheque);
            chequeId = cheque.Id;

            await db.SaveChangesAsync();
        }

        var wfRes = await _client.PostAsJsonAsync($"/api/v1/workflows/instances/{instanceId}/transition", new
        {
            actionTaken = "تأیید درخواست عودت وجه",
            actorPersonId = actorPersonId,
            nextRoleRequired = (string?)null,
            isFinalStep = true,
            decisionNotes = "مستندات کامل است"
        });
        Assert.Equal(HttpStatusCode.OK, wfRes.StatusCode);

        var wfDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/wf-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("workflow.transitioned"));
        Assert.NotNull(wfDelivered.Request);
        var wfPayload = JsonSerializer.Deserialize<JsonElement>(wfDelivered.Body);
        Assert.Equal(instanceId, wfPayload.GetProperty("workflowInstanceId").GetGuid());

        var chequeRes = await _client.PostAsJsonAsync($"/api/v1/cheques/sayad/{chequeId}/status", new
        {
            newStatus = ChequeStatus.Cleared
        });
        Assert.Equal(HttpStatusCode.OK, chequeRes.StatusCode);

        var chqDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/cheque-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("cheque.status_changed"));
        Assert.NotNull(chqDelivered.Request);
        var chqPayload = JsonSerializer.Deserialize<JsonElement>(chqDelivered.Body);
        Assert.Equal(chequeId, chqPayload.GetProperty("chequeId").GetGuid());
        Assert.Equal(ChequeStatus.Cleared.ToString(), chqPayload.GetProperty("newStatus").GetString());
    }

    [Fact]
    public async Task ChangingLeadStage_ToLost_DeliversBothWebhooks()
    {
        await AuthenticateAsync();

        Guid leadId;
        using (var scope = _factory.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/lead-stage-hook", "lead.stage_changed", "secret-ls"));
            db.WebhookSubscriptions.Add(WebhookSubscription.Create(DbSeeder.DemoTenantId, "https://partner.example.test/lead-lost-hook", "lead.lost", "secret-ll"));

            var lead = Lead.Create(DbSeeder.DemoTenantId, "مشتری احتمالی تست", PhoneNumber.Create("09129998877").Value).Value;
            db.Leads.Add(lead);
            await db.SaveChangesAsync();
            leadId = lead.Id;
        }

        var putRes = await _client.PutAsJsonAsync($"/api/v1/crm/leads/{leadId}/stage", new
        {
            stage = LeadPipelineStage.Lost,
            lostReason = LeadLostReason.Price,
            lostNotes = "شهریه بیش از توان خانواده بود"
        });
        Assert.Equal(HttpStatusCode.OK, putRes.StatusCode);

        var stageDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/lead-stage-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("lead.stage_changed"));
        Assert.NotNull(stageDelivered.Request);

        var lostDelivered = _factory.Handler.CapturedRequests.LastOrDefault(r =>
            r.Request.RequestUri!.ToString() == "https://partner.example.test/lead-lost-hook" &&
            r.Request.Headers.GetValues("X-Acadora-Event").Contains("lead.lost"));
        Assert.NotNull(lostDelivered.Request);
        var lostPayload = JsonSerializer.Deserialize<JsonElement>(lostDelivered.Body);
        Assert.Equal(leadId, lostPayload.GetProperty("leadId").GetGuid());
        Assert.Equal(LeadPipelineStage.Lost.ToString(), lostPayload.GetProperty("toStage").GetString());
    }

    private static async Task<ClassGroup> EnsureClassGroupAsync(AppDbContext db, Guid tenantId)
    {
        var existing = await db.ClassGroups.FirstOrDefaultAsync(c => c.TenantId == tenantId);
        if (existing != null) return existing;

        var branch = await db.Branches.FirstOrDefaultAsync(b => b.TenantId == tenantId)
            ?? Branch.Create(tenantId, "شعبه وبهوک", "BR-WH-TEST", "آدرس", "02100000062").Value;
        if (!await db.Branches.AnyAsync(b => b.Id == branch.Id)) db.Branches.Add(branch);

        var teacher = await db.Persons.FirstOrDefaultAsync(p => p.TenantId == tenantId && p.Type == PersonType.Teacher)
            ?? Person.Create(tenantId, "مدرس", "وبهوک", PersonType.Teacher, PhoneNumber.Create("09121112297").Value).Value;
        if (!await db.Persons.AnyAsync(p => p.Id == teacher.Id)) db.Persons.Add(teacher);

        var course = await db.Courses.FirstOrDefaultAsync(c => c.TenantId == tenantId)
            ?? Course.Create(tenantId, "دوره وبهوک", "CRS-WH-TEST").Value;
        if (!await db.Courses.AnyAsync(c => c.Id == course.Id)) db.Courses.Add(course);

        var level = await db.CourseLevels.FirstOrDefaultAsync(l => l.TenantId == tenantId)
            ?? CourseLevel.Create(tenantId, course.Id, "سطح وبهوک", "LVL-WH-TEST", 1, 10, Money.FromTomans(1_000_000)).Value;
        if (!await db.CourseLevels.AnyAsync(l => l.Id == level.Id)) db.CourseLevels.Add(level);

        var classGroup = ClassGroup.Create(tenantId, branch.Id, level.Id, teacher.Id, "کلاس وبهوک آزمایشی", "CLS-WH-" + Guid.NewGuid().ToString("N")[..4], 1, 10, DateTime.UtcNow.AddDays(5)).Value;
        db.ClassGroups.Add(classGroup);
        await db.SaveChangesAsync();
        return classGroup;
    }
}

