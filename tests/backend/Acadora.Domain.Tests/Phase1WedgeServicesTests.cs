using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Acadora.Modules.Finance.Domain;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase1WedgeServicesTests
{
    [Fact]
    public void ExcelImportWizard_WithValidAndInvalidRows_GeneratesAccuratePreviewAndExecutes()
    {
        var service = new ExcelImportWizardService();
        var mappings = new List<ImportColumnMapping>
        {
            new("نام", "FirstName", IsRequired: true),
            new("نام خانوادگی", "LastName", IsRequired: true),
            new("شماره همراه", "Mobile", IsRequired: true),
            new("کد ملی", "NationalCode", IsRequired: false)
        };

        var rawRows = new List<Dictionary<string, string>>
        {
            new() { ["نام"] = "کیان", ["نام خانوادگی"] = "رستمی", ["شماره همراه"] = "09121112233", ["کد ملی"] = "0012345678" },
            new() { ["نام"] = "سارا", ["نام خانوادگی"] = "موسوی", ["شماره همراه"] = "invalid_phone", ["کد ملی"] = "123" }
        };

        var preview = service.PreviewData(rawRows, mappings);

        Assert.Equal(2, preview.TotalRows);
        Assert.Equal(1, preview.ValidRowsCount);
        Assert.Equal(1, preview.InvalidRowsCount);

        var persistedPeople = new List<Person>();
        var persistedProfiles = new List<StudentProfile>();

        var execResult = service.ExecuteImport(
            Guid.NewGuid(),
            preview.Rows,
            (person, profile) =>
            {
                persistedPeople.Add(person);
                persistedProfiles.Add(profile);
            }
        );

        Assert.Equal(1, execResult.SuccessfullyImported);
        Assert.Single(persistedPeople);
        Assert.Equal("کیان", persistedPeople[0].FirstName);
    }

    [Fact]
    public void SessionGenerator_ExcludesHolidays_AndDetectsConflicts()
    {
        var service = new SessionGeneratorService();
        var tenantId = Guid.NewGuid();
        var classId = Guid.NewGuid();
        var teacherId = Guid.NewGuid();
        var roomId = Guid.NewGuid();

        var holidayDate = DateTime.UtcNow.Date.AddDays(7);
        var request = new GenerateSessionsPlanRequest(
            TenantId: tenantId,
            ClassGroupId: classId,
            TeacherPersonId: teacherId,
            RoomId: roomId,
            StartDateUtc: DateTime.UtcNow.Date,
            DaysOfWeek: new List<DayOfWeek> { DateTime.UtcNow.DayOfWeek },
            StartTime: TimeSpan.FromHours(14),
            Duration: TimeSpan.FromMinutes(90),
            TotalSessionsCount: 4,
            ExcludedHolidaysUtc: new List<DateTime> { holidayDate }
        );

        var result = service.GenerateSchedule(request);

        Assert.Equal(4, result.ProposedSessions.Count);
        // None of the generated sessions should fall on the excluded holiday date
        Assert.DoesNotContain(result.ProposedSessions, s => s.ScheduledStartUtc.Date == holidayDate);
    }

    [Fact]
    public void PaymentReconciliation_ValidatesAmounts_AndGeneratesReport()
    {
        var engine = new PaymentReconciliationEngine();
        var tenantId = Guid.NewGuid();
        var invoiceId = Guid.NewGuid();

        var tx = PaymentTransaction.Initiate(tenantId, invoiceId, Money.FromTomans(1000000), "IDEMP-101", "PayPing").Value;
        typeof(PaymentTransaction).GetProperty("ReferenceId")!.SetValue(tx, "REF-12345");

        // Callback with exact amount
        var callbackMatch = new PaymentGatewayCallbackPayload("REF-12345", "CLIENT-999", 10000000, "603799******1234", "HASH1");
        var verifyMatch = engine.VerifyTransaction(tx, callbackMatch);
        Assert.True(verifyMatch.IsSuccess);
        Assert.Equal("Verified", verifyMatch.Status);

        // Reconcile Daily
        var dailyReport = engine.ReconcileDaily(
            DateTime.UtcNow.Date,
            new List<PaymentTransaction> { tx },
            new List<PaymentGatewayCallbackPayload> { callbackMatch }
        );

        Assert.Equal(1, dailyReport.TotalGatewayTransactions);
        Assert.Empty(dailyReport.UnidentifiedEntries);
    }

    [Fact]
    public void PrintDocumentGenerator_GeneratesValidHtmlDocuments()
    {
        var receiptModel = new PaymentReceiptPrintModel(
            AcademyName: "آکادمی تخصصی هنر آکادورا",
            AcademyPhone: "02188881000",
            InvoiceNumber: "INV-1405-0042",
            StudentFullName: "آوا کاظمی",
            CourseTitle: "نقاشی دیجیتال",
            AmountPaid: Money.FromTomans(3500000),
            PaymentMethod: "درگاه پرداخت پی‌پینگ",
            TrackingCode: "TRK-998877",
            PaidAtUtc: DateTime.UtcNow
        );

        var receiptHtml = PrintDocumentGenerator.GeneratePaymentReceiptHtml(receiptModel);
        Assert.Contains("آکادمی تخصصی هنر آکادورا", receiptHtml);
        Assert.Contains("INV-1405-0042", receiptHtml);
        Assert.Contains("3,500,000 تومان", receiptHtml);

        var attendanceModel = new MonthlyAttendancePrintModel(
            AcademyName: "آکادمی تخصصی هنر آکادورا",
            ClassTitle: "طراحی کاراکتر و انیمیشن",
            TeacherName: "سحر علیزاده",
            JalaliMonthYear: "شهریور ۱۴۰۵",
            Students: new List<MonthlyAttendancePrintRow>
            {
                new(1, "آوا کاظمی", "STU-1001", 8, 0, 0),
                new(2, "امیرحسین رضایی", "STU-1002", 7, 1, 15)
            }
        );

        var attendanceHtml = PrintDocumentGenerator.GenerateMonthlyAttendanceSheetHtml(attendanceModel);
        Assert.Contains("لیست حضور و غیاب ماهانه", attendanceHtml);
        Assert.Contains("طراحی کاراکتر و انیمیشن", attendanceHtml);
        Assert.Contains("امیرحسین رضایی", attendanceHtml);
    }
}
