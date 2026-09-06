import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/theme.dart';
import '../../auth/application/auth_controller.dart';
import '../data/requests_repository.dart';

final requestsApprovalSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

final requestsApprovalStatusFilterProvider =
    StateProvider.autoDispose<RequestStatus?>((ref) => RequestStatus.pending);

class RequestsApprovalCenterScreen extends ConsumerStatefulWidget {
  final String? filterTeacherId;
  final String? filterTeacherName;

  const RequestsApprovalCenterScreen({
    super.key,
    this.filterTeacherId,
    this.filterTeacherName,
  });

  @override
  ConsumerState<RequestsApprovalCenterScreen> createState() =>
      _RequestsApprovalCenterScreenState();
}

class _RequestsApprovalCenterScreenState
    extends ConsumerState<RequestsApprovalCenterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final RequestsRepository _requestsRepo = RequestsRepository.instance;



  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

  }

  @override
  void dispose() {
    _tabController.dispose();

    super.dispose();
  }



  String _getReviewerName() {
    final session = ref.read(authControllerProvider).session;
    if (session != null) {
      final role = session.user.role;
      final rolePersian = switch (role) {
        'manager' => 'مدیریت آموزشگاه',
        'teacher' => 'مدرس دوره',
        'staff' => 'پذیرش و منشی',
        _ => 'مسئول آموزش',
      };
      return '${session.user.fullName} ($rolePersian)';
    }
    return widget.filterTeacherName != null
        ? '${widget.filterTeacherName} (مدرس)'
        : 'مسئول پذیرش و آموزش';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final searchQuery = ref.watch(requestsApprovalSearchProvider);
    final statusFilter = ref.watch(requestsApprovalStatusFilterProvider);
    final isTeacherContext = widget.filterTeacherName != null;

    final allLeaves = _requestsRepo.leaveRequests.where((r) {
      if (widget.filterTeacherName != null &&
          !r.teacherName.contains(widget.filterTeacherName!)) {
        return false;
      }
      if (statusFilter != null && r.status != statusFilter) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return r.studentName.toLowerCase().contains(q) ||
            r.parentName.toLowerCase().contains(q) ||
            r.courseTitle.toLowerCase().contains(q) ||
            r.reasonCategory.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final allMakeups = _requestsRepo.makeupBookings.where((b) {
      if (widget.filterTeacherName != null &&
          !b.targetTeacherName.contains(widget.filterTeacherName!)) {
        return false;
      }
      if (statusFilter != null && b.status != statusFilter) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return b.studentName.toLowerCase().contains(q) ||
            b.parentName.toLowerCase().contains(q) ||
            b.targetCourseTitle.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final pendingLeavesCount = _requestsRepo.leaveRequests
        .where((r) =>
            r.status == RequestStatus.pending &&
            (widget.filterTeacherName == null ||
                r.teacherName.contains(widget.filterTeacherName!)))
        .length;

    final pendingMakeupsCount = _requestsRepo.makeupBookings
        .where((b) =>
            b.status == RequestStatus.pending &&
            (widget.filterTeacherName == null ||
                b.targetTeacherName.contains(widget.filterTeacherName!)))
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(isTeacherContext
            ? 'کارتابل درخواست‌های کلاس‌های ${widget.filterTeacherName}'
            : 'کارتابل مدیریت و تایید درخواست‌های اولیا'),
        elevation: 1,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0D9488),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.event_busy_outlined, size: 18),
                  const SizedBox(width: 6),
                  const Text('مرخصی‌ها'),
                  if (pendingLeavesCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade700,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        JalaliUtils.toPersianDigits(
                            pendingLeavesCount.toString()),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cached_outlined, size: 18),
                  const SizedBox(width: 6),
                  const Text('رزروهای جبرانی'),
                  if (pendingMakeupsCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade700,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        JalaliUtils.toPersianDigits(
                            pendingMakeupsCount.toString()),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // نوار جستجو و فیلتر وضعیت
          _buildFilterBar(theme),

          // لیست درخواست‌ها
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildLeavesList(allLeaves, theme),
                _buildMakeupsList(allMakeups, theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- نوار فیلتر و جستجو ---
  Widget _buildFilterBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        children: [
          // فیلد جستجو
          TextField(
            onChanged: (v) => ref.read(requestsApprovalSearchProvider.notifier).state = v.trim(),
            decoration: InputDecoration(
              hintText: 'جستجوی نام هنرجو، ولی، دوره یا علت...',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            ),
          ),
          const SizedBox(height: 8),

          // دکمه‌های فیلتر وضعیت
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatusChip('همه وضعیت‌ها', null),
                const SizedBox(width: 6),
                _buildStatusChip(
                    'در انتظار بررسی (معوق)', RequestStatus.pending),
                const SizedBox(width: 6),
                _buildStatusChip('تایید شده', RequestStatus.approved),
                const SizedBox(width: 6),
                _buildStatusChip('رد شده', RequestStatus.rejected),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, RequestStatus? status) {
    final statusFilter = ref.watch(requestsApprovalStatusFilterProvider);
    final isSelected = statusFilter == status;
    return ChoiceChip(
      label: Text(label,
          style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) ref.read(requestsApprovalStatusFilterProvider.notifier).state = status;
      },
      selectedColor: const Color(0xFF0D9488).withOpacity(0.15),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF0F766E) : Colors.black87,
      ),
    );
  }

  // --- تب ۱: لیست درخواست‌های مرخصی ---
  Widget _buildLeavesList(List<LeaveRequestModel> leaves, ThemeData theme) {
    if (leaves.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'هیچ درخواست مرخصی با فیلتر انتخابی یافت نشد',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: leaves.length,
      itemBuilder: (context, index) {
        final req = leaves[index];
        final isPending = req.status == RequestStatus.pending;

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: req.status.color.withOpacity(0.35), width: 1.2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Student Name & Status
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFF0D9488).withOpacity(0.1),
                      child: const Icon(Icons.person,
                          color: Color(0xFF0D9488), size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.studentName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            'ولی: ${req.parentName} (${req.parentPhone})',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: req.status.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(req.status.icon,
                              size: 14, color: req.status.color),
                          const SizedBox(width: 4),
                          Text(
                            req.status.titlePersian,
                            style: TextStyle(
                              color: req.status.color,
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

                // Details
                Row(
                  children: [
                    Icon(Icons.school_outlined,
                        size: 15, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${req.courseTitle} (${req.teacherName})',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                Row(
                  children: [
                    Icon(Icons.event, size: 15, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'جلسه ${JalaliUtils.toPersianDigits(req.sessionNumber.toString())} • تاریخ: ${req.sessionDateJalali} (${req.sessionTime})',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade800),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                Row(
                  children: [
                    Icon(Icons.label_outline,
                        size: 15, color: Colors.amber.shade800),
                    const SizedBox(width: 6),
                    Text(
                      'علت غیبت: ${req.reasonCategory}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber.shade900),
                    ),
                  ],
                ),

                if (req.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      'توضیحات اولیا: ${req.description}',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade800,
                          height: 1.4),
                    ),
                  ),
                ],

                if (req.attachmentName != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.attach_file,
                          size: 14, color: Colors.blue),
                      const SizedBox(width: 4),
                      Text(
                        'پیوست گواهی: ${req.attachmentName}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: Colors.blue,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],

                if (req.status == RequestStatus.approved &&
                    req.reviewerNotes != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      'تایید شده توسط: ${req.reviewerName ?? 'آموزش'} • ${req.reviewerNotes}',
                      style:
                          TextStyle(fontSize: 10, color: Colors.green.shade800),
                    ),
                  ),
                ],

                if (req.status == RequestStatus.rejected &&
                    req.rejectionReason != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      'رد شده توسط: ${req.reviewerName ?? 'آموزش'} • علت: ${req.rejectionReason}',
                      style:
                          TextStyle(fontSize: 10, color: Colors.red.shade800),
                    ),
                  ),
                ],

                // Action Buttons for Approval / Rejection
                if (isPending) ...[
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _promptRejectLeave(req),
                        icon: const Icon(Icons.close,
                            size: 16, color: Colors.red),
                        label: const Text('رد درخواست',
                            style: TextStyle(color: Colors.red, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => _approveLeave(req),
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('موافقت و تایید مرخصی',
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
      },
    );
  }

  // --- تب ۲: لیست رزروهای جلسات جبرانی ---
  Widget _buildMakeupsList(List<MakeupBookingModel> makeups, ThemeData theme) {
    if (makeups.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cached_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'هیچ رزرو جلسه جبرانی با فیلتر انتخابی یافت نشد',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: makeups.length,
      itemBuilder: (context, index) {
        final booking = makeups[index];
        final isPending = booking.status == RequestStatus.pending;

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: booking.status.color.withOpacity(0.35), width: 1.2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFF0D9488).withOpacity(0.1),
                      child: const Icon(Icons.person,
                          color: Color(0xFF0D9488), size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            booking.studentName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            'ولی: ${booking.parentName} (${booking.parentPhone})',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: booking.status.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(booking.status.icon,
                              size: 14, color: booking.status.color),
                          const SizedBox(width: 4),
                          Text(
                            booking.status.titlePersian,
                            style: TextStyle(
                              color: booking.status.color,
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

                // Target Makeup Details
                Row(
                  children: [
                    const Icon(Icons.event_available,
                        size: 15, color: Color(0xFF0D9488)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'سانس انتخابی: ${booking.targetCourseTitle}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                Row(
                  children: [
                    Icon(Icons.calendar_today,
                        size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'تاریخ و زمان: ${booking.targetDateJalali} (${booking.targetTime})',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade800),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                Row(
                  children: [
                    Icon(Icons.room, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'مکان و مدرس: ${booking.targetRoomName} • ${booking.targetTeacherName}',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                Row(
                  children: [
                    Icon(Icons.history, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Text(
                      'مربوط به غیبت جلسه: ${booking.sourceMissedDateJalali} (${booking.sourceCourseTitle})',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                ),

                if (booking.notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      'یادداشت: ${booking.notes}',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade800),
                    ),
                  ),
                ],

                if (booking.status == RequestStatus.approved) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      'تایید شده توسط: ${booking.reviewerName ?? 'آموزش'} (هنرجو در لیست حضور و غیاب کلاس ثبت شد)',
                      style:
                          TextStyle(fontSize: 10, color: Colors.green.shade800),
                    ),
                  ),
                ],

                if (booking.status == RequestStatus.rejected &&
                    booking.rejectionReason != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      'علت عدم تایید: ${booking.rejectionReason}',
                      style:
                          TextStyle(fontSize: 10, color: Colors.red.shade800),
                    ),
                  ),
                ],

                // Action Buttons for Approval / Rejection
                if (isPending) ...[
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _promptRejectMakeup(booking),
                        icon: const Icon(Icons.close,
                            size: 16, color: Colors.red),
                        label: const Text('رد سانس',
                            style: TextStyle(color: Colors.red, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => _approveMakeup(booking),
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('تایید و ثبت در لیست کلاس',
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
      },
    );
  }

  // --- متدهای تایید و رد ---
  Future<void> _approveLeave(LeaveRequestModel req) async {
    final reviewer = _getReviewerName();
    await _requestsRepo.approveLeaveRequest(
      req.id,
      reviewerName: reviewer,
      reviewerNotes:
          'با مرخصی موافقت شد و ۱ جلسه اعتبار جبرانی برای هنرجو منظور گردید.',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('درخواست مرخصی ${req.studentName} با موفقیت تایید گردید.'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    }
  }

  void _promptRejectLeave(LeaveRequestModel req) {
    final reasonCtrl =
        TextEditingController(text: 'عدم هماهنگی به موقع پیش از شروع جلسه');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رد درخواست مرخصی ${req.studentName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('لطفاً دلیل عدم موافقت با مرخصی را وارد نمایید:'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'علت رد درخواست',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              final reviewer = _getReviewerName();
              await _requestsRepo.rejectLeaveRequest(
                req.id,
                reviewerName: reviewer,
                reason: reasonCtrl.text.trim(),
              );
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text(
                          'درخواست مرخصی رد شد و به اولیا اطلاع داده شد.')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید رد درخواست'),
          ),
        ],
      ),
    );
  }

  Future<void> _approveMakeup(MakeupBookingModel booking) async {
    final reviewer = _getReviewerName();
    await _requestsRepo.approveMakeupBooking(
      booking.id,
      reviewerName: reviewer,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'رزرو سانس جبرانی برای ${booking.studentName} تایید و به لیست کلاس اضافه شد.'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    }
  }

  void _promptRejectMakeup(MakeupBookingModel booking) {
    final reasonCtrl =
        TextEditingController(text: 'تکمیل ظرفیت اتاق در سانس انتخابی');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رد رزرو سانس جبرانی ${booking.studentName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('لطفاً دلیل عدم تایید سانس جبرانی را وارد نمایید:'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'علت رد سانس',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              final reviewer = _getReviewerName();
              await _requestsRepo.rejectMakeupBooking(
                booking.id,
                reviewerName: reviewer,
                reason: reasonCtrl.text.trim(),
              );
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('رزرو سانس جبرانی رد شد.')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید رد سانس'),
          ),
        ],
      ),
    );
  }
}
