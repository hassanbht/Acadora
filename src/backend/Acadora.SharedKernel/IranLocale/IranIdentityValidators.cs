using System.Numerics;
using System.Text.RegularExpressions;

namespace Acadora.SharedKernel.IranLocale;

public static class IranIdentityValidators
{
    private static readonly Regex DigitsOnlyRegex = new(@"^\d{10}$", RegexOptions.Compiled);
    private static readonly Regex IbanRegex = new(@"^IR\d{24}$", RegexOptions.Compiled | RegexOptions.IgnoreCase);

    public static bool IsValidNationalCode(string? nationalCode)
    {
        if (string.IsNullOrWhiteSpace(nationalCode))
            return false;

        var clean = PersianTextNormalizer.ToEnglishDigits(nationalCode.Trim());

        if (!DigitsOnlyRegex.IsMatch(clean))
            return false;

        // Reject invalid identical repeating digits (0000000000, 1111111111, ..., 9999999999)
        var allSame = true;
        for (int i = 1; i < 10; i++)
        {
            if (clean[i] != clean[0])
            {
                allSame = false;
                break;
            }
        }
        if (allSame)
            return false;

        // Mod 11 Algorithm
        int sum = 0;
        for (int i = 0; i < 9; i++)
        {
            sum += (clean[i] - '0') * (10 - i);
        }

        int remainder = sum % 11;
        int controlDigit = clean[9] - '0';

        if (remainder < 2)
            return controlDigit == remainder;

        return controlDigit == (11 - remainder);
    }

    public static bool IsValidIban(string? iban)
    {
        if (string.IsNullOrWhiteSpace(iban))
            return false;

        var clean = PersianTextNormalizer.ToEnglishDigits(iban.Trim().Replace(" ", string.Empty).ToUpperInvariant());

        if (!IbanRegex.IsMatch(clean))
            return false;

        // Rearrange: Move first 4 chars (IR + 2 check digits) to end -> BBAN (22 digits) + "1827" + checkDigits (2 digits)
        var numericIbanString = clean[4..] + "1827" + clean.Substring(2, 2);

        if (!BigInteger.TryParse(numericIbanString, out var ibanNumber))
            return false;

        // Check Mod 97 == 1 (ISO 7064)
        return (ibanNumber % 97) == 1;
    }

    public static string CalculateIbanCheckDigits(string bban22Digits)
    {
        var cleanBban = PersianTextNormalizer.ToEnglishDigits(bban22Digits.Trim());
        var numeric = cleanBban + "182700";
        var remainder = (int)(BigInteger.Parse(numeric) % 97);
        var checkDigits = 98 - remainder;
        return checkDigits.ToString("D2");
    }
}
