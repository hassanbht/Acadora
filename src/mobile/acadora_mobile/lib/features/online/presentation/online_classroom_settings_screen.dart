import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/online_classroom_settings_controller.dart';
import '../domain/online_classroom_config.dart';
import '../services/jitsi_meet_service.dart';
import '../../../core/theme.dart';

class OnlineClassroomSettingsScreen extends ConsumerStatefulWidget {
  const OnlineClassroomSettingsScreen({super.key});

  @override
  ConsumerState<OnlineClassroomSettingsScreen> createState() =>
      _OnlineClassroomSettingsScreenState();
}

class _OnlineClassroomSettingsScreenState
    extends ConsumerState<OnlineClassroomSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _serverUrlController;
  late TextEditingController _jwtTokenController;
  late TextEditingController _appIdController;
  late TextEditingController _roomPrefixController;

  late bool _startWithAudioMuted;
  late bool _startWithVideoMuted;
  late bool _openInBrowserOnDesktop;
  late bool _enableChat;
  late bool _enableScreenShare;
  late bool _isEnabled;

  bool _isTokenVisible = false;
  bool _isTestingConnection = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(onlineClassroomSettingsProvider);
    _initControllers(config);
  }

  void _initControllers(OnlineClassroomConfig config) {
    _serverUrlController = TextEditingController(text: config.serverUrl);
    _jwtTokenController = TextEditingController(text: config.jwtToken);
    _appIdController = TextEditingController(text: config.appId);
    _roomPrefixController = TextEditingController(text: config.roomPrefix);

    _startWithAudioMuted = config.startWithAudioMuted;
    _startWithVideoMuted = config.startWithVideoMuted;
    _openInBrowserOnDesktop = config.openInBrowserOnDesktop;
    _enableChat = config.enableChat;
    _enableScreenShare = config.enableScreenShare;
    _isEnabled = config.isEnabled;
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _jwtTokenController.dispose();
    _appIdController.dispose();
    _roomPrefixController.dispose();
    super.dispose();
  }

  OnlineClassroomConfig _buildCurrentConfig() {
    return OnlineClassroomConfig(
      serverUrl: _serverUrlController.text.trim(),
      jwtToken: _jwtTokenController.text.trim(),
      appId: _appIdController.text.trim(),
      roomPrefix: _roomPrefixController.text.trim(),
      startWithAudioMuted: _startWithAudioMuted,
      startWithVideoMuted: _startWithVideoMuted,
      openInBrowserOnDesktop: _openInBrowserOnDesktop,
      enableChat: _enableChat,
      enableScreenShare: _enableScreenShare,
      isEnabled: _isEnabled,
    );
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    final config = _buildCurrentConfig();
    await ref
        .read(onlineClassroomSettingsProvider.notifier)
        .updateSettings(config);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تنظیمات سرور کلاس آنلاین Jitsi با موفقیت ذخیره شد'),
          backgroundColor: Colors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _testConnection() async {
    setState(() => _isTestingConnection = true);
    final config = _buildCurrentConfig();
    final jitsiService = ref.read(jitsiMeetServiceProvider);

    final result = await jitsiService.joinClassroom(
      config: config,
      roomName: 'test_meeting_${DateTime.now().millisecondsSinceEpoch % 10000}',
      displayName: 'مدیریت / منشی آکادمی',
      subject: 'آزمایش اتصال کلاس آنلاین Jitsi Meet',
    );

    setState(() => _isTestingConnection = false);

    if (!mounted) return;

    if (result.isSuccess) {
      final isBrowser = result.value.mode == JitsiLaunchMode.browserWeb;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBrowser
                ? 'اتاق تست Jitsi با موفقیت در مرورگر سیستم باز شد'
                : 'اتاق تست Jitsi به صورت بومی اجرا گردید',
          ),
          backgroundColor: Colors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error.message),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _copySampleLink() {
    final config = _buildCurrentConfig();
    final uri = config.buildWebMeetingUri(
      rawRoomName: 'demo_classroom',
      displayName: 'هنرجوی نمونه',
      subject: 'کلاس هنر و رایانه',
    );

    Clipboard.setData(ClipboardData(text: uri.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('لینک نمونه اتاق در حافظه کپی شد'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تنظیمات کلاس آنلاین و جیتسی (Jitsi)'),
        actions: [
          TextButton.icon(
            onPressed: _saveSettings,
            icon: const Icon(Icons.check, color: Colors.white, size: 18),
            label: const Text('ذخیره',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 32 : 16,
            vertical: 20,
          ),
          children: [
            // Banner & Overview
            _buildHeaderBanner(),
            const SizedBox(height: 16),

            // Quick Presets
            _buildPresetsCard(),
            const SizedBox(height: 16),

            // Server & Token Config
            _buildServerConfigCard(),
            const SizedBox(height: 16),

            // Video / Audio / Desktop Preferences
            _buildPreferencesCard(),
            const SizedBox(height: 16),

            // Live Preview & Test Join Card
            _buildTestConnectionCard(),
            const SizedBox(height: 24),

            // Save and Reset Actions
            _buildBottomButtons(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF0F766E), const Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D9488).withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.video_camera_front,
                color: Colors.white, size: 36),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'مدیریت بستر کلاس آنلاین Jitsi Meet',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'تنظیم سرور ویدیویی، توکن‌های امنیتی و نحوه اتصال هنرجویان و اساتید در ویندوز و موبایل.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetsCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.bolt, color: Color(0xFFD97706), size: 20),
                SizedBox(width: 8),
                Text(
                  'الگوهای سریع راه‌اندازی سرور (Quick Presets)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'یکی از حالات پیش‌فرض زیر را برای تنظیم فوری انتخاب فرمایید:',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.public, size: 16),
                  label: const Text('سرور عمومی Jitsi (رایگان)',
                      style: TextStyle(fontSize: 12)),
                  backgroundColor: Colors.teal.shade50,
                  onPressed: () {
                    setState(() {
                      _serverUrlController.text = 'https://meet.jit.si';
                      _jwtTokenController.text = '';
                      _appIdController.text = '';
                      _roomPrefixController.text = 'acadora_';
                    });
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.dns_outlined, size: 16),
                  label: const Text('سرور اختصاصی آموزشگاه',
                      style: TextStyle(fontSize: 12)),
                  backgroundColor: Colors.blue.shade50,
                  onPressed: () {
                    setState(() {
                      _serverUrlController.text = 'https://online.acadora.ir';
                      _roomPrefixController.text = 'class_';
                    });
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.cloud_outlined, size: 16),
                  label: const Text('سرویس ابری 8x8 JaaS',
                      style: TextStyle(fontSize: 12)),
                  backgroundColor: Colors.purple.shade50,
                  onPressed: () {
                    setState(() {
                      _serverUrlController.text = 'https://8x8.vc';
                      _roomPrefixController.text = 'room_';
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServerConfigCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.settings_ethernet,
                    color: Color(0xFF0D9488), size: 20),
                SizedBox(width: 8),
                Text(
                  'آدرس سرور و توکن احراز هویت',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
            const Divider(height: 24),

            // Server URL
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                controller: _serverUrlController,
                decoration: const InputDecoration(
                  labelText: 'Jitsi Server URL',
                  hintText: 'https://meet.jit.si',
                  prefixIcon: Icon(Icons.link),
                  border: OutlineInputBorder(),
                  helperText:
                      'آدرس سرور Jitsi Meet (پیش‌فرض: https://meet.jit.si)',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'لطفاً آدرس سرور Jitsi را وارد نمایید';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),

            // Room Prefix
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                controller: _roomPrefixController,
                decoration: const InputDecoration(
                  labelText: 'Room Name Prefix',
                  hintText: 'acadora_',
                  prefixIcon: Icon(Icons.label_outline),
                  border: OutlineInputBorder(),
                  helperText: 'پیشوند شناسه اتاق‌ها جهت تمایز در سرور مشترک',
                ),
              ),
            ),
            const SizedBox(height: 16),

            // App ID (Optional for JaaS)
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                controller: _appIdController,
                decoration: const InputDecoration(
                  labelText: 'App ID / Tenant (8x8 JaaS - اختیاری)',
                  hintText: 'vpaas-magic-cookie-xxxxxx',
                  prefixIcon: Icon(Icons.fingerprint),
                  border: OutlineInputBorder(),
                  helperText:
                      'تنها در صورت استفاده از 8x8 Video API (JaaS) وارد شود',
                ),
              ),
            ),
            const SizedBox(height: 16),

            // JWT Token (Optional)
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                controller: _jwtTokenController,
                obscureText: !_isTokenVisible,
                maxLines: 1,
                decoration: InputDecoration(
                  labelText: 'JWT Auth Token (اختیاری)',
                  hintText: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
                  prefixIcon: const Icon(Icons.vpn_key),
                  border: const OutlineInputBorder(),
                  helperText:
                      'توکن امضا شده برای سرورهای احراز هویت شده یا JaaS',
                  suffixIcon: IconButton(
                    icon: Icon(_isTokenVisible
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _isTokenVisible = !_isTokenVisible),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferencesCard() {
    final isDesktopPlatform = ref.read(jitsiMeetServiceProvider).isWebOrDesktopPlatform();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.tune, color: Color(0xFF0D9488), size: 20),
                SizedBox(width: 8),
                Text(
                  'تنظیمات پیش‌فرض و رفتار در سیستم‌عامل‌ها',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
            const Divider(height: 24),
            SwitchListTile(
              title: const Text('ورود با میکروفون بی‌صدا (Muted)'),
              subtitle: const Text(
                  'کاربران هنگام پیوستن به جلسه، ابتدا میکروفون بسته دارند'),
              value: _startWithAudioMuted,
              onChanged: (val) => setState(() => _startWithAudioMuted = val),
            ),
            SwitchListTile(
              title: const Text('ورود با وب‌کم خاموش (Video Off)'),
              subtitle: const Text(
                  'تصویر دوربین در لحظه اول خاموش است تا کاربر آماده شود'),
              value: _startWithVideoMuted,
              onChanged: (val) => setState(() => _startWithVideoMuted = val),
            ),
            SwitchListTile(
              title: const Text('اجرا در مرورگر سیستم در ویندوز و دسکتاپ'),
              subtitle: Text(
                isDesktopPlatform
                    ? 'پلتفرم فعلی شما دسکتاپ/ویندوز است و کلاس در مرورگر وب باز خواهد شد'
                    : 'در ویندوز، مک و لینوکس کلاس از طریق مرورگر پیش‌فرض سیستم باز می‌شود',
              ),
              value: _openInBrowserOnDesktop,
              onChanged: (val) =>
                  setState(() => _openInBrowserOnDesktop = val),
            ),
            SwitchListTile(
              title: const Text('فعال بودن چت متنی درون جلسه'),
              subtitle: const Text('امکان گفتگوی متنی درون محیط Jitsi'),
              value: _enableChat,
              onChanged: (val) => setState(() => _enableChat = val),
            ),
            SwitchListTile(
              title: const Text('فعال بودن اشتراک‌گذاری تصویر صفحه نمایش'),
              subtitle: const Text(
                  'امکان Screen Share برای استاد یا ارائه‌دهنده'),
              value: _enableScreenShare,
              onChanged: (val) => setState(() => _enableScreenShare = val),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestConnectionCard() {
    final config = _buildCurrentConfig();
    final sampleUri = config.buildWebMeetingUri(
      rawRoomName: 'sample_classroom',
      displayName: 'هنرجو',
    );

    return Card(
      color: Colors.teal.shade50.withOpacity(0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.teal.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Icon(Icons.network_check, color: Colors.teal, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'تست اتصال و پیش‌نمایش لینک کلاس',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(0xFF0F766E)),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: _copySampleLink,
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('کپی لینک نمونه',
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.teal.shade100),
                ),
                child: Text(
                  sampleUri.toString(),
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isTestingConnection ? null : _testConnection,
                icon: _isTestingConnection
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.play_circle_outline),
                label: Text(_isTestingConnection
                    ? 'در حال برقراری تماس تستی...'
                    : 'ورود آزمایشی به اتاق تست (Test Room)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomButtons() {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: ElevatedButton.icon(
            onPressed: _saveSettings,
            icon: const Icon(Icons.save),
            label: const Text('ذخیره تغییرات'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 1,
          child: OutlinedButton(
            onPressed: () {
              ref
                  .read(onlineClassroomSettingsProvider.notifier)
                  .resetToDefaults();
              final def = ref.read(onlineClassroomSettingsProvider);
              setState(() {
                _initControllers(def);
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('تنظیمات به حالت پیش‌فرض بازگردانی شد')),
              );
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('پیش‌فرض اولیه'),
          ),
        ),
      ],
    );
  }
}
