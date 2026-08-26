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

  MessagingRepository(this._apiClient);

  Future<Result<List<ChatMessageModel>>> getConversationMessages(String conversationId) async {
    return Result.success([
      ChatMessageModel(
        messageId: 'msg-1',
        senderName: 'استاد علیرضا کاظمی',
        isMe: false,
        content: 'سلام و درود، تکالیف جلسه قبل آوا خانم بسیار دقیق و با رعایت اصول پرسپکتیو انجام شده بود.',
        timestampJalali: 'دیروز ۱۶:۳۰',
      ),
      ChatMessageModel(
        messageId: 'msg-2',
        senderName: 'شما (والد)',
        isMe: true,
        content: 'سلام استاد، سپاس از زحمات شما. آیا برای جلسه آینده به ابزار خاصی نیاز هست؟',
        timestampJalali: 'دیروز ۱۷:۱۰',
      ),
      ChatMessageModel(
        messageId: 'msg-3',
        senderName: 'استاد علیرضا کاظمی',
        isMe: false,
        content: 'خیر، همون قلم نوری و نرم‌افزار فتوشاپ کفایت می‌کنه.',
        timestampJalali: 'دیروز ۱۷:۱۵',
      ),
    ]);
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

    return Result.success(
      ChatMessageModel(
        messageId: 'msg-${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'شما (والد)',
        isMe: true,
        content: sanitized,
        timestampJalali: 'الان',
        isDelayedForWorkingHours: isNightTime,
        warningMessage: warning,
      ),
    );
  }
}
