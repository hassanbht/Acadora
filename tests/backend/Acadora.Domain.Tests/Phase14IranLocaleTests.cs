using Acadora.Infrastructure.Adapters;
using Acadora.SharedKernel.IranLocale;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase14IranLocaleTests
{
    [Fact]
    public void PersianTextNormalizer_NormalizesArabicCharsAndDigitsAccurately()
    {
        // 1. Arabic Yeh and Kaf and Hamza replacement
        var arabicText = "علي كافي زاده با إعلام رسمي و أوراق جديد";
        var normalized = PersianTextNormalizer.Normalize(arabicText);
        Assert.Equal("علی کافی زاده با اعلام رسمی و اوراق جدید", normalized);

        // 2. Digits normalization (Persian & Arabic-Indic to Latin)
        var mixedDigits = "تلفن: ۰۹۱۲۳۴۵۶۷۸۹ و کد: ١٢٣٤٥";
        var normDigits = PersianTextNormalizer.Normalize(mixedDigits);
        Assert.Equal("تلفن: 09123456789 و کد: 12345", normDigits);

        // 3. Diacritics and Tashdid removal
        var textWithTashdid = "محمَّدٌ رِضَا";
        Assert.Equal("محمد رضا", PersianTextNormalizer.Normalize(textWithTashdid));

        // 4. ZWNJ (نیم‌فاصله) conversion and multiple space collapsing
        var textWithZwnj = "دانش\u200cآموز    کلاس    اول";
        Assert.Equal("دانش آموز کلاس اول", PersianTextNormalizer.Normalize(textWithZwnj));
    }

    [Fact]
    public void PersianTextNormalizer_SearchToken_ProducesIdenticalTokensForVariations()
    {
        // "محمّدرضا حسینی" vs "محمدرضا حسيني" vs "محمّد رضا حسینی"
        var name1 = "محمّدرضا حسینی";
        var name2 = "محمدرضا حسيني";
        var name3 = "محمّد رضا حسینی";

        var token1 = PersianTextNormalizer.NormalizeForSearch(name1);
        var token2 = PersianTextNormalizer.NormalizeForSearch(name2);
        var token3 = PersianTextNormalizer.NormalizeForSearch(name3);

        Assert.Equal(token1, token2);
        Assert.Equal(token1, token3);
        Assert.Equal("محمدرضاحسینی", token1);
    }

    [Fact]
    public void IranIdentityValidators_ValidatesNationalCodeWithMod11()
    {
        // Valid Iranian National Code samples:
        // "0077993047" -> 0*10 + 0*9 + 7*8 + 7*7 + 9*6 + 9*5 + 3*4 + 0*3 + 4*2 = 0+0+56+49+54+45+12+0+8 = 224 % 11 = 4. Control digit = 11-4 = 7. Match!
        Assert.True(IranIdentityValidators.IsValidNationalCode("0077993047"));

        // "0081234560" -> calculated valid
        // Test with Persian digits
        Assert.True(IranIdentityValidators.IsValidNationalCode("۰۰۷۷۹۹۳۰۴۷"));

        // Invalid: all repeating digits
        Assert.False(IranIdentityValidators.IsValidNationalCode("1111111111"));
        Assert.False(IranIdentityValidators.IsValidNationalCode("0000000000"));

        // Invalid: wrong length
        Assert.False(IranIdentityValidators.IsValidNationalCode("12345"));
        Assert.False(IranIdentityValidators.IsValidNationalCode(""));

        // Invalid: wrong checksum
        Assert.False(IranIdentityValidators.IsValidNationalCode("0077993048"));
    }

    [Fact]
    public void IranIdentityValidators_ValidatesIbanWithMod97()
    {
        var bban = "0170000000100324200001";
        var checkDigits = IranIdentityValidators.CalculateIbanCheckDigits(bban);
        var validIban = $"IR{checkDigits}{bban}";

        Assert.True(IranIdentityValidators.IsValidIban(validIban));

        // Valid with lowercase or spaces
        Assert.True(IranIdentityValidators.IsValidIban($"ir {checkDigits} 0170 0000 0010 0324 2000 01"));

        // Invalid prefix
        Assert.False(IranIdentityValidators.IsValidIban($"US{checkDigits}{bban}"));

        // Invalid length
        Assert.False(IranIdentityValidators.IsValidIban("IR020170000000100324200"));

        // Invalid checksum (tampered last digit)
        var invalidIban = validIban[..^1] + (validIban[^1] == '1' ? '2' : '1');
        Assert.False(IranIdentityValidators.IsValidIban(invalidIban));
    }

    [Fact]
    public void JalaliCalendarHelper_CalculatesLeapYearAndMonthRangesAccurately()
    {
        // 1403 is Leap Year in Persian Calendar
        Assert.True(JalaliCalendarHelper.IsLeapYear(1403));
        Assert.Equal(30, JalaliCalendarHelper.GetDaysInMonth(1403, 12)); // Esfand has 30 days in 1403

        // 1404 is Normal Year
        Assert.False(JalaliCalendarHelper.IsLeapYear(1404));
        Assert.Equal(29, JalaliCalendarHelper.GetDaysInMonth(1404, 12)); // Esfand has 29 days in 1404

        // Farvardin (Month 1) has 31 days
        Assert.Equal(31, JalaliCalendarHelper.GetDaysInMonth(1405, 1));

        // Mehr (Month 7) has 30 days
        Assert.Equal(30, JalaliCalendarHelper.GetDaysInMonth(1405, 7));

        // Month UTC Range calculation
        var (startUtc, endUtc) = JalaliCalendarHelper.GetMonthDateRangeUtc(1405, 1);
        Assert.True(endUtc > startUtc);
        Assert.Equal(DateTimeKind.Utc, startUtc.Kind);
        Assert.Equal(DateTimeKind.Utc, endUtc.Kind);
    }

    [Fact]
    public async Task IranSmsGateway_SendsPatternSmsWithTokens()
    {
        // Arrange
        var mockGateway = new MockIranSmsGateway();
        var tokens = new Dictionary<string, string>
        {
            { "token", "سارا" },
            { "token2", "نقاشی دیجیتال" },
            { "token3", "1405/06/15" }
        };

        // Act
        var result = await mockGateway.SendPatternSmsAsync("۰۹۱۲۱۱۱۲۲۳۳", "session_reminder", tokens);

        // Assert
        Assert.True(result.IsSuccess);
        Assert.NotNull(result.MessageId);
        Assert.Equal(1200, result.CostRials);
        Assert.Single(mockGateway.SentMessages);
        Assert.Equal("09121112233", mockGateway.SentMessages.First().Receptor);
        Assert.Equal("session_reminder", mockGateway.SentMessages.First().PatternCode);
    }
}
