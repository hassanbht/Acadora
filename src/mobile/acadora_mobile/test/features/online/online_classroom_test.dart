import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/online/domain/online_classroom_config.dart';
import 'package:acadora_mobile/features/online/application/online_classroom_settings_controller.dart';
import 'package:acadora_mobile/features/online/services/jitsi_meet_service.dart';

void main() {
  group('OnlineClassroomConfig Tests', () {
    test('default configuration values are correct', () {
      const config = OnlineClassroomConfig();

      expect(config.serverUrl, 'https://meet.jit.si');
      expect(config.jwtToken, '');
      expect(config.appId, '');
      expect(config.roomPrefix, 'acadora_');
      expect(config.startWithAudioMuted, isFalse);
      expect(config.startWithVideoMuted, isFalse);
      expect(config.openInBrowserOnDesktop, isTrue);
      expect(config.enableChat, isTrue);
      expect(config.enableScreenShare, isTrue);
      expect(config.isEnabled, isTrue);
    });

    test('buildFullRoomName handles prefix and sanitize correctly', () {
      const config = OnlineClassroomConfig(roomPrefix: 'acadora_');

      expect(config.buildFullRoomName('art class 101'), 'acadora_art_class_101');
      expect(config.buildFullRoomName('acadora_already_prefixed'),
          'acadora_already_prefixed');
    });

    test('buildFullRoomName includes appId when present (8x8 JaaS)', () {
      const config = OnlineClassroomConfig(
        appId: 'vpaas-magic-cookie-12345',
        roomPrefix: 'class_',
      );

      final fullRoom = config.buildFullRoomName('drawing');
      expect(fullRoom, 'vpaas-magic-cookie-12345/class_drawing');
    });

    test('buildWebMeetingUri constructs valid Jitsi web URL with fragments', () {
      const config = OnlineClassroomConfig(
        serverUrl: 'https://meet.jit.si',
        jwtToken: 'sample_test_jwt_token',
        startWithAudioMuted: true,
        startWithVideoMuted: true,
      );

      final uri = config.buildWebMeetingUri(
        rawRoomName: 'robotics_room',
        displayName: 'علی بهرامی',
        email: 'ali@acadora.ir',
        subject: 'کلاس رباتیک مقدماتی',
      );

      expect(uri.scheme, 'https');
      expect(uri.host, 'meet.jit.si');
      expect(uri.path, '/acadora_robotics_room');

      final fragment = uri.fragment;
      expect(fragment, contains('jwt=sample_test_jwt_token'));
      expect(fragment, contains('userInfo.displayName='));
      expect(fragment, contains('userInfo.email='));
      expect(fragment, contains('config.startWithAudioMuted=true'));
      expect(fragment, contains('config.startWithVideoMuted=true'));
      expect(fragment, contains('config.prejoinPageEnabled=false'));
    });

    test('toJson and fromJson serialize accurately', () {
      const original = OnlineClassroomConfig(
        serverUrl: 'https://online.acadora.ir',
        jwtToken: 'token_xyz',
        appId: 'app_123',
        roomPrefix: 'room_',
        startWithAudioMuted: true,
        startWithVideoMuted: false,
        openInBrowserOnDesktop: true,
      );

      final json = original.toJson();
      final revived = OnlineClassroomConfig.fromJson(json);

      expect(revived.serverUrl, original.serverUrl);
      expect(revived.jwtToken, original.jwtToken);
      expect(revived.appId, original.appId);
      expect(revived.roomPrefix, original.roomPrefix);
      expect(revived.startWithAudioMuted, original.startWithAudioMuted);
      expect(revived.startWithVideoMuted, original.startWithVideoMuted);
      expect(revived.openInBrowserOnDesktop, original.openInBrowserOnDesktop);
    });
  });

  group('OnlineClassroomSettingsNotifier Tests', () {
    test('applyPublicJitsiPreset resets to public Jitsi server', () async {
      final notifier = OnlineClassroomSettingsNotifier(null);

      await notifier.applyPrivateServerPreset(
        serverUrl: 'https://private.acadora.ir',
        jwtToken: 'secret',
      );
      expect(notifier.state.serverUrl, 'https://private.acadora.ir');

      await notifier.applyPublicJitsiPreset();
      expect(notifier.state.serverUrl, 'https://meet.jit.si');
      expect(notifier.state.jwtToken, '');
      expect(notifier.state.roomPrefix, 'acadora_');
    });

    test('apply8x8JaaSPreset sets appId and 8x8.vc domain', () async {
      final notifier = OnlineClassroomSettingsNotifier(null);

      await notifier.apply8x8JaaSPreset(
        appId: 'vpaas-tenant-999',
        jwtToken: 'jwt_jaas_key',
      );

      expect(notifier.state.serverUrl, 'https://8x8.vc');
      expect(notifier.state.appId, 'vpaas-tenant-999');
      expect(notifier.state.jwtToken, 'jwt_jaas_key');
    });

    test('resetToDefaults restores default config', () async {
      final notifier = OnlineClassroomSettingsNotifier(null);

      await notifier.updateSettings(
        const OnlineClassroomConfig(
          serverUrl: 'https://custom.server.com',
          startWithAudioMuted: true,
        ),
      );
      expect(notifier.state.serverUrl, 'https://custom.server.com');

      await notifier.resetToDefaults();
      expect(notifier.state.serverUrl, 'https://meet.jit.si');
      expect(notifier.state.startWithAudioMuted, isFalse);
    });
  });

  group('JitsiMeetService Tests', () {
    test('instantiates successfully and checks desktop/web platform', () {
      final service = JitsiMeetService();
      // On test environment (desktop test runner):
      expect(service.isWebOrDesktopPlatform(), isTrue);
    });
  });
}
