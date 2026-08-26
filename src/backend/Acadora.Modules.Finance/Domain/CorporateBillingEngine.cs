using Acadora.SharedKernel;

namespace Acadora.Modules.Finance.Domain;

public sealed record CorporateContractTerms(
    Guid OrganizationId,
    string OrganizationName,
    decimal EmployerSubsidyPercentage, // e.g. 0.70m for 70%
    Money MaxSubsidyCapPerEmployee,
    int PaymentTermsDays = 30);

public sealed record EmployeeEnrollmentSplit(
    Guid StudentId,
    string EmployeeName,
    Guid CourseId,
    Money TotalCoursePrice,
    Money EmployerShare,
    Money EmployeeShare);

public sealed record ConsolidatedCorporateBillingResult(
    Guid OrganizationId,
    string InvoiceNumber,
    int TotalEmployeesCount,
    Money TotalTuitionAmount,
    Money TotalEmployerPayable,
    Money TotalEmployeePayable,
    List<EmployeeEnrollmentSplit> Splits);

public sealed class CorporateBillingEngine
{
    public EmployeeEnrollmentSplit CalculateSplit(CorporateContractTerms terms, Guid studentId, string employeeName, Guid courseId, Money coursePrice)
    {
        long subsidyRials = (long)Math.Round(coursePrice.Rials * terms.EmployerSubsidyPercentage);
        if (subsidyRials > terms.MaxSubsidyCapPerEmployee.Rials)
        {
            subsidyRials = terms.MaxSubsidyCapPerEmployee.Rials;
        }

        long employeeRials = Math.Max(0, coursePrice.Rials - subsidyRials);

        return new EmployeeEnrollmentSplit(
            StudentId: studentId,
            EmployeeName: employeeName,
            CourseId: courseId,
            TotalCoursePrice: coursePrice,
            EmployerShare: Money.FromRials(subsidyRials),
            EmployeeShare: Money.FromRials(employeeRials)
        );
    }

    public ConsolidatedCorporateBillingResult GenerateConsolidatedInvoice(
        CorporateContractTerms terms,
        string invoiceNumber,
        List<(Guid StudentId, string EmployeeName, Guid CourseId, Money Price)> enrollments)
    {
        var splits = new List<EmployeeEnrollmentSplit>();
        long totalTuition = 0;
        long totalEmployer = 0;
        long totalEmployee = 0;

        foreach (var item in enrollments)
        {
            var split = CalculateSplit(terms, item.StudentId, item.EmployeeName, item.CourseId, item.Price);
            splits.Add(split);

            totalTuition += split.TotalCoursePrice.Rials;
            totalEmployer += split.EmployerShare.Rials;
            totalEmployee += split.EmployeeShare.Rials;
        }

        return new ConsolidatedCorporateBillingResult(
            OrganizationId: terms.OrganizationId,
            InvoiceNumber: invoiceNumber,
            TotalEmployeesCount: enrollments.Count,
            TotalTuitionAmount: Money.FromRials(totalTuition),
            TotalEmployerPayable: Money.FromRials(totalEmployer),
            TotalEmployeePayable: Money.FromRials(totalEmployee),
            Splits: splits
        );
    }
}
