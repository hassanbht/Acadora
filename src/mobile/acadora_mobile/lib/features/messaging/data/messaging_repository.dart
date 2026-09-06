import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final messagingRepositoryProvider = Provider<MessagingRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return MessagingRepository(apiClient);
});

class ChatMessageModel {
  final String messageId;
  final String senderName;
  final bool isMe;
  final String content;
  final String timestampJalali;
  final bool isDelayedForWorkingHours;
  final String? warningMessage;

  ChatMessageModel({
    required this.messageId,
    required this.senderName,
    required this.isMe,
    required this.content,
    required this.timestampJalali,
    this.isDelayedForWorkingHours = false,
    this.warningMessage,
  });
}

class MessagingRepository {
  final ApiClient _apiClient;
  final Map<String, List<ChatMessageModel>> _conversations = {};

  MessagingRepository(this._apiClient);

  Future<Result<List<ChatMessageModel>>> getConversationMessages(String conversationId) async {
    final list = _conversations[conversationId] ?? [];
    return Result.success(List.unmodifiable(list));
  }

  Future<Result<ChatMessageModel>> sendMessage(String recipientId, String content, bool isNightTime) async {
    var sanitized = content;
    String? warning;

    // Client-side quick filter
    final phoneRegex = RegExp(r'(?:0|\+98)?9\d{9}');
    if (phoneRegex.hasMatch(sanitized)) {
      sanitized = sanitized.replaceAll(phoneRegex, '[شماره تماس فیلتر شد]');
      warning = 'شماره تماس جهت حفظ حریم خصوصی فیلتر شد.';
    }

    if (isNightTime) {
      warning = (warning == null ? '' : '$warning ') + 'پیام در ساعات استراحت ثبت شد و ساعت ۸:۰۰ فردا ارسال خواهد شد.';
    }

    final newMsg = ChatMessageModel(
      messageId: 'msg-${DateTime.now().millisecondsSinceEpoch}',
      senderName: 'شما',
      isMe: true,
      content: sanitized,
      timestampJalali: 'الان',
      isDelayedForWorkingHours: isNightTime,
      warningMessage: warning,
    );

    _conversations.putIfAbsent(recipientId, () => []).add(newMsg);

    return Result.success(newMsg);
  }
}
