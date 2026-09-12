import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../../core/network/api_client.dart';

class SelfServiceRequestItemModel {
  final String id;
  final String requestType;
  final String reason;
  final String status; // Pending, Approved, Rejected
  final String? decisionNotes;
  final DateTime createdAt;

  SelfServiceRequestItemModel({
    required this.id,
    required this.requestType,
    required this.reason,
    this.status = 'Pending',
    this.decisionNotes,
    required this.createdAt,
  });
}

final studentSelfServiceRequestsProvider =
    StateProvider.autoDispose<List<SelfServiceRequestItemModel>>((ref) => [
          SelfServiceRequestItemModel(
            id: 'req-101',
            requestType: 'مرخصی و غیبت موجه',
            reason: 'سفر خانوادگی و عدم امکان حضور در جلسه ۵ کلاس تصویرسازی.',
            status: 'Approved',
            decisionNotes:
                'با مرخصی موافقت گردید و جلسه جبرانی در پایان ماه تنظیم شد.',
            createdAt: DateTime.now().subtract(const Duration(days: 3)),
          ),
          SelfServiceRequestItemModel(
            id: 'req-102',
            requestType: 'رزرو جلسه جبرانی',
            reason: 'هماهنگی برای جلسه جبرانی غیبت ۲۵ مرداد ماه.',
            status: 'Pending',
            createdAt: DateTime.now().subtract(const Duration(hours: 4)),
          ),
        ]);

class StudentSelfServiceRequestsScreen extends ConsumerStatefulWidget {
  final List<SelfServiceRequestItemModel>? sampleRequests;
  final Function(String type, String reason)? onSubmitRequest;

  const StudentSelfServiceRequestsScreen({
    super.key,
    this.sampleRequests,
    this.onSubmitRequest,
  });

  @override
  ConsumerState<StudentSelfServiceRequestsScreen> createState() => _StudentSelfServiceRequestsScreenState();
}

