import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final smartScheduleRepositoryProvider = Provider<SmartScheduleRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return SmartScheduleRepository(apiClient);
});

class SuggestedScheduleSlotModel {
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final DateTime? nextOccurrenceStartUtc;
  final DateTime? nextOccurrenceEndUtc;
  final bool conflictFree;
  final double score;

  SuggestedScheduleSlotModel({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.nextOccurrenceStartUtc,
    this.nextOccurrenceEndUtc,
    required this.conflictFree,
    required this.score,
  });

  factory SuggestedScheduleSlotModel.fromJson(Map<String, dynamic> json) {
    return SuggestedScheduleSlotModel(
      dayOfWeek: json['dayOfWeek']?.toString() ?? '',
      startTime: json['startTime']?.toString() ?? '',
      endTime: json['endTime']?.toString() ?? '',
      nextOccurrenceStartUtc: DateTime.tryParse(json['nextOccurrenceStartUtc']?.toString() ?? ''),
      nextOccurrenceEndUtc: DateTime.tryParse(json['nextOccurrenceEndUtc']?.toString() ?? ''),
      conflictFree: json['conflictFree'] == true,
      score: (json['score'] is num) ? (json['score'] as num).toDouble() : 0.0,
    );
  }
}

class ScheduleSuggestionResultModel {
  final String teacherPersonId;
  final String? roomId;
  final List<SuggestedScheduleSlotModel> suggestedSlots;
  final String message;

  ScheduleSuggestionResultModel({
    required this.teacherPersonId,
    this.roomId,
    required this.suggestedSlots,
    required this.message,
  });

  factory ScheduleSuggestionResultModel.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['suggestedSlots'] as List<dynamic>? ?? [];
    return ScheduleSuggestionResultModel(
      teacherPersonId: json['teacherPersonId']?.toString() ?? '',
      roomId: json['roomId']?.toString(),
      suggestedSlots: rawSlots.map((e) => SuggestedScheduleSlotModel.fromJson(e as Map<String, dynamic>)).toList(),
      message: json['message']?.toString() ?? '',
    );
  }
}

class SmartScheduleRepository {
  final ApiClient _apiClient;

  SmartScheduleRepository(this._apiClient);

  Future<Result<ScheduleSuggestionResultModel>> suggestSlots({
    required String teacherPersonId,
    required String branchId,
    String? roomId,
    required int desiredDurationMinutes,
    int? maxResults,
  }) async {
    return await _apiClient.post<ScheduleSuggestionResultModel>(
      ApiEndpoints.suggestScheduleSlots,
      data: {
        'teacherPersonId': teacherPersonId,
        'roomId': roomId,
        'branchId': branchId,
        'desiredDurationMinutes': desiredDurationMinutes,
        'maxResults': maxResults,
      },
      fromJson: (json) => ScheduleSuggestionResultModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
