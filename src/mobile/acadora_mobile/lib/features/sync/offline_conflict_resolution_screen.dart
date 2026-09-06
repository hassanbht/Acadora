import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';

class SyncConflictItemModel {
  final String id;
  final String entityType;
  final String fieldName;
  final String serverValue;
  final String deviceValue;
  final String conflictReason;
  bool isResolved;

  SyncConflictItemModel({
    required this.id,
    required this.entityType,
    required this.fieldName,
    required this.serverValue,
    required this.deviceValue,
    required this.conflictReason,
    this.isResolved = false,
  });
}

final offlineResolvedConflictIdsProvider =
    StateProvider.autoDispose<Set<String>>((ref) => {});

class OfflineConflictResolutionScreen extends ConsumerStatefulWidget {
  final List<SyncConflictItemModel>? sampleConflicts;
  final Function(String conflictId, String chosenResolution)? onResolve;

  const OfflineConflictResolutionScreen({
    super.key,
    this.sampleConflicts,
    this.onResolve,
  });

  @override
  ConsumerState<OfflineConflictResolutionScreen> createState() =>
      _OfflineConflictResolutionScreenState();
}

class _OfflineConflictResolutionScreenState
    extends ConsumerState<OfflineConflictResolutionScreen> {
  late List<SyncConflictItemModel> _conflicts;

  @override
  void initState() {
    super.initState();
    _conflicts = widget.sampleConflicts ??
        [
          SyncConflictItemModel(
            id: 'conf-101',
            entityType: 'حضور و غیاب جلسه (SessionAttendance)',
            fieldName: 'وضعیت حضور هنرجو کیان رضایی',
            serverValue: 'غایب (ثبت‌شده توسط پذیرش شعبه)',
            deviceValue: 'حاضر با تاخیر (ثبت‌شده توسط تبلت استاد در اتاق)',
            conflictReason:
                'ویرایش همزمان آفلاین در دو دستگاه مختلف قبل از سینک با سرور',
          ),
        ];
  }

  void _resolve(SyncConflictItemModel conflict, String resolution) {
    conflict.isResolved = true;
    final current = ref.read(offlineResolvedConflictIdsProvider);
    ref.read(offlineResolvedConflictIdsProvider.notifier).state = {...current, conflict.id};
    widget.onResolve?.call(conflict.id, resolution);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text('تعارض با انتخاب «$resolution» با موفقیت حل و همگام گردید.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedIds = ref.watch(offlineResolvedConflictIdsProvider);
    final pendingConflicts = _conflicts.where((c) => !c.isResolved && !resolvedIds.contains(c.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مرکز حل تعارضات همگام‌سازی آفلاین'),
      ),
      body: pendingConflicts.isEmpty
          ? const Center(
              child: Text(
                  'هیچ تعارض همگام‌سازی در صف وجود ندارد. دیتابیس Drift کاملاً سینک است ✅'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: pendingConflicts.length,
              itemBuilder: (context, index) {
                final item = pendingConflicts[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(
                        color: AcadoraTheme.accent, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.sync_problem,
                                color: AcadoraTheme.accent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(item.entityType,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(item.fieldName,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AcadoraTheme.primaryDark)),
                        const SizedBox(height: 4),
                        Text('علت تعارض: ${item.conflictReason}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                        const Divider(height: 20),

                        // Side by Side Comparison
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withAlpha(15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: Colors.blue.withAlpha(50)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('نسخه سرور مرکزی:',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                            color: Colors.blue)),
                                    const SizedBox(height: 6),
                                    Text(item.serverValue,
                                        style: const TextStyle(fontSize: 11)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      AcadoraTheme.successColor.withAlpha(15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: AcadoraTheme.successColor
                                          .withAlpha(50)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('نسخه محلی تبلت (Drift):',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                            color: AcadoraTheme.successColor)),
                                    const SizedBox(height: 6),
                                    Text(item.deviceValue,
                                        style: const TextStyle(fontSize: 11)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    _resolve(item, 'UseServerValue'),
                                child: const Text('اعمال نسخه سرور'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () =>
                                    _resolve(item, 'UseDeviceValue'),
                                child: const Text('اعمال نسخه تبلت'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
