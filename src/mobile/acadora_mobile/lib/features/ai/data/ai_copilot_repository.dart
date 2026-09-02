import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final aiCopilotRepositoryProvider = Provider<AiCopilotRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AiCopilotRepository(apiClient);
});

/// پاسخ واقعی دستیار هوشمند مدیریت — از /api/v1/ai/management-copilot/query
class CopilotQueryResultModel {
  final String query;
  final String category; // Finance | Retention | Academic | General
  final String response;
  final DateTime generatedAtUtc;

  CopilotQueryResultModel({
    required this.query,
    required this.category,
    required this.response,
    required this.generatedAtUtc,
  });

  factory CopilotQueryResultModel.fromJson(Map<String, dynamic> json) {
    return CopilotQueryResultModel(
      query: json['query']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      response: json['response']?.toString() ?? '',
      generatedAtUtc: DateTime.tryParse(json['generatedAtUtc']?.toString() ?? '') ?? DateTime.now().toUtc(),
    );
  }
}

class AiCopilotRepository {
  final ApiClient _apiClient;

  AiCopilotRepository(this._apiClient);

  Future<Result<CopilotQueryResultModel>> query(String query) async {
    return await _apiClient.post<CopilotQueryResultModel>(
      ApiEndpoints.aiCopilotQuery,
      data: {'query': query},
      fromJson: (json) => CopilotQueryResultModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
