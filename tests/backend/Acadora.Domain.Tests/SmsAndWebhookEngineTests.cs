using Acadora.Infrastructure.Services;
using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class SmsAndWebhookEngineTests
{
    [Fact]
    public async Task KavenegarAdapter_ValidatesMissingApiKeyAndInvalidPhone()
    {
        var adapterWithNoKey = new KavenegarSmsAdapter("");
        var phone = PhoneNumber.Create("09123456789").Value;
        var parameters = new Dictionary<string, string> { { "token", "1234" } };

        var result = await adapterWithNoKey.SendPatternSmsAsync(phone, "verify-otp", parameters);
        Assert.True(result.IsFailure);
        Assert.Equal("sms.missing_api_key", result.Error.Code);

        var adapter = new KavenegarSmsAdapter("test-api-key");
        var emptyPatternResult = await adapter.SendPatternSmsAsync(phone, "", parameters);
        Assert.True(emptyPatternResult.IsFailure);
        Assert.Equal("sms.invalid_pattern", emptyPatternResult.Error.Code);
    }

    [Fact]
    public async Task MelipayamakAdapter_ValidatesNonNumericPatternAndMissingCredentials()
    {
        var adapter = new MelipayamakSmsAdapter("user", "pass");
        var phone = PhoneNumber.Create("09123456789").Value;
        var parameters = new Dictionary<string, string> { { "val1", "5678" } };

        var invalidPatternResult = await adapter.SendPatternSmsAsync(phone, "non-numeric-pattern", parameters);
        Assert.True(invalidPatternResult.IsFailure);
        Assert.Equal("sms.invalid_body_id", invalidPatternResult.Error.Code);

        var noCredsAdapter = new MelipayamakSmsAdapter("", "");
        var noCredsResult = await noCredsAdapter.SendPatternSmsAsync(phone, "123456", parameters);
        Assert.True(noCredsResult.IsFailure);
        Assert.Equal("sms.missing_credentials", noCredsResult.Error.Code);
    }

    [Fact]
    public void WebhookDispatcher_ComputesAndVerifiesHmacSignature()
    {
        var secret = "super-secret-webhook-key-2026";
        var payload = "{\"event\":\"AttendanceMarked\",\"studentId\":\"11111111-1111-1111-1111-111111111111\"}";

        var signature = WebhookDispatcherEngine.ComputeHmacSignature(payload, secret);

        Assert.NotNull(signature);
        Assert.NotEmpty(signature);
        Assert.Equal(64, signature.Length); // 32 bytes in hex = 64 characters

        // Correct payload & secret
        var isValid = WebhookDispatcherEngine.VerifyHmacSignature(payload, signature, secret);
        Assert.True(isValid);

        // Tampered payload
        var tamperedPayload = "{\"event\":\"AttendanceMarked\",\"studentId\":\"22222222-2222-2222-2222-222222222222\"}";
        var isTamperedValid = WebhookDispatcherEngine.VerifyHmacSignature(tamperedPayload, signature, secret);
        Assert.False(isTamperedValid);

        // Wrong secret
        var isWrongSecretValid = WebhookDispatcherEngine.VerifyHmacSignature(payload, signature, "wrong-secret");
        Assert.False(isWrongSecretValid);
    }

    [Fact]
    public async Task WebhookDispatcher_ReturnsErrorOnEmptyTargetUrl()
    {
        var dispatcher = new WebhookDispatcherEngine();
        var result = await dispatcher.DispatchAsync("", "test.event", new { hello = "world" }, "secret");

        Assert.False(result.IsSuccess);
        Assert.Equal(400, result.StatusCode);
        Assert.Contains("Target URL is required", result.ErrorMessage);
    }
}
