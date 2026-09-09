/// مدل پیکربندی و تنظیمات کلاس آنلاین بر پایه Jitsi Meet
class OnlineClassroomConfig {
  /// آدرس سرور جیتسی (پیش‌فرض سرور رسمی meet.jit.si یا سرور خصوصی آکادمی)
  final String serverUrl;

  /// توکن امنیتی JWT جهت احراز هویت در سرورهای محافظت‌شده یا JaaS 8x8
  final String jwtToken;

  /// شناسه AppId برای سرویس ابری 8x8 JaaS (اختیاری)
  final String appId;

  /// پیشوند نام اتاق‌های کلاس
  final String roomPrefix;

  /// ورود به کلاس با میکروفون بی‌صدا به عنوان پیش‌فرض
  final bool startWithAudioMuted;

  /// ورود به کلاس با دوربین خاموش به عنوان پیش‌فرض
  final bool startWithVideoMuted;

  /// باز شدن در پنجره مرورگر خارجی در ویندوز و دسکتاپ
  final bool openInBrowserOnDesktop;

  /// فعال بودن چت متنی درون جلسه
  final bool enableChat;

  /// فعال بودن اشتراک‌گذاری صفحه نمایش
  final bool enableScreenShare;

  /// وضعیت کلی فعال بودن کلاس آنلاین
  final bool isEnabled;

  const OnlineClassroomConfig({
    this.serverUrl = 'https://meet.jit.si',
    this.jwtToken = '',
    this.appId = '',
    this.roomPrefix = 'acadora_',
    this.startWithAudioMuted = false,
    this.startWithVideoMuted = false,
    this.openInBrowserOnDesktop = true,
    this.enableChat = true,
    this.enableScreenShare = true,
    this.isEnabled = true,
  });

  factory OnlineClassroomConfig.fromJson(Map<String, dynamic> json) {
    return OnlineClassroomConfig(
      serverUrl: json['serverUrl']?.toString().trim().isNotEmpty == true
          ? json['serverUrl'].toString().trim()
          : 'https://meet.jit.si',
      jwtToken: json['jwtToken']?.toString().trim() ?? '',
      appId: json['appId']?.toString().trim() ?? '',
      roomPrefix: json['roomPrefix']?.toString().trim() ?? 'acadora_',
      startWithAudioMuted: json['startWithAudioMuted'] == true,
      startWithVideoMuted: json['startWithVideoMuted'] == true,
      openInBrowserOnDesktop: json['openInBrowserOnDesktop'] ?? true,
      enableChat: json['enableChat'] ?? true,
      enableScreenShare: json['enableScreenShare'] ?? true,
      isEnabled: json['isEnabled'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'serverUrl': serverUrl,
        'jwtToken': jwtToken,
        'appId': appId,
        'roomPrefix': roomPrefix,
        'startWithAudioMuted': startWithAudioMuted,
        'startWithVideoMuted': startWithVideoMuted,
        'openInBrowserOnDesktop': openInBrowserOnDesktop,
        'enableChat': enableChat,
        'enableScreenShare': enableScreenShare,
        'isEnabled': isEnabled,
      };

  OnlineClassroomConfig copyWith({
    String? serverUrl,
    String? jwtToken,
    String? appId,
    String? roomPrefix,
    bool? startWithAudioMuted,
    bool? startWithVideoMuted,
    bool? openInBrowserOnDesktop,
    bool? enableChat,
    bool? enableScreenShare,
    bool? isEnabled,
  }) {
    return OnlineClassroomConfig(
      serverUrl: serverUrl ?? this.serverUrl,
      jwtToken: jwtToken ?? this.jwtToken,
      appId: appId ?? this.appId,
      roomPrefix: roomPrefix ?? this.roomPrefix,
      startWithAudioMuted: startWithAudioMuted ?? this.startWithAudioMuted,
      startWithVideoMuted: startWithVideoMuted ?? this.startWithVideoMuted,
      openInBrowserOnDesktop:
          openInBrowserOnDesktop ?? this.openInBrowserOnDesktop,
      enableChat: enableChat ?? this.enableChat,
      enableScreenShare: enableScreenShare ?? this.enableScreenShare,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  /// نام کامل اتاق در Jitsi با لحاظ پیشوند و AppId
  String buildFullRoomName(String rawRoomName) {
    var cleaned = rawRoomName.trim().replaceAll(RegExp(r'[\s/\\?#]+'), '_');
    if (cleaned.isEmpty) {
      cleaned = 'room_general';
    }

    final pfx = roomPrefix.trim();
    final combined = cleaned.startsWith(pfx) ? cleaned : '$pfx$cleaned';

    final cleanAppId = appId.trim();
    if (cleanAppId.isNotEmpty) {
      return '$cleanAppId/$combined';
    }
    return combined;
  }

  /// آدرس کامل مرورگر وب برای پیوستن به اتاق در ویندوز/دسکتاپ
  Uri buildWebMeetingUri({
    required String rawRoomName,
    String? displayName,
    String? email,
    String? subject,
    bool? overrideAudioMuted,
    bool? overrideVideoMuted,
  }) {
    var cleanBase = serverUrl.trim();
    if (!cleanBase.startsWith('http://') && !cleanBase.startsWith('https://')) {
      cleanBase = 'https://$cleanBase';
    }
    if (cleanBase.endsWith('/')) {
      cleanBase = cleanBase.substring(0, cleanBase.length - 1);
    }

    final fullRoom = buildFullRoomName(rawRoomName);
    final roomPath = Uri.encodeFull(fullRoom);

    final muteAudio = overrideAudioMuted ?? startWithAudioMuted;
    final muteVideo = overrideVideoMuted ?? startWithVideoMuted;

    // پارامترهای Hash فرگمنت Jitsi Meet
    final hashFragments = <String>[];

    final token = jwtToken.trim();
    if (token.isNotEmpty) {
      hashFragments.add('jwt=${Uri.encodeComponent(token)}');
    }

    if (displayName != null && displayName.trim().isNotEmpty) {
      hashFragments.add(
          'userInfo.displayName="${Uri.encodeComponent(displayName.trim())}"');
    }

    if (email != null && email.trim().isNotEmpty) {
      hashFragments.add('userInfo.email="${Uri.encodeComponent(email.trim())}"');
    }

    if (subject != null && subject.trim().isNotEmpty) {
      hashFragments.add('config.subject="${Uri.encodeComponent(subject.trim())}"');
    }

    hashFragments.add('config.startWithAudioMuted=$muteAudio');
    hashFragments.add('config.startWithVideoMuted=$muteVideo');
    hashFragments.add('config.prejoinPageEnabled=false');

    final fragment = hashFragments.join('&');
    return Uri.parse('$cleanBase/$roomPath#$fragment');
  }
}
