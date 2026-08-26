using System.Text;
using System.Text.RegularExpressions;

namespace Acadora.SharedKernel.IranLocale;

public static class PersianTextNormalizer
{
    private static readonly Regex MultipleSpacesRegex = new(@"\s+", RegexOptions.Compiled);
    private static readonly Regex DiacriticsRegex = new(@"[\u064B-\u065F\u0670\u06D6-\u06ED]", RegexOptions.Compiled);

    public static string Normalize(string? input)
    {
        if (string.IsNullOrWhiteSpace(input))
            return string.Empty;

        var sb = new StringBuilder(input.Trim());

        // Replace Arabic characters with Persian equivalents
        sb.Replace('ي', 'ی');
        sb.Replace('ى', 'ی');
        sb.Replace('ك', 'ک');
        sb.Replace('ة', 'ه');
        sb.Replace('إ', 'ا');
        sb.Replace('أ', 'ا');
        sb.Replace('ؤ', 'و');
        sb.Replace('ئ', 'ی');

        // Normalize Persian and Arabic Digits to English Digits
        for (int i = 0; i < sb.Length; i++)
        {
            char c = sb[i];
            if (c >= '۰' && c <= '۹')
                sb[i] = (char)('0' + (c - '۰'));
            else if (c >= '٠' && c <= '٩')
                sb[i] = (char)('0' + (c - '٠'));
            else if (c == '\u200c') // Zero-Width Non-Joiner (نیم‌فاصله)
                sb[i] = ' ';
        }

        var result = sb.ToString();

        // Remove Arabic diacritics (Fatha, Damma, Kasra, Tanwin, Tashdid, Sukun)
        result = DiacriticsRegex.Replace(result, string.Empty);

        // Collapse multiple spaces into a single space
        result = MultipleSpacesRegex.Replace(result, " ");

        return result.Trim();
    }

    public static string NormalizeForSearch(string? input)
    {
        var normalized = Normalize(input);
        if (string.IsNullOrEmpty(normalized))
            return string.Empty;

        // Remove spaces and punctuation for loose matching
        var sb = new StringBuilder();
        foreach (var ch in normalized)
        {
            if (char.IsLetterOrDigit(ch))
                sb.Append(char.ToLowerInvariant(ch));
        }

        return sb.ToString();
    }

    public static string ToPersianDigits(string? input)
    {
        if (string.IsNullOrEmpty(input))
            return string.Empty;

        var sb = new StringBuilder(input);
        for (int i = 0; i < sb.Length; i++)
        {
            char c = sb[i];
            if (c >= '0' && c <= '9')
                sb[i] = (char)('۰' + (c - '0'));
        }
        return sb.ToString();
    }

    public static string ToEnglishDigits(string? input)
    {
        if (string.IsNullOrEmpty(input))
            return string.Empty;

        var sb = new StringBuilder(input);
        for (int i = 0; i < sb.Length; i++)
        {
            char c = sb[i];
            if (c >= '۰' && c <= '۹')
                sb[i] = (char)('0' + (c - '۰'));
            else if (c >= '٠' && c <= '٩')
                sb[i] = (char)('0' + (c - '٠'));
        }
        return sb.ToString();
    }
}
