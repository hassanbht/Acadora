using System.Text.RegularExpressions;
using Acadora.SharedKernel.IranLocale;

namespace Acadora.SharedKernel;

public sealed record PhoneNumber
{
    private static readonly Regex IranMobileRegex = new(@"^(?:0|\+98)?(9\d{9})$", RegexOptions.Compiled);

    public string Value { get; }

    private PhoneNumber(string normalized)
    {
        Value = normalized;
    }

    public static Result<PhoneNumber> Create(string? input)
    {
        if (string.IsNullOrWhiteSpace(input))
            return Error.Validation("phone.empty", "شماره موبایل الزامی است");

        var clean = PersianTextNormalizer.ToEnglishDigits(input.Trim().Replace(" ", "").Replace("-", ""));
        var match = IranMobileRegex.Match(clean);
        if (!match.Success)
            return Error.Validation("phone.invalid", "فرمت شماره موبایل ایران نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)");

        var normalized = "0" + match.Groups[1].Value;
        return new PhoneNumber(normalized);
    }

    public override string ToString() => Value;
}
