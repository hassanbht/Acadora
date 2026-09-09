import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/online_classroom_controller.dart';
import '../application/online_classroom_settings_controller.dart';
import '../services/jitsi_meet_service.dart';
import 'online_classroom_settings_screen.dart';
import '../../auth/application/auth_controller.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/theme.dart';

final onlinePlaybackSpeedProvider =
    StateProvider.autoDispose<double>((ref) => 1.0);

class OnlineClassroomScreen extends ConsumerStatefulWidget {
  const OnlineClassroomScreen({super.key});

  @override
  ConsumerState<OnlineClassroomScreen> createState() =>
      _OnlineClassroomScreenState();
}

class _OnlineClassroomScreenState extends ConsumerState<OnlineClassroomScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _chatInputController = TextEditingController();
  final _customRoomController = TextEditingController(text: 'class_digital_art');
  bool _isJoining = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatInputController.dispose();
    _customRoomController.dispose();
    super.dispose();
  }

  Future<void> _joinJitsiMeeting({
    required String roomName,
    required String subject,
  }) async {
    setState(() => _isJoining = true);

    final config = ref.read(onlineClassroomSettingsProvider);
    final jitsiService = ref.read(jitsiMeetServiceProvider);
    final authState = ref.read(authControllerProvider);
    final user = authState.session?.user;
    final state = ref.read(onlineClassroomControllerProvider);

    final result = await jitsiService.joinClassroom(
      config: config,
      roomName: roomName,
      displayName: user?.fullName ?? 'هنرجوی آکادمی',
      email: user?.phoneNumber != null ? '${user!.phoneNumber}@acadora.ir' : null,
      subject: subject,
      overrideAudioMuted: state.isMicMuted,
      overrideVideoMuted: state.isCameraOff,
    );

    setState(() => _isJoining = false);

    if (!mounted) return;

    if (result.isSuccess) {
      final isBrowser = result.value.mode == JitsiLaunchMode.browserWeb;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBrowser
                ? 'کلاس آنلاین در مرورگر وب باز شد (ویندوز / وب)'
                : 'در حال ورود به اتاق ویدیویی درون‌برنامه‌ای...',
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

  void _copyClassLink(String roomName, String subject) {
    final config = ref.read(onlineClassroomSettingsProvider);
    final uri = config.buildWebMeetingUri(
      rawRoomName: roomName,
      subject: subject,
    );

    Clipboard.setData(ClipboardData(text: uri.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('لینک مستقیم ورود به کلاس آنلاین کپی شد'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onlineClassroomControllerProvider);
    final theme = Theme.of(context);
    final authState = ref.watch(authControllerProvider);
    final role = authState.session?.user.role.toLowerCase();
    final canManageSettings = authState.isAdmin ||
        role == 'manager' ||
        role == 'staff' ||
        (authState.session?.user.capabilities.contains('online_class.manage') ?? false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('کلاس آنلاین و وایت‌برد — Jitsi Meet'),
        actions: [
          if (canManageSettings)
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'تنظیمات سرور و توکن کلاس آنلاین (مدیریت/منشی)',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OnlineClassroomSettingsScreen(),
                  ),
                );
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.videocam), text: 'اتاق کلاس زنده'),
            Tab(icon: Icon(Icons.history), text: 'آرشیو ضبط وایت‌برد'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Live Class Room
          _buildLiveRoomTab(state, theme),

          // Tab 2: Whiteboard Replays Archive
          _buildRecordingsArchiveTab(state, theme),
        ],
      ),
    );
  }

  Widget _buildLiveRoomTab(OnlineClassroomState state, ThemeData theme) {
    final session = state.liveSession;
    final config = ref.watch(onlineClassroomSettingsProvider);
    final jitsiService = ref.read(jitsiMeetServiceProvider);
    final isDesktopPlatform = jitsiService.isWebOrDesktopPlatform();

    final activeRoomName = session != null
        ? 'session_${session.sessionId}'
        : _customRoomController.text.trim();
    final activeCourseTitle = session?.courseTitle ?? 'کلاس آنلاین هنر و طراحی دیجیتال';
    final activeTeacherName = session?.teacherName ?? 'استاد دوره';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;

        final videoPlayerBox = Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Center Presentation Content
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.video_camera_front_rounded,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      activeCourseTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$activeTeacherName • سرور: ${Uri.tryParse(config.serverUrl)?.host ?? "meet.jit.si"}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 16),

                    // Primary Jitsi Join Button
                    ElevatedButton.icon(
                      onPressed: _isJoining
                          ? null
                          : () => _joinJitsiMeeting(
                                roomName: activeRoomName,
                                subject: activeCourseTitle,
                              ),
                      icon: _isJoining
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.play_circle_fill, size: 20),
                      label: Text(
                        _isJoining
                            ? 'در حال برقراری ارتباط...'
                            : (isDesktopPlatform
                                ? 'ورود به کلاس آنلاین در مرورگر ویندوز'
                                : 'ورود مستقیم به کلاس آنلاین (Jitsi)'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Copy Link Helper
                    TextButton.icon(
                      onPressed: () => _copyClassLink(activeRoomName, activeCourseTitle),
                      icon: const Icon(Icons.copy, size: 14, color: Colors.white70),
                      label: const Text(
                        'اشتراک و کپی لینک کلاس',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),

              // Live Badge
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.circle, color: Colors.white, size: 8),
                      SizedBox(width: 6),
                      Text('زنده (LIVE)',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),

              // Platform indicator badge
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isDesktopPlatform
                            ? Icons.desktop_windows
                            : Icons.smartphone,
                        color: Colors.white70,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isDesktopPlatform ? 'ویندوز / وب' : 'موبایل',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Controls Bar (Audio/Video presets)
              Positioned(
                bottom: 16,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: state.isMicMuted ? 'میکروفون بسته' : 'میکروفون باز',
                        onPressed: () => ref
                            .read(onlineClassroomControllerProvider.notifier)
                            .toggleMic(),
                        icon: Icon(
                          state.isMicMuted ? Icons.mic_off : Icons.mic,
                          color: state.isMicMuted ? Colors.red : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: state.isCameraOff ? 'دوربین خاموش' : 'دوربین روشن',
                        onPressed: () => ref
                            .read(onlineClassroomControllerProvider.notifier)
                            .toggleCamera(),
                        icon: Icon(
                          state.isCameraOff
                              ? Icons.videocam_off
                              : Icons.videocam,
                          color:
                              state.isCameraOff ? Colors.red : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'اشتراک‌گذاری تصویر صفحه نمایش',
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'قابلیت اشتراک صفحه در محیط جلسه Jitsi فعال است'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.screen_share, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

        final chatSection = Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('گفتگوی زنده کلاس',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text(
                    '${JalaliUtils.toPersianDigits(state.chatMessages.length.toString())} پیام',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: state.chatMessages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline,
                                color: Colors.grey.shade400, size: 36),
                            const SizedBox(height: 8),
                            const Text(
                              'پیام‌های کلاسی یا پرسش از استاد را اینجا بنویسید',
                              style:
                                  TextStyle(color: Colors.grey, fontSize: 11),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: state.chatMessages.length,
                        itemBuilder: (context, index) {
                          final msg = state.chatMessages[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Text(msg,
                                  style: const TextStyle(fontSize: 12)),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _chatInputController,
                      decoration: InputDecoration(
                        hintText: 'ارسال پیام به کلاس...',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onSubmitted: (val) {
                        ref
                            .read(onlineClassroomControllerProvider.notifier)
                            .sendLiveChatMessage(val);
                        _chatInputController.clear();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      ref
                          .read(onlineClassroomControllerProvider.notifier)
                          .sendLiveChatMessage(_chatInputController.text);
                      _chatInputController.clear();
                    },
                    icon: Icon(Icons.send, color: theme.colorScheme.primary),
                  ),
                ],
              ),
            ],
          ),
        );

        if (isDesktop) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(flex: 7, child: videoPlayerBox),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: chatSection),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              SizedBox(
                  height: 300, width: double.infinity, child: videoPlayerBox),
              const SizedBox(height: 12),
              Expanded(child: chatSection),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecordingsArchiveTab(
      OnlineClassroomState state, ThemeData theme) {
    final playbackSpeed = ref.watch(onlinePlaybackSpeedProvider);
    if (state.recordings.isEmpty) {
      return const Center(
        child: Text(
          'هنوز هیچ جلسه ضبط‌شده‌ای در آرشیو ثبت نشده است.',
          style: TextStyle(color: Colors.grey, fontSize: 13),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: state.recordings.length,
      itemBuilder: (context, index) {
        final rec = state.recordings[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.play_circle_filled,
                          color: theme.colorScheme.primary, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rec.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text(
                            'تاریخ: ${rec.sessionDate} • مدت: ${JalaliUtils.toPersianDigits(rec.durationMinutes.toString())} دقیقه',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Playback Speed Selector
                    Row(
                      children: [
                        const Text('سرعت پخش: ',
                            style:
                                TextStyle(fontSize: 11, color: Colors.grey)),
                        DropdownButton<double>(
                          value: playbackSpeed,
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                                value: 1.0,
                                child: Text('1.0x',
                                    style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(
                                value: 1.25,
                                child: Text('1.25x',
                                    style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(
                                value: 1.5,
                                child: Text('1.5x',
                                    style: TextStyle(fontSize: 12))),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              ref
                                  .read(onlinePlaybackSpeedProvider.notifier)
                                  .state = val;
                            }
                          },
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'دانلود ویدیوی جلسه جهت مشاهده آفلاین آغاز شد')),
                            );
                          },
                          icon: const Icon(Icons.download, size: 16),
                          label: const Text('دانلود آفلاین',
                              style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(
                                      'پخش ویدیو با سرعت ${playbackSpeed}x آغاز شد')),
                            );
                          },
                          icon: const Icon(Icons.play_arrow, size: 16),
                          label: const Text('مشاهده وایت‌برد',
                              style: TextStyle(fontSize: 11)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
