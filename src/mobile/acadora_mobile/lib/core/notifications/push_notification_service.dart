import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/push_token_repository.dart';
import '../../firebase_options.dart';
import '../device/device_identity.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint("Handling background FCM message: ${message.messageId}");
  } catch (e) {
    debugPrint("Background FCM message error: $e");
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final repo = ref.watch(pushTokenRepositoryProvider);
  return PushNotificationService(repo);
});

class PushNotificationService {
  final PushTokenRepository _pushTokenRepository;
  bool _isInitialized = false;

  PushNotificationService(this._pushTokenRepository);

  /// Initializes Firebase and configures Messaging listeners & token registration.
  Future<void> initialize() async {
    if (_isInitialized) return;

    // FCM push notifications are supported on Android, iOS, macOS, and Web.
    // Desktop platforms (Windows / Linux) do not have native FCM platform channels in FlutterFire.
    final isSupportedPlatform = kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    if (!isSupportedPlatform) {
      debugPrint(
        'PushNotificationService: FCM push notifications are not supported on ${defaultTargetPlatform.name}. Gracefully bypassed.',
      );
      _isInitialized = true;
      return;
    }

    try {
      // 1. Initialize Firebase Core
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // 2. Register Background Handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      // 3. Request Notification Permissions
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint('FCM Authorization status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        
        // 4. Fetch FCM Token
        final fcmToken = await messaging.getToken();
        if (fcmToken != null && fcmToken.isNotEmpty) {
          debugPrint('FCM Device Token retrieved: $fcmToken');
          await _registerTokenWithBackend(fcmToken);
        }

        // 5. Listen to Token Refresh
        messaging.onTokenRefresh.listen((newToken) async {
          debugPrint('FCM Device Token refreshed: $newToken');
          await _registerTokenWithBackend(newToken);
        });

        // 6. Handle Foreground Messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('Foreground FCM notification: ${message.notification?.title}');
        });

        // 7. Handle Message Click (App opened from background)
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          debugPrint('App opened via FCM notification: ${message.data}');
        });
      }

      _isInitialized = true;
    } on MissingPluginException catch (e) {
      // Graceful fallback when plugin channel is missing or not registered on target
      debugPrint('PushNotificationService bypassed: Missing plugin implementation on current target: $e');
      _isInitialized = true;
    } catch (e) {
      // Graceful degradation when Google Play Services / Firebase is unavailable
      debugPrint('PushNotificationService initialization bypassed/failed: $e');
      _isInitialized = true;
    }
  }

  /// Sends the retrieved FCM token to the backend API.
  Future<void> _registerTokenWithBackend(String token) async {
    try {
      final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
      final res = await _pushTokenRepository.registerDeviceToken(
        fcmToken: token,
        deviceId: deviceId,
      );
      if (res.isSuccess) {
        debugPrint('FCM token successfully registered on server.');
      } else {
        debugPrint('Failed to register FCM token on server: ${res.error.message}');
      }
    } catch (e) {
      debugPrint('Error registering FCM token: $e');
    }
  }
}
