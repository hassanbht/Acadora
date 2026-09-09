import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import 'package:url_launcher/url_launcher.dart';
import '../domain/online_classroom_config.dart';
import '../application/online_classroom_settings_controller.dart';
import '../../../core/result.dart';

enum JitsiLaunchMode {
  nativeSdk,
  browserWeb,
}

class JitsiLaunchResult {
  final bool isSuccess;
  final JitsiLaunchMode mode;
  final String meetingUrl;
  final String? errorMessage;

  const JitsiLaunchResult({
    required this.isSuccess,
    required this.mode,
    required this.meetingUrl,
    this.errorMessage,
  });
}

class JitsiMeetService {
  final JitsiMeet _jitsiMeet;

  JitsiMeetService([JitsiMeet? jitsiMeet])
      : _jitsiMeet = jitsiMeet ?? JitsiMeet();

  /// بررسی اینکه آیا سیستم‌عامل فعلی نیازمند باز شدن تحت وب (مرورگر) است یا خیر
  bool isWebOrDesktopPlatform() {
    if (kIsWeb) return true;
    try {
      return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    } catch (_) {
      return false;
    }
  }

  /// ورود به کلاس آنلاین با تشخیص هوشمند پلتفرم و استفاده از تنظیمات جیتسی
  Future<Result<JitsiLaunchResult>> joinClassroom({
    required OnlineClassroomConfig config,
    required String roomName,
    String? displayName,
    String? email,
    String? subject,
    bool? overrideAudioMuted,
    bool? overrideVideoMuted,
    bool forceWebBrowser = false,
  }) async {
    final webUri = config.buildWebMeetingUri(
      rawRoomName: roomName,
      displayName: displayName,
      email: email,
      subject: subject,
      overrideAudioMuted: overrideAudioMuted,
      overrideVideoMuted: overrideVideoMuted,
    );

    // ۱. در ویندوز، مک، لینوکس، وب یا در صورت درخواست صریح: باز شدن تحت وب
    if (forceWebBrowser ||
        config.openInBrowserOnDesktop ||
        isWebOrDesktopPlatform()) {
      return _launchInWebBrowser(webUri);
    }

    // ۲. در سیستم‌عامل‌های موبایل (اندروید و iOS): اجرای بومی درون اپ
    try {
      final fullRoomName = config.buildFullRoomName(roomName);
      final audioMuted = overrideAudioMuted ?? config.startWithAudioMuted;
      final videoMuted = overrideVideoMuted ?? config.startWithVideoMuted;

      final options = JitsiMeetConferenceOptions(
        serverURL: config.serverUrl.trim().isNotEmpty
            ? config.serverUrl.trim()
            : 'https://meet.jit.si',
        room: fullRoomName,
        token: config.jwtToken.trim().isNotEmpty
            ? config.jwtToken.trim()
            : null,
        configOverrides: {
          'startWithAudioMuted': audioMuted,
          'startWithVideoMuted': videoMuted,
          'subject': subject ?? 'کلاس آنلاین آکادورا',
          'prejoinPageEnabled': false,
        },
        featureFlags: {
          'chat.enabled': config.enableChat,
          'screen-sharing.enabled': config.enableScreenShare,
          'welcomepage.enabled': false,
          'invite.enabled': false,
        },
        userInfo: (displayName != null || email != null)
            ? JitsiMeetUserInfo(
                displayName: displayName,
                email: email,
              )
            : null,
      );

      await _jitsiMeet.join(options);

      return Result.success(
        JitsiLaunchResult(
          isSuccess: true,
          mode: JitsiLaunchMode.nativeSdk,
          meetingUrl: webUri.toString(),
        ),
      );
    } catch (e) {
      // در صورت بروز خطا در SDK موبایل، فال‌بک به مرورگر وب
      return _launchInWebBrowser(webUri);
    }
  }

  /// باز کردن آدرس کلاس در مرورگر پیش‌فرض سیستم (ویندوز / وب)
  Future<Result<JitsiLaunchResult>> _launchInWebBrowser(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (launched) {
        return Result.success(
          JitsiLaunchResult(
            isSuccess: true,
            mode: JitsiLaunchMode.browserWeb,
            meetingUrl: uri.toString(),
          ),
        );
      } else {
        return Result.failure(
          AppError(
            code: 'browser_launch_failed',
            message:
                'امکان باز کردن خودکار مرورگر وجود نداشت. لطفاً لینک کلاس را کپی کنید.',
          ),
        );
      }
    } catch (e) {
      return Result.failure(
        AppError(
          code: 'browser_launch_error',
          message: 'خطا در باز کردن مرورگر: $e',
        ),
      );
    }
  }

  /// قطع اتصال یا خروج از جلسه فعلی
  Future<void> hangUp() async {
    try {
      if (!isWebOrDesktopPlatform()) {
        await _jitsiMeet.hangUp();
      }
    } catch (_) {}
  }
}

final jitsiMeetServiceProvider = Provider<JitsiMeetService>((ref) {
  return JitsiMeetService();
});
