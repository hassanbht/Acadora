import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/online_classroom_controller.dart';
import '../../../../core/jalali_utils.dart';

final onlinePlaybackSpeedProvider =
    StateProvider.autoDispose<double>((ref) => 1.0);

class OnlineClassroomScreen extends ConsumerStatefulWidget {
  const OnlineClassroomScreen({super.key});

  @override
  ConsumerState<OnlineClassroomScreen> createState() => _OnlineClassroomScreenState();
}

class _OnlineClassroomScreenState extends ConsumerState<OnlineClassroomScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _chatInputController = TextEditingController();


  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chatInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onlineClassroomControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('کلاس آنلاین و وایت‌برد — آکادورا'),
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

    if (session == null) {
      return const Center(child: Text('جلسه زنده‌ای در حال برگزاری نیست'));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 768;

        final videoPlayerBox = Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cast_for_education, size: 72, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    session.courseTitle,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${session.teacherName} • ${JalaliUtils.toPersianDigits(session.participantsCount.toString())} نفر آنلاین',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              // Live Badge
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.circle, color: Colors.white, size: 8),
                      SizedBox(width: 6),
                      Text('زنده (LIVE)', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              // Bottom Controls Bar
              Positioned(
                bottom: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => ref.read(onlineClassroomControllerProvider.notifier).toggleMic(),
                        icon: Icon(
                          state.isMicMuted ? Icons.mic_off : Icons.mic,
                          color: state.isMicMuted ? Colors.red : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => ref.read(onlineClassroomControllerProvider.notifier).toggleCamera(),
                        icon: Icon(
                          state.isCameraOff ? Icons.videocam_off : Icons.videocam,
                          color: state.isCameraOff ? Colors.red : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('اشتراک‌گذاری صفحه نمایش با موفقیت فعال شد')),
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
              const Text('گفتگوی زنده کلاس', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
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
                        child: Text(msg, style: const TextStyle(fontSize: 12)),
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      ref.read(onlineClassroomControllerProvider.notifier).sendLiveChatMessage(_chatInputController.text);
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
              SizedBox(height: 240, width: double.infinity, child: videoPlayerBox),
              const SizedBox(height: 12),
              Expanded(child: chatSection),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecordingsArchiveTab(OnlineClassroomState state, ThemeData theme) {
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                      child: Icon(Icons.play_circle_filled, color: theme.colorScheme.primary, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rec.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text(
                            'تاریخ: ${rec.sessionDate} • مدت: ${JalaliUtils.toPersianDigits(rec.durationMinutes.toString())} دقیقه',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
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
                        const Text('سرعت پخش: ', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        DropdownButton<double>(
                          value: playbackSpeed,
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 1.0, child: Text('1.0x', style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(value: 1.25, child: Text('1.25x', style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(value: 1.5, child: Text('1.5x', style: TextStyle(fontSize: 12))),
                          ],
                          onChanged: (val) {
                            if (val != null) ref.read(onlinePlaybackSpeedProvider.notifier).state = val;
                          },
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('دانلود ویدیوی جلسه جهت مشاهده آفلاین آغاز شد')),
                            );
                          },
                          icon: const Icon(Icons.download, size: 16),
                          label: const Text('دانلود آفلاین', style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('پخش ویدیو با سرعت ${playbackSpeed}x آغاز شد')),
                            );
                          },
                          icon: const Icon(Icons.play_arrow, size: 16),
                          label: const Text('مشاهده وایت‌برد', style: TextStyle(fontSize: 11)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
