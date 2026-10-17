import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';
import '../data/requests_repository.dart';

// ─── Providers ────────────────────────────────────────────────────────────────

final teacherLeaveApprovalSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

final teacherLeaveApprovalStatusFilterProvider =
    StateProvider.autoDispose<RequestStatus?>((ref) => RequestStatus.pending);

final teacherLeaveApprovalLoadingProvider =
    StateProvider.autoDispose<bool>((ref) => false);

final allTeacherLeaveRequestsProvider =
    FutureProvider.autoDispose<List<LeaveRequestModel>>((ref) async {
  final authState = ref.watch(authControllerProvider);
  if (!authState.isAuthenticated) return const <LeaveRequestModel>[];
  ref.watch(requestsRepositoryProvider);
  final result =
      await RequestsRepository.instance.fetchAllTeacherLeaveRequests();
  if (result.isFailure) throw result.error;
  return result.value;
});

// ─── Screen ───────────────────────────────────────────────────────────────────

class TeacherLeaveApprovalScreen extends ConsumerStatefulWidget {
  const TeacherLeaveApprovalScreen({super.key});

  @override
  ConsumerState<TeacherLeaveApprovalScreen> createState() =>
      _TeacherLeaveApprovalScreenState();
}

class _TeacherLeaveApprovalScreenState
    extends ConsumerState<TeacherLeaveApprovalScreen> {
  // ─── Helpers ────────────────────────────────────────────────────────────────

  String _getReviewerPersonId() {
    final session = ref.read(authControllerProvider).session;
    return session?.user.personId ?? '';
  }

  // ─── Filter ─────────────────────────────────────────────────────────────────

  List<LeaveRequestModel> _filterLeaves(
    List<LeaveRequestModel> source,
    RequestStatus? statusFilter,
    String searchQuery,
  ) {
    return source.where((r) {
      if (statusFilter != null && r.status != statusFilter) return false;
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return r.teacherName.toLowerCase().contains(q) ||
            r.courseTitle.toLowerCase().contains(q) ||
            r.reasonCategory.toLowerCase().contains(q) ||
            r.sessionDateJalali.contains(q);
      }
      return true;
    }).toList();
  }

  // ─── Approve ────────────────────────────────────────────────────────────────

  Future<void> _approveLeave(LeaveRequestModel leave) async {
    ref.read(teacherLeaveApprovalLoadingProvider.notifier).state = true;
    try {
      final result = await RequestsRepository.instance
          .reviewTeacherLeaveRequest(
        leave.id,
        approved: true,
        reviewerPersonId: _getReviewerPersonId(),
        notes: 'مرخصی استاد تائید گردید.',
      );
      if (!mounted) return;
      if (result.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'مرخصی ${leave.teacherName.isNotEmpty ? leave.teacherName : "استاد"} با موفقیت تائید شد.'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
        ref.invalidate(allTeacherLeaveRequestsProvider);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error.message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطا در تائید مرخصی: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        ref.read(teacherLeaveApprovalLoadingProvider.notifier).state = false;
      }
    }
  }

  // ─── Reject Dialog ──────────────────────────────────────────────────────────

  void _promptRejectLeave(LeaveRequestModel leave) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.cancel_outlined, color: Colors.red, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'رد مرخصی ${leave.teacherName.isNotEmpty ? leave.teacherName : "استاد"}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'کلاس: ${leave.courseTitle}  —  تاریخ: ${leave.sessionDateJalali}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 14),
            const Text('لطفاً دلیل رد درخواست را وارد کنید:',
                style: TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'مثلاً: عدم ارائه مدرک کافی...',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                      content: Text('وارد کردن دلیل رد اجباری است')),
                );
                return;
              }
              Navigator.pop(ctx);
              ref.read(teacherLeaveApprovalLoadingProvider.notifier).state =
                  true;
              try {
                final result = await RequestsRepository.instance
                    .reviewTeacherLeaveRequest(
                  leave.id,
                  approved: false,
                  reviewerPersonId: _getReviewerPersonId(),
                  notes: reason,
                );
                if (!mounted) return;
                if (result.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'درخواست مرخصی استاد رد شد و اطلاع‌رسانی گردید.'),
                    ),
                  );
                  ref.invalidate(allTeacherLeaveRequestsProvider);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(result.error.message),
                        backgroundColor: Colors.red),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text('خطا در رد مرخصی: $e'),
                      backgroundColor: Colors.red),
                );
              } finally {
                if (mounted) {
                  ref
                      .read(teacherLeaveApprovalLoadingProvider.notifier)
                      .state = false;
                }
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تائید رد درخواست'),
          ),
        ],
      ),
    );
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final searchQuery = ref.watch(teacherLeaveApprovalSearchProvider);
    final statusFilter = ref.watch(teacherLeaveApprovalStatusFilterProvider);
    final leavesAsync = ref.watch(allTeacherLeaveRequestsProvider);
    final isLoading = ref.watch(teacherLeaveApprovalLoadingProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('بررسی مرخصی اساتید'),
        elevation: 0,
        actions: [
          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white)),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بارگذاری مجدد',
            onPressed: () => ref.invalidate(allTeacherLeaveRequestsProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          // ─── Filter Bar ──────────────────────────────────────────────────────
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border:
                  Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              children: [
                // جستجو
                TextField(
                  onChanged: (v) => ref
                      .read(teacherLeaveApprovalSearchProvider.notifier)
                      .state = v.trim(),
                  decoration: InputDecoration(
                    hintText: 'جستجوی نام استاد، کلاس یا دلیل مرخصی...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 8, horizontal: 12),
                  ),
                ),
                const SizedBox(height: 10),

                // فیلتر وضعیت
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildStatusChip('همه', null),
                      const SizedBox(width: 6),
                      _buildStatusChip(
                          'در انتظار بررسی', RequestStatus.pending),
                      const SizedBox(width: 6),
                      _buildStatusChip('تائید شده', RequestStatus.approved),
                      const SizedBox(width: 6),
                      _buildStatusChip('رد شده', RequestStatus.rejected),
                      const SizedBox(width: 6),
                      _buildStatusChip('لغو شده', RequestStatus.cancelled),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ─── List ────────────────────────────────────────────────────────────
          Expanded(
            child: leavesAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (error, _) => _buildErrorState(error),
              data: (leaves) {
                final filtered =
                    _filterLeaves(leaves, statusFilter, searchQuery);
                if (filtered.isEmpty) {
                  return _buildEmptyState(searchQuery, statusFilter);
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(allTeacherLeaveRequestsProvider);
                    await ref
                        .read(allTeacherLeaveRequestsProvider.future)
                        .catchError(
                            (_) => const <LeaveRequestModel>[]);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        _buildLeaveCard(filtered[index]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── Status Chip ────────────────────────────────────────────────────────────

  Widget _buildStatusChip(String label, RequestStatus? status) {
    final statusFilter = ref.watch(teacherLeaveApprovalStatusFilterProvider);
    final isSelected = statusFilter == status;
    return ChoiceChip(
      label: Text(label,
          style: TextStyle(
              fontSize: 11,
              fontWeight:
                  isSelected ? FontWeight.bold : FontWeight.normal)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          ref
              .read(teacherLeaveApprovalStatusFilterProvider.notifier)
              .state = status;
        }
      },
      selectedColor: const Color(0xFF0D9488).withOpacity(0.15),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF0F766E) : Colors.black87,
      ),
    );
  }

  // ─── Card ───────────────────────────────────────────────────────────────────

  Widget _buildLeaveCard(LeaveRequestModel leave) {
    final isPending = leave.status == RequestStatus.pending;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: leave.status.color.withOpacity(0.35), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Header ───────────────────────────────────────────────────────
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor:
                      const Color(0xFF0D9488).withOpacity(0.12),
                  child: const Icon(Icons.school,
                      color: Color(0xFF0D9488), size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        leave.teacherName.isNotEmpty
                            ? leave.teacherName
                            : 'استاد',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        leave.courseTitle,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: leave.status.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(leave.status.icon,
                          size: 13, color: leave.status.color),
                      const SizedBox(width: 4),
                      Text(
                        leave.status.titlePersian,
                        style: TextStyle(
                          color: leave.status.color,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 20),

            // ─── جزئیات ───────────────────────────────────────────────────────
            Row(
              children: [
                Icon(Icons.event, size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  'تاریخ: ${leave.sessionDateJalali}',
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade800),
                ),
                if (leave.sessionTime.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.access_time,
                      size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(leave.sessionTime,
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade700)),
                ],
              ],
            ),
            const SizedBox(height: 6),

            Row(
              children: [
                Icon(Icons.tag, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text(
                  'جلسه ${JalaliUtils.toPersianDigits(leave.sessionNumber.toString())}',
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
            const SizedBox(height: 6),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.label_outline,
                    size: 15, color: Colors.amber.shade800),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'دلیل: ${leave.reasonCategory}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber.shade900),
                  ),
                ),
              ],
            ),

            if (leave.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  'توضیحات: ${leave.description}',
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade800,
                      height: 1.5),
                ),
              ),
            ],

            if (leave.attachmentName != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.attach_file,
                      size: 14, color: Colors.blue),
                  const SizedBox(width: 4),
                  Text(
                    'پیوست: ${leave.attachmentName}',
                    style: const TextStyle(
                        fontSize: 11,
                        color: Colors.blue,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],

            if (leave.status == RequestStatus.approved) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle,
                        size: 15, color: Colors.green.shade700),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'تائید شده توسط: ${leave.reviewerName ?? "مسئول"}${leave.reviewerNotes != null ? "  —  ${leave.reviewerNotes}" : ""}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.green.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (leave.status == RequestStatus.rejected &&
                leave.rejectionReason != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.cancel,
                        size: 15, color: Colors.red.shade700),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'رد شده توسط: ${leave.reviewerName ?? "مسئول"}  —  علت: ${leave.rejectionReason}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.red.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ─── دکمه‌های اقدام (فقط pending) ───────────────────────────────
            if (isPending) ...[
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _promptRejectLeave(leave),
                    icon: const Icon(Icons.close,
                        size: 16, color: Colors.red),
                    label: const Text('رد درخواست',
                        style: TextStyle(
                            color: Colors.red, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _approveLeave(leave),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('تائید مرخصی',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ─── Empty / Error States ────────────────────────────────────────────────────

  Widget _buildEmptyState(String searchQuery, RequestStatus? statusFilter) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_outlined,
                size: 72, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              searchQuery.isNotEmpty || statusFilter != null
                  ? 'مرخصی استادی با این مشخصات یافت نشد.'
                  : 'هیچ درخواست مرخصی استادی وجود ندارد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 60, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              error is AppError
                  ? error.message
                  : 'خطا در دریافت مرخصی‌های اساتید',
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () =>
                ref.invalidate(allTeacherLeaveRequestsProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('تلاش دوباره'),
          ),
        ],
      ),
    );
  }
}
