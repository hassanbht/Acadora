import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/messaging_repository.dart';
import '../../../core/result.dart';

class MessagingState {
  final bool isLoading;
  final String? errorMessage;
  final List<ChatMessageModel> messages;
  final bool isSimulatedNightTime;

  const MessagingState({
    this.isLoading = false,
    this.errorMessage,
    this.messages = const [],
    this.isSimulatedNightTime = false,
  });

  MessagingState copyWith({
    bool? isLoading,
    String? errorMessage,
    List<ChatMessageModel>? messages,
    bool? isSimulatedNightTime,
  }) {
    return MessagingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      messages: messages ?? this.messages,
      isSimulatedNightTime: isSimulatedNightTime ?? this.isSimulatedNightTime,
    );
  }
}

final messagingControllerProvider =
    StateNotifierProvider<MessagingController, MessagingState>((ref) {
  final repository = ref.watch(messagingRepositoryProvider);
  return MessagingController(repository);
});

class MessagingController extends StateNotifier<MessagingState> {
  final MessagingRepository _repository;

  MessagingController(this._repository) : super(const MessagingState()) {
    loadMessages();
  }

  Future<void> loadMessages() async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getConversationMessages('conv-1');
    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, messages: result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }

  void setSimulatedNightTime(bool isNight) {
    state = state.copyWith(isSimulatedNightTime: isNight);
  }

  Future<Result<ChatMessageModel>> sendMessage(String text) async {
    if (text.trim().isEmpty) {
      return Result.failure(AppError(code: 'empty_text', message: 'متن پیام نمی‌تواند خالی باشد'));
    }

    final result = await _repository.sendMessage(
      'teacher-1',
      text.trim(),
      state.isSimulatedNightTime,
    );

    if (result.isSuccess) {
      final updatedList = List<ChatMessageModel>.from(state.messages)..add(result.value);
      state = state.copyWith(messages: updatedList);
    }

    return result;
  }
}
