import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/ai_copilot_repository.dart';

class CopilotMessageModel {
  final String text;
  final bool isUser;
  final String? category;
  final DateTime timestamp;

  CopilotMessageModel({
    required this.text,
    required this.isUser,
    this.category,
    required this.timestamp,
  });
}

class CopilotState {
  final List<CopilotMessageModel> messages;
  final bool isLoading;
  final String? errorMessage;

  CopilotState({
    List<CopilotMessageModel>? messages,
    this.isLoading = false,
    this.errorMessage,
  }) : messages = messages ??
            [
              CopilotMessageModel(
                text:
                    'سلام! من کوپایلوت هوشمند مدیریت  هستم. می‌توانید سوالات تحلیلی، آماری و مدیریتی خود را درباره آموزشگاه بپرسید.',
                isUser: false,
                timestamp: DateTime.now(),
              ),
            ];

  CopilotState copyWith({
    List<CopilotMessageModel>? messages,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CopilotState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final aiCopilotControllerProvider =
    StateNotifierProvider<AiCopilotController, CopilotState>((ref) {
  final repository = ref.watch(aiCopilotRepositoryProvider);
  return AiCopilotController(repository);
});

class AiCopilotController extends StateNotifier<CopilotState> {
  final AiCopilotRepository _repository;

  AiCopilotController(this._repository) : super(CopilotState());

  Future<void> sendQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(
      messages: [
        ...state.messages,
        CopilotMessageModel(
            text: trimmed, isUser: true, timestamp: DateTime.now()),
      ],
      isLoading: true,
      clearError: true,
    );

    final result = await _repository.query(trimmed);

    if (result.isSuccess) {
      final data = result.value;
      state = state.copyWith(
        isLoading: false,
        messages: [
          ...state.messages,
          CopilotMessageModel(
            text: data.response,
            isUser: false,
            category: data.category,
            timestamp: data.generatedAtUtc,
          ),
        ],
      );
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }
}