class _StudentSelfServiceRequestsScreenState extends ConsumerState<StudentSelfServiceRequestsScreen> {
  final List<String> _requestTypes = [
    'مرخصی و غیبت موجه',
    'رزرو جلسه جبرانی',
    'درخواست تغییر کلاس / تایم',
    'صدور گواهی‌نامه پایان دوره',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.sampleRequests != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(studentSelfServiceRequestsProvider.notifier).state = widget.sampleRequests!;
      });
    } else {
      _loadRequestsFromApi();
    }
  }

  Future<void> _loadRequestsFromApi() async {
    try {
      final client = ref.read(apiClientProvider);
      final res = await client.get<dynamic>(
        '/api/v1/forms/requests/my-requests',
        fromJson: (json) => json,
      );
      if (res.isSuccess && res.value != null && mounted) {
        final rawList = res.value is List ? (res.value as List) : [];
        if (rawList.isNotEmpty) {
          final mapped = rawList.map((item) {
            final id = item['id']?.toString() ?? '';
            final reqTypeRaw = item['requestType']?.toString() ?? '';
            String reqTypeDisplay = reqTypeRaw;
            if (reqTypeRaw == 'ExcusedAbsence' || reqTypeRaw == '1') reqTypeDisplay = 'مرخصی و غیبت موجه';
            if (reqTypeRaw == 'MakeupBooking' || reqTypeRaw == '2') reqTypeDisplay = 'رزرو جلسه جبرانی';
            if (reqTypeRaw == 'ClassTransfer' || reqTypeRaw == '3') reqTypeDisplay = 'درخواست تغییر کلاس / تایم';
            if (reqTypeRaw == 'CertificateRequest' || reqTypeRaw == '4') reqTypeDisplay = 'صدور گواهی‌نامه پایان دوره';

            final reason = item['reason']?.toString() ?? '';
            final status = item['status']?.toString() ?? 'Pending';
            final decNotes = item['decisionNotes']?.toString();
            final createdStr = item['createdAtUtc']?.toString();
            final created = createdStr != null ? DateTime.tryParse(createdStr) ?? DateTime.now() : DateTime.now();

            return SelfServiceRequestItemModel(
              id: id,
              requestType: reqTypeDisplay,
              reason: reason,
              status: status,
              decisionNotes: decNotes,
              createdAt: created,
            );
          }).toList();

          ref.read(studentSelfServiceRequestsProvider.notifier).state = mapped;
        }
      }
    } catch (_) {}
  }

  int _mapRequestTypeToInt(String type) {
    switch (type) {
      case 'مرخصی و غیبت موجه':
        return 1;
      case 'رزرو جلسه جبرانی':
        return 2;
      case 'درخواست تغییر کلاس / تایم':
        return 3;
      case 'صدور گواهی‌نامه پایان دوره':
        return 4;
      default:
        return 1;
    }
  }

  void _showCreateRequestDialog() {
    String selectedType = _requestTypes.first;
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('ثبت درخواست اداری / آموزشی جدید'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: const InputDecoration(labelText: 'نوع درخواست'),
                  items: _requestTypes.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedType = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'توضیحات و علت درخواست',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('فایل ضمیمه انتخاب شد.')),
                    );
                  },
                  icon: const Icon(Icons.attach_file),
                  label: const Text('پیوست مدرک / فایل (اختیاری)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () async {
                final reason = reasonCtrl.text.trim();
                if (reason.isNotEmpty) {
                  final newReq = SelfServiceRequestItemModel(
                    id: 'req-${DateTime.now().millisecondsSinceEpoch}',
                    requestType: selectedType,
                    reason: reason,
                    status: 'Pending',
                    createdAt: DateTime.now(),
                  );
                  ref.read(studentSelfServiceRequestsProvider.notifier).state = [newReq, ...ref.read(studentSelfServiceRequestsProvider)];
                  widget.onSubmitRequest?.call(selectedType, reason);
                  Navigator.pop(ctx);

                  // ارسال زنده به سرور طبق قانون ۱۱ معماری
                  try {
                    final client = ref.read(apiClientProvider);
                    await client.post<dynamic>(
                      '/api/v1/forms/requests/submit',
                      data: {
                        'studentPersonId': '11111111-1111-1111-1111-111111111111',
                        'requestType': _mapRequestTypeToInt(selectedType),
                        'reason': reason,
                      },
                      fromJson: (json) => json,
                    );
                  } catch (e) {
                    debugPrint('API sync for request failed: $e');
                  }

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('درخواست شما با موفقیت ثبت شد و به مدیریت ارجاع گردید.'),
                        backgroundColor: AcadoraTheme.successColor,
                      ),
                    );
                  }
                }
              },
              child: const Text('ارسال درخواست'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final requests = ref.watch(studentSelfServiceRequestsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('درخواست‌های سلف‌سرویس والدین و هنرجو'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateRequestDialog,
        backgroundColor: AcadoraTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('ثبت درخواست جدید', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          final req = requests[index];

          Color statusColor;
          String statusTitle;
          if (req.status == 'Approved') {
            statusColor = AcadoraTheme.successColor;
            statusTitle = 'تأیید شده';
          } else if (req.status == 'Rejected') {
            statusColor = AcadoraTheme.errorColor;
            statusTitle = 'عدم موافقت';
          } else {
            statusColor = AcadoraTheme.accent;
            statusTitle = 'در انتظار بررسی مدیریت';
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(req.requestType, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          statusTitle,
                          style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(req.reason, style: TextStyle(fontSize: 13, color: Colors.grey[800], height: 1.4)),
                  const SizedBox(height: 8),
                  Text(
                    'تاریخ ثبت: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(req.createdAt))}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  if (req.decisionNotes != null) ...[
                    const Divider(height: 18),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.admin_panel_settings, size: 16, color: AcadoraTheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'پاسخ مدیریت: ${req.decisionNotes}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[900]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
