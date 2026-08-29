using Acadora.SharedKernel;
using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.Adapters;

public interface IPushProvider
{
    Task<Result<bool>> SendPushNotificationAsync(string fcmToken, string title, string body, Dictionary<string, string>? data = null, CancellationToken ct = default);
    Task<Result<int>> SendMulticastPushNotificationAsync(IEnumerable<string> fcmTokens, string title, string body, Dictionary<string, string>? data = null, CancellationToken ct = default);
}

public sealed class FirebasePushProvider : IPushProvider
{
    private readonly ILogger<FirebasePushProvider> _logger;
    private readonly bool _isFirebaseInitialized;

    public FirebasePushProvider(ILogger<FirebasePushProvider> logger)
    {
        _logger = logger;
        _isFirebaseInitialized = EnsureFirebaseInitialized();
    }

    private bool EnsureFirebaseInitialized()
    {
        if (FirebaseApp.DefaultInstance != null) return true;

        try
        {
            var baseDir = AppDomain.CurrentDomain.BaseDirectory;
            var currentDir = Directory.GetCurrentDirectory();
            var candidatePaths = new[]
            {
                Path.Combine(baseDir, "firebase-adminsdk.json"),
                Path.Combine(currentDir, "firebase-adminsdk.json"),
                Path.Combine(baseDir, "..", "..", "..", "firebase-adminsdk.json"),
                Path.Combine(currentDir, "src", "backend", "Acadora.Api", "firebase-adminsdk.json"),
                @"D:\Project\Acadora\src\backend\Acadora.Api\firebase-adminsdk.json"
            };

            string? foundPath = candidatePaths.FirstOrDefault(File.Exists);

            if (foundPath != null)
            {
                FirebaseApp.Create(new AppOptions
                {
                    Credential = GoogleCredential.FromFile(foundPath)
                });
                _logger.LogInformation("FirebaseAdmin initialized successfully using credentials at {Path}", foundPath);
                return true;
            }
            else
            {
                _logger.LogWarning("firebase-adminsdk.json file not found in any candidate paths. Push notification provider is running in Sandbox mode.");
                return false;
            }
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to initialize FirebaseAdmin SDK. Falling back to Sandbox mode.");
            return false;
        }
    }

    public async Task<Result<bool>> SendPushNotificationAsync(
        string fcmToken,
        string title,
        string body,
        Dictionary<string, string>? data = null,
        CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(fcmToken))
            return Error.Validation("push.token_empty", "توکن FCM برای ارسال نوتیفیکیشن الزامی است");

        if (!_isFirebaseInitialized)
        {
            _logger.LogInformation("[Sandbox Push] To: {Token}, Title: {Title}, Body: {Body}", fcmToken, title, body);
            return true;
        }

        try
        {
            var message = new Message
            {
                Token = fcmToken,
                Notification = new Notification
                {
                    Title = title,
                    Body = body
                },
                Data = data
            };

            var response = await FirebaseMessaging.DefaultInstance.SendAsync(message, ct);
            _logger.LogInformation("FCM Push Notification sent successfully. MessageId: {MessageId}", response);
            return true;
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to send FCM Push notification to token {Token}", fcmToken);
            return Error.Failure("push.send_failed", $"خطا در ارسال نوتیفیکیشن: {ex.Message}");
        }
    }

    public async Task<Result<int>> SendMulticastPushNotificationAsync(
        IEnumerable<string> fcmTokens,
        string title,
        string body,
        Dictionary<string, string>? data = null,
        CancellationToken ct = default)
    {
        var tokenList = fcmTokens.Where(t => !string.IsNullOrWhiteSpace(t)).Distinct().ToList();
        if (tokenList.Count == 0)
            return Error.Validation("push.tokens_empty", "حداقل یک توکن FCM معتبر الزامی است");

        if (!_isFirebaseInitialized)
        {
            _logger.LogInformation("[Sandbox Multicast Push] To {Count} tokens, Title: {Title}", tokenList.Count, title);
            return tokenList.Count;
        }

        try
        {
            var message = new MulticastMessage
            {
                Tokens = tokenList,
                Notification = new Notification
                {
                    Title = title,
                    Body = body
                },
                Data = data
            };

            var response = await FirebaseMessaging.DefaultInstance.SendEachForMulticastAsync(message, ct);
            _logger.LogInformation("FCM Multicast Push sent. Success: {SuccessCount}/{Total}", response.SuccessCount, tokenList.Count);
            return response.SuccessCount;
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to send FCM Multicast Push notification");
            return Error.Failure("push.multicast_failed", $"خطا در ارسال گروهی نوتیفیکیشن: {ex.Message}");
        }
    }
}
