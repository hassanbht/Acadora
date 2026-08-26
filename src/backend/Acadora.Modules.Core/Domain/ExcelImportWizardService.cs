using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed record ImportColumnMapping(
    string SourceColumn,
    string TargetField,
    bool IsRequired = false);

public sealed record ImportRowData(
    int RowNumber,
    Dictionary<string, string> Values,
    List<string> Errors,
    bool IsValid);

public sealed record ImportPreviewResult(
    int TotalRows,
    int ValidRowsCount,
    int InvalidRowsCount,
    List<ImportRowData> Rows,
    List<string> DetectedColumns);

public sealed record ImportExecutionResult(
    int TotalProcessed,
    int SuccessfullyImported,
    int FailedCount,
    List<Guid> CreatedPersonIds,
    List<string> ErrorSummaries);

public sealed class ExcelImportWizardService
{
    private static readonly string[] AllowedFields = 
    { 
        "FirstName", "LastName", "Mobile", "NationalCode", "BirthDate", "Email", "EmergencyContact" 
    };

    public ImportPreviewResult PreviewData(List<Dictionary<string, string>> rawRows, List<ImportColumnMapping> mappings)
    {
        var detectedCols = rawRows.FirstOrDefault()?.Keys.ToList() ?? new List<string>();
        var parsedRows = new List<ImportRowData>();

        int rowNum = 1;
        foreach (var rawRow in rawRows)
        {
            var rowValues = new Dictionary<string, string>();
            var errors = new List<string>();

            foreach (var mapping in mappings)
            {
                if (rawRow.TryGetValue(mapping.SourceColumn, out var val))
                {
                    var normalizedVal = val.Trim();
                    rowValues[mapping.TargetField] = normalizedVal;

                    if (mapping.IsRequired && string.IsNullOrWhiteSpace(normalizedVal))
                    {
                        errors.Add($"فیلد ضروری '{mapping.TargetField}' در ردیف {rowNum} خالی است.");
                    }

                    if (mapping.TargetField == "Mobile" && !string.IsNullOrWhiteSpace(normalizedVal))
                    {
                        var phoneRes = PhoneNumber.Create(normalizedVal);
                        if (phoneRes.IsFailure)
                        {
                            errors.Add($"شماره همراه '{normalizedVal}' در ردیف {rowNum} نامعتبر است.");
                        }
                    }

                    if (mapping.TargetField == "NationalCode" && !string.IsNullOrWhiteSpace(normalizedVal))
                    {
                        if (normalizedVal.Length != 10 || !normalizedVal.All(char.IsDigit))
                        {
                            errors.Add($"کد ملی '{normalizedVal}' در ردیف {rowNum} نامعتبر است.");
                        }
                    }
                }
                else if (mapping.IsRequired)
                {
                    errors.Add($"ستون ضروری '{mapping.SourceColumn}' یافت نشد.");
                }
            }

            parsedRows.Add(new ImportRowData(rowNum, rowValues, errors, errors.Count == 0));
            rowNum++;
        }

        int validCount = parsedRows.Count(r => r.IsValid);
        return new ImportPreviewResult(
            TotalRows: parsedRows.Count,
            ValidRowsCount: validCount,
            InvalidRowsCount: parsedRows.Count - validCount,
            Rows: parsedRows,
            DetectedColumns: detectedCols
        );
    }

    public ImportExecutionResult ExecuteImport(
        Guid tenantId,
        List<ImportRowData> validatedRows,
        Action<Person, StudentProfile> onPersistEntity)
    {
        var createdIds = new List<Guid>();
        var errors = new List<string>();

        foreach (var row in validatedRows.Where(r => r.IsValid))
        {
            try
            {
                row.Values.TryGetValue("FirstName", out var fn);
                row.Values.TryGetValue("LastName", out var ln);
                row.Values.TryGetValue("Mobile", out var mobile);
                row.Values.TryGetValue("NationalCode", out var nc);
                row.Values.TryGetValue("Email", out var email);
                row.Values.TryGetValue("EmergencyContact", out var emg);

                var phone = !string.IsNullOrWhiteSpace(mobile) ? PhoneNumber.Create(mobile).Value : null;

                var personRes = Person.Create(
                    tenantId,
                    fn ?? "نامشخص",
                    ln ?? "نامشخص",
                    PersonType.Student,
                    phone,
                    nc,
                    null,
                    email,
                    null,
                    emg
                );

                if (personRes.IsFailure)
                {
                    errors.Add($"ردیف {row.RowNumber}: {personRes.Error.Message}");
                    continue;
                }

                var profileRes = StudentProfile.Create(
                    tenantId,
                    personRes.Value.Id,
                    StudentStatus.Active,
                    MediaConsentScope.SocialMedia
                );

                if (profileRes.IsFailure)
                {
                    errors.Add($"ردیف {row.RowNumber}: {profileRes.Error.Message}");
                    continue;
                }

                onPersistEntity(personRes.Value, profileRes.Value);
                createdIds.Add(personRes.Value.Id);
            }
            catch (Exception ex)
            {
                errors.Add($"خطای سیستمی در ردیف {row.RowNumber}: {ex.Message}");
            }
        }

        return new ImportExecutionResult(
            TotalProcessed: validatedRows.Count,
            SuccessfullyImported: createdIds.Count,
            FailedCount: validatedRows.Count - createdIds.Count,
            CreatedPersonIds: createdIds,
            ErrorSummaries: errors
        );
    }
}
