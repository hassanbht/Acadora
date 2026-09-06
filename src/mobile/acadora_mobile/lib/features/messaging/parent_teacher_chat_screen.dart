import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class DirectChatMessageModel {
  final String sender;
  final String text;
  final bool isMe;
  final DateTime timestamp;

  DirectChatMessageModel({
    required this.sender,
    required this.text,
    required this.isMe,
    required this.timestamp,
  });
}

class ChatMessagesNotifier extends StateNotifier<List<DirectChatMessageModel>> {
  ChatMessagesNotifier(super.initial);

  void addMessage(DirectChatMessageModel msg) {
    state = [...state, msg];
  }

  void setMessages(List<DirectChatMessageModel> messages) {
    state = messages;
  }
}

final chatMessagesProvider = StateNotifierProvider.autoDispose<
    ChatMessagesNotifier, List<DirectChatMessageModel>>((ref) {
  return ChatMessagesNotifier([
    DirectChatMessageModel(
      sender: 'استاد علیرضا بهرامی',
      text:
          'سلام و وقت بخیر، آرتین عزیز در جلسه امروز عملکرد درخشانی در ترکیب‌بندی داشت. لطفا تمرین صفحه ۱۲ را تا جلسه بعد ارسال نمایید.',
      isMe: false,
      timestamp: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    DirectChatMessageModel(
      sender: 'ولی هنرجو',
      text:
          'سلام استاد عزیز، ممنون از زحمات شما. فایل تمرین تکمیل‌شده آرتین را آماده کردیم و امشب بارگذاری می‌کنیم.',
      isMe: true,
      timestamp: DateTime.now().subtract(const Duration(minutes: 30)),
    ),
  ]);
});

class ParentTeacherChatScreen extends ConsumerStatefulWidget {
  final String teacherName;
  final String studentName;
  final List<DirectChatMessageModel>? sampleMessages;
  final Function(String text)? onSendMessage;

  const ParentTeacherChatScreen({
    super.key,
    this.teacherName = 'استاد علیرضا بهرامی',
    this.studentName = 'آرتین بهتویی',
    this.sampleMessages,
    this.onSendMessage,
  });

  @override
  ConsumerState<ParentTeacherChatScreen> createState() =>
      _ParentTeacherChatScreenState();
}

class _ParentTeacherChatScreenState
    extends ConsumerState<ParentTeacherChatScreen> {
  final _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.sampleMessages != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(chatMessagesProvider.notifier).setMessages(widget.sampleMessages!);
      });
    }
  }

  void _send() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    ref.read(chatMessagesProvider.notifier).addMessage(DirectChatMessageModel(
          sender: 'ولی هنرجو',
          text: text,
          isMe: true,
          timestamp: DateTime.now(),
        ));

    widget.onSendMessage?.call(text);
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatMessagesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.teacherName,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            Text('پرونده آموزشی ${widget.studentName}',
                style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final msg = messages[index];

                return Align(
                  alignment:
                      msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75),
                    decoration: BoxDecoration(
                      color: msg.isMe ? AcadoraTheme.primary : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: msg.isMe
                          ? null
                          : Border.all(color: Colors.grey[300]!),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withAlpha(6),
                            blurRadius: 4,
                            offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: TextStyle(
                            fontSize: 13,
                            color: msg.isMe ? Colors.white : Colors.black87,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            JalaliUtils.toPersianDigits(
                                JalaliUtils.formatJalali(msg.timestamp)),
                            style: TextStyle(
                              fontSize: 9,
                              color: msg.isMe ? Colors.white70 : Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Input Row
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withAlpha(10),
                    blurRadius: 4,
                    offset: const Offset(0, -2)),
              ],
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file, color: Colors.grey),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('پیوست فایل تمرین انتخاب شد.')),
                    );
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: 'پیام خود را بنویسید...',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send, color: AcadoraTheme.primary),
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
