import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/theme.dart';
import '../../academic/data/academic_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../parent/application/parent_controller.dart';
import '../../parent/data/parent_repository.dart';
import '../data/requests_repository.dart';

class ParentRequestsScreen extends ConsumerStatefulWidget {
  const ParentRequestsScreen({super.key});

  @override
  ConsumerState<ParentRequestsScreen> createState() =>
      _ParentRequestsScreenState();
}

class _ParentRequestsScreenState extends ConsumerState<ParentRequestsScreen>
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



  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parentState = ref.watch(parentControllerProvider);
    final activeChild = parentState.activeChild;

    final leaveRequests = _requestsRepo.leaveRequests.where((r) {
      if (activeChild == null) return true;
      return r.studentId == activeChild.studentId;
    }).toList();

    final makeupBookings = _requestsRepo.makeupBookings.where((b) {
      if (activeChild == null) return true;
      return b.studentId == activeChild.studentId;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('پرتال درخواست‌های اولیا و رزرو جبرانی'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0D9488),
          tabs: const [
            Tab(
              icon: Icon(Icons.event_busy_outlined),
              text: 'درخواست‌های مرخصی',
            ),
            Tab(
              icon: Icon(Icons.cached_outlined),
              text: 'رزرو جلسات جبرانی',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // ۱. سربرگ انتخاب فرزند و وضعیت اعتبارات جبرانی
          _buildChildHeader(parentState, activeChild, theme),

          // ۲. محتوای برگه‌های تب
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildLeaveRequestsTab(leaveRequests, activeChild, theme),
                _buildMakeupBookingsTab(makeupBookings, activeChild, theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- سربرگ انتخاب فرزند ---
  Widget _buildChildHeader(
    ParentState parentState,
    ChildProfileModel? activeChild,
    ThemeData theme,
  ) {
    if (parentState.children.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          const Icon(Icons.face, size: 20, color: Color(0xFF0D9488)),
          const SizedBox(width: 8),
          const Text('فرزند:',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: parentState.selectedChildIndex,
              items: List.generate(
                parentState.children.length,
                (i) => DropdownMenuItem(
                  value: i,
                  child: Text(
                    parentState.children[i].fullName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
              onChanged: (newIdx) {
                if (newIdx != null) {
                  ref
                      .read(parentControllerProvider.notifier)
                      .selectChild(newIdx);
                }
              },
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF0D9488).withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: const Color(0xFF0D9488).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, size: 14, color: Color(0xFF0D9488)),
                const SizedBox(width: 4),
                Text(
                  'اعتبار جبرانی: ${JalaliUtils.toPersianDigits((activeChild?.makeupCreditsCount ?? 0).toString())} جلسه',
                  style: const TextStyle(
                    color: Color(0xFF0F766E),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- برگه ۱: درخواست‌های مرخصی و غیبت موجه ---
  Widget _buildLeaveRequestsTab(
    List<LeaveRequestModel> requests,
    ChildProfileModel? activeChild,
    ThemeData theme,
  ) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateOrEditLeaveDialog(activeChild: activeChild),
        icon: const Icon(Icons.add),
        label: const Text('ثبت درخواست مرخصی جدید'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: requests.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.event_available_outlined,
                      size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'هیچ درخواست مرخصی برای ${activeChild?.fullName ?? 'این هنرجو'} ثبت نشده است',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final req = requests[index];
                return _buildLeaveCard(req, theme);
              },
            ),
    );
  }

  Widget _buildLeaveCard(LeaveRequestModel req, ThemeData theme) {
    final isPending = req.status == RequestStatus.pending;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: req.status.color.withOpacity(0.3), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Course & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    req.courseTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: req.status.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(req.status.icon, size: 14, color: req.status.color),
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
            const SizedBox(height: 10),

            // Row 2: Date, Time & Session
            Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  'تاریخ جلسه: ${req.sessionDateJalali} (${req.sessionTime})',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                ),
                const Spacer(),
                Text(
                  'جلسه ${JalaliUtils.toPersianDigits(req.sessionNumber.toString())}',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Row 3: Reason & Teacher
            Row(
              children: [
                Icon(Icons.label_outline,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  'علت مرخصی: ${req.reasonCategory}',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  req.teacherName,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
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
                  req.description,
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey.shade800, height: 1.4),
                ),
              ),
            ],

            if (req.attachmentName != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.attach_file, size: 14, color: Colors.blue),
                  const SizedBox(width: 4),
                  Text(
                    'پیوست: ${req.attachmentName}',
                    style: const TextStyle(fontSize: 10, color: Colors.blue),
                  ),
                ],
              ),
            ],

            // Rejection reason alert
            if (req.status == RequestStatus.rejected &&
                req.rejectionReason != null) ...[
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
                    const Icon(Icons.info_outline, color: Colors.red, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'دلیل عدم موافقت: ${req.rejectionReason}',
                        style:
                            TextStyle(fontSize: 11, color: Colors.red.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Reviewer Notes if approved
            if (req.status == RequestStatus.approved &&
                req.reviewerNotes != null) ...[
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
                    const Icon(Icons.verified, color: Colors.green, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'پاسخ آموزشگاه: ${req.reviewerNotes}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.green.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Action Buttons: Edit & Cancel (ONLY when pending)
            if (isPending) ...[
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _confirmCancelLeave(req),
                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: const Text('لغو درخواست',
                        style: TextStyle(color: Colors.red, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () =>
                        _showCreateOrEditLeaveDialog(existingRequest: req),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('ویرایش درخواست',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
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

  // --- برگه ۲: رزرو جلسات جبرانی ---
  Widget _buildMakeupBookingsTab(
    List<MakeupBookingModel> bookings,
    ChildProfileModel? activeChild,
    ThemeData theme,
  ) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _showCreateOrEditMakeupDialog(activeChild: activeChild),
        icon: const Icon(Icons.add_task),
        label: const Text('رزرو سانس جبرانی جدید'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: bookings.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cached_outlined,
                      size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'هیچ رزرو جلسه جبرانی برای ${activeChild?.fullName ?? 'این هنرجو'} ثبت نشده است',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              itemCount: bookings.length,
              itemBuilder: (context, index) {
                final booking = bookings[index];
                return _buildMakeupCard(booking, theme);
              },
            ),
    );
  }

  Widget _buildMakeupCard(MakeupBookingModel booking, ThemeData theme) {
    final isPending = booking.status == RequestStatus.pending;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: booking.status.color.withOpacity(0.3), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Target Course & Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    booking.targetCourseTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
            const SizedBox(height: 10),

            // Row 2: Target Date & Time
            Row(
              children: [
                const Icon(Icons.event, size: 15, color: Color(0xFF0D9488)),
                const SizedBox(width: 6),
                Text(
                  'سانس جبرانی: ${booking.targetDateJalali} (${booking.targetTime})',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Row 3: Target Teacher & Room
            Row(
              children: [
                Icon(Icons.room, size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  '${booking.targetRoomName} • ${booking.targetTeacherName}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Row 4: Source Missed Session
            Row(
              children: [
                Icon(Icons.history, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'جبران غیبت جلسه مورخ ${booking.sourceMissedDateJalali} (${booking.sourceCourseTitle})',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),

            if (booking.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  'یادداشت ولی: ${booking.notes}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                ),
              ),
            ],

            if (booking.status == RequestStatus.rejected &&
                booking.rejectionReason != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  'دلیل عدم تایید سانس: ${booking.rejectionReason}',
                  style: TextStyle(fontSize: 11, color: Colors.red.shade800),
                ),
              ),
            ],

            // Action Buttons: Edit & Cancel (ONLY when pending)
            if (isPending) ...[
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _confirmCancelMakeup(booking),
                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: const Text('لغو رزرو',
                        style: TextStyle(color: Colors.red, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () =>
                        _showCreateOrEditMakeupDialog(existingBooking: booking),
                    icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                    label: const Text('ویرایش سانس جبرانی',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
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

  // --- دیالوگ ثبت و ویرایش مرخصی ---
  void _showCreateOrEditLeaveDialog({
    LeaveRequestModel? existingRequest,
    ChildProfileModel? activeChild,
  }) {
    final isEditing = existingRequest != null;
    final parentState = ref.read(parentControllerProvider);
    final child = activeChild ?? parentState.activeChild;

    final categories = [
      'کسالت و بیماری',
      'سفر خانوادگی',
      'تداخل آزمون مدرسه',
      'مسائل شخصی و خانوادگی',
      'سایر',
    ];

    String selectedCategory =
        isEditing ? existingRequest.reasonCategory : categories.first;
    if (!categories.contains(selectedCategory)) {
      categories.add(selectedCategory);
    }

    // استخراج و تجمیع کلاس‌های معتبر از برنامه فرزند و مخزن آموزشی
    final scheduleMap = <String, ChildCourseScheduleModel>{};
    for (final s in parentState.activeChildSchedule) {
      if (s.title.isNotEmpty) {
        scheduleMap[s.title] = s;
      }
    }

    final academicClasses = AcademicRepository.instance.classGroups;
    for (final cg in academicClasses) {
      final key = cg.courseTitle.isNotEmpty ? cg.courseTitle : cg.title;
      if (!scheduleMap.containsKey(key)) {
        scheduleMap[key] = ChildCourseScheduleModel(
          courseId: cg.id,
          title: key,
          teacherName: cg.teacherName,
          weeklyTime: cg.fullScheduleWithTeacher,
          roomName: cg.roomName,
          nextSessionNumber: 1,
          nextSessionDate: cg.startDateJalali,
        );
      }
    }

    String selectedCourse = isEditing
        ? existingRequest.courseTitle
        : (scheduleMap.isNotEmpty ? scheduleMap.keys.first : '');

    final courseOptions = scheduleMap.keys.toList();
    if (selectedCourse.isNotEmpty && !courseOptions.contains(selectedCourse)) {
      courseOptions.insert(0, selectedCourse);
    } else if (selectedCourse.isEmpty && courseOptions.isNotEmpty) {
      selectedCourse = courseOptions.first;
    }

    final selectedScheduleItem = scheduleMap[selectedCourse];
    final initialClassId = isEditing
        ? existingRequest.classId
        : (selectedScheduleItem?.courseId ?? '');

    List<UpcomingClassSession> upcomingSessions = _requestsRepo.getUpcomingSessionsForClass(
      classId: initialClassId,
      courseTitle: selectedCourse,
    );

    final sessionsScrollCtrl = ScrollController();

    final dateCtrl = TextEditingController(
      text: isEditing
          ? existingRequest.sessionDateJalali
          : (upcomingSessions.isNotEmpty
              ? upcomingSessions.first.dateJalali
              : JalaliUtils.formatJalali(DateTime.now())),
    );
    final timeCtrl = TextEditingController(
      text: isEditing
          ? existingRequest.sessionTime
          : (upcomingSessions.isNotEmpty ? upcomingSessions.first.time : ''),
    );
    final sessionNumCtrl = TextEditingController(
      text: isEditing
          ? existingRequest.sessionNumber.toString()
          : (upcomingSessions.isNotEmpty
              ? upcomingSessions.first.sessionNumber.toString()
              : '1'),
    );
    final descCtrl = TextEditingController(
      text: isEditing ? existingRequest.description : '',
    );
    bool hasAttachment =
        isEditing ? (existingRequest.attachmentName != null) : false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEditing
                          ? 'ویرایش درخواست مرخصی'
                          : 'ثبت درخواست مرخصی / غیبت موجه',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),

                // هنرجو
                Text('هنرجو: ${child?.fullName ?? ''}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 12),

                // دوره / کلاس
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: courseOptions.contains(selectedCourse)
                      ? selectedCourse
                      : (courseOptions.isNotEmpty ? courseOptions.first : null),
                  decoration: InputDecoration(
                    labelText: 'کلاس / دوره آموزشی ثبت‌نام‌شده',
                    hintText: courseOptions.isEmpty ? 'کلاسی برای این هنرجو ثبت نشده' : null,
                    prefixIcon: const Icon(Icons.class_outlined, color: Color(0xFF0D9488)),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: courseOptions.map((c) {
                    final item = scheduleMap[c];
                    return DropdownMenuItem(
                      value: c,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              c,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (item != null) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.person,
                                      size: 13, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 4),
                                  Text(
                                    'استاد: ${item.teacherName}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.black87),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(Icons.access_time,
                                      size: 13, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      item.weeklyTime,
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade700),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                  selectedItemBuilder: (context) {
                    return courseOptions.map((c) {
                      final item = scheduleMap[c];
                      return Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          item != null
                              ? '$c • استاد: ${item.teacherName} • ${item.weeklyTime}'
                              : c,
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList();
                  },
                  onChanged: courseOptions.isEmpty
                      ? null
                      : (val) {
                          if (val != null) {
                            setModalState(() {
                              selectedCourse = val;
                              final item = scheduleMap[val];
                              final classId = item?.courseId ?? '';
                              upcomingSessions = _requestsRepo.getUpcomingSessionsForClass(
                                classId: classId,
                                courseTitle: val,
                              );
                              if (upcomingSessions.isNotEmpty) {
                                dateCtrl.text = upcomingSessions.first.dateJalali;
                                timeCtrl.text = upcomingSessions.first.time;
                                sessionNumCtrl.text = upcomingSessions.first.sessionNumber.toString();
                              }
                            });
                          }
                        },
                ),

                // خلاصه کلاس انتخاب‌شده
                if (scheduleMap[selectedCourse] != null) ...[
                  Builder(
                    builder: (context) {
                      final item = scheduleMap[selectedCourse]!;
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withOpacity(0.06),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.2)),
                          ),
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.person, size: 14, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 4),
                                  Text(
                                    'استاد: ${item.teacherName}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.schedule, size: 14, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 4),
                                  Text(
                                    item.weeklyTime,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                              if (item.roomName.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.meeting_room_outlined, size: 14, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'مکان: ${item.roomName}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 12),

                // بخش جلسات آتی کلاس
                if (upcomingSessions.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: const Color(0xFF0D9488).withOpacity(0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.event_available,
                                size: 17, color: Color(0xFF0D9488)),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'جلسات آتی این کلاس (انتخاب سریع):',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ),
                            if (upcomingSessions.length > 2) ...[
                              InkWell(
                                onTap: () {
                                  if (sessionsScrollCtrl.hasClients) {
                                    sessionsScrollCtrl.animateTo(
                                      (sessionsScrollCtrl.offset - 130).clamp(
                                          0.0,
                                          sessionsScrollCtrl
                                              .position.maxScrollExtent),
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: const Icon(Icons.chevron_right,
                                      size: 16, color: Color(0xFF0D9488)),
                                ),
                              ),
                              const SizedBox(width: 4),
                              InkWell(
                                onTap: () {
                                  if (sessionsScrollCtrl.hasClients) {
                                    sessionsScrollCtrl.animateTo(
                                      (sessionsScrollCtrl.offset + 130).clamp(
                                          0.0,
                                          sessionsScrollCtrl
                                              .position.maxScrollExtent),
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: const Icon(Icons.chevron_left,
                                      size: 16, color: Color(0xFF0D9488)),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: {
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                              PointerDeviceKind.trackpad,
                              PointerDeviceKind.stylus,
                            },
                          ),
                          child: SingleChildScrollView(
                            controller: sessionsScrollCtrl,
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            child: Row(
                              children: upcomingSessions.map((session) {
                                final isSelected = dateCtrl.text.trim() == session.dateJalali &&
                                    (sessionNumCtrl.text.trim() ==
                                            session.sessionNumber.toString() ||
                                        sessionNumCtrl.text.trim().isEmpty);
                                return Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: InkWell(
                                    onTap: () {
                                      setModalState(() {
                                        dateCtrl.text = session.dateJalali;
                                        timeCtrl.text = session.time;
                                        sessionNumCtrl.text =
                                            session.sessionNumber.toString();
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? const Color(0xFF0D9488)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isSelected
                                              ? const Color(0xFF0D9488)
                                              : Colors.grey.shade300,
                                          width: isSelected ? 1.5 : 1,
                                        ),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: const Color(0xFF0D9488)
                                                      .withOpacity(0.25),
                                                  blurRadius: 4,
                                                  offset: const Offset(0, 2),
                                                )
                                              ]
                                            : null,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                isSelected
                                                  ? Icons.check_circle
                                                  : Icons.schedule,
                                                size: 13,
                                                color: isSelected
                                                  ? Colors.white
                                                  : const Color(0xFF0D9488),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'جلسه ${JalaliUtils.toPersianDigits(session.sessionNumber.toString())} (${session.dayName})',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                  color: isSelected
                                                      ? Colors.white
                                                      : Colors.black87,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${session.dateJalali} • ${session.time}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isSelected
                                                ? Colors.white.withOpacity(0.9)
                                                : Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // تاریخ و شماره جلسه با انتخاب از تقویم شمسی
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: dateCtrl,
                        decoration: InputDecoration(
                          labelText: 'تاریخ جلسه (شمسی)',
                          hintText: '۱۴۰۵/۰۶/۲۸',
                          prefixIcon: const Icon(Icons.calendar_today,
                              size: 18, color: Color(0xFF0D9488)),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_month,
                                color: Color(0xFF0D9488)),
                            tooltip: 'انتخاب از تقویم شمسی',
                            onPressed: () async {
                              final picked =
                                  await JalaliUtils.showJalaliDatePicker(
                                context,
                                initialDate: dateCtrl.text.isNotEmpty
                                    ? dateCtrl.text
                                    : null,
                              );
                              if (picked != null) {
                                setModalState(() {
                                  dateCtrl.text = picked;
                                  final matched = upcomingSessions
                                      .where((s) => s.dateJalali == picked)
                                      .firstOrNull;
                                  if (matched != null) {
                                    sessionNumCtrl.text =
                                        matched.sessionNumber.toString();
                                    timeCtrl.text = matched.time;
                                  }
                                });
                              }
                            },
                          ),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: sessionNumCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'شماره جلسه',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // ساعت برگزاری جلسه
                TextField(
                  controller: timeCtrl,
                  decoration: InputDecoration(
                    labelText: 'ساعت جلسه (اختیاری)',
                    hintText: '۱۶:۰۰ الی ۱۸:۰۰',
                    prefixIcon: const Icon(Icons.access_time, size: 18),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.more_time),
                      tooltip: 'انتخاب ساعت',
                      onPressed: () async {
                        final pickedTime =
                            await JalaliUtils.showPersianTimePicker(
                          context,
                          initialValue: timeCtrl.text,
                        );
                        if (pickedTime != null) {
                          setModalState(() => timeCtrl.text = pickedTime);
                        }
                      },
                    ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),

                // دسته علت مرخصی
                DropdownButtonFormField<String>(
                  value: categories.contains(selectedCategory)
                      ? selectedCategory
                      : (categories.isNotEmpty ? categories.first : null),
                  decoration: InputDecoration(
                    labelText: 'دلیل مرخصی',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: categories
                      .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedCategory = val);
                    }
                  },
                ),
                const SizedBox(height: 12),

                // توضیحات تکمیلی
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'توضیحات و شرح علت عدم حضور',
                    hintText:
                        'توضیحات لازم را جهت بررسی مدیریت و استاد بنویسید...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),

                // پیوست گواهی
                SwitchListTile(
                  title: const Text('پیوست گواهی پزشکی / مدرک',
                      style: TextStyle(fontSize: 13)),
                  value: hasAttachment,
                  onChanged: (v) => setModalState(() => hasAttachment = v),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),

                // دکمه تایید / ذخیره
                ElevatedButton.icon(
                  onPressed: () async {
                    if (dateCtrl.text.trim().isEmpty) return;

                    final sessNum = int.tryParse(
                            JalaliUtils.toEnglishDigits(sessionNumCtrl.text)) ??
                        1;

                    final matchedItem = scheduleMap[selectedCourse];
                    final currentClassId = isEditing
                        ? existingRequest.classId
                        : (matchedItem?.courseId ?? '');
                    final currentTeacher = isEditing
                        ? existingRequest.teacherName
                        : (matchedItem?.teacherName ?? '');

                    if (isEditing) {
                      final updated = existingRequest.copyWith(
                        courseTitle: selectedCourse,
                        teacherName: currentTeacher.isNotEmpty ? currentTeacher : null,
                        sessionDateJalali: dateCtrl.text.trim(),
                        sessionTime: timeCtrl.text.trim(),
                        sessionNumber: sessNum,
                        reasonCategory: selectedCategory,
                        description: descCtrl.text.trim(),
                        attachmentName:
                            hasAttachment ? 'medical_cert.pdf' : null,
                      );
                      await _requestsRepo.updateLeaveRequest(updated);
                    } else {
                      final currentUser =
                          ref.read(authControllerProvider).session?.user;
                      final newReq = LeaveRequestModel(
                        id: 'leave-${DateTime.now().millisecondsSinceEpoch}',
                        studentId: child?.studentId ?? '',
                        studentName: child?.fullName ?? '',
                        parentId: currentUser?.userId ?? '',
                        parentName: currentUser?.fullName ?? '',
                        classId: currentClassId,
                        courseTitle: selectedCourse,
                        teacherName: currentTeacher,
                        sessionDateJalali: dateCtrl.text.trim(),
                        sessionTime: timeCtrl.text.trim(),
                        sessionNumber: sessNum,
                        reasonCategory: selectedCategory,
                        description: descCtrl.text.trim(),
                        attachmentName:
                            hasAttachment ? 'medical_doc.pdf' : null,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await _requestsRepo.createLeaveRequest(newReq);
                    }

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isEditing
                            ? 'درخواست مرخصی با موفقیت ویرایش گردید'
                            : 'درخواست مرخصی با موفقیت ثبت شد و به اطلاع مربی و مدیریت رسید'),
                        backgroundColor: const Color(0xFF0D9488),
                      ),
                    );
                  },
                  icon: Icon(isEditing ? Icons.save : Icons.send),
                  label: Text(isEditing
                      ? 'ذخیره تغییرات مرخصی'
                      : 'ارسال درخواست مرخصی'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() => sessionsScrollCtrl.dispose());
  }

  void _confirmCancelLeave(LeaveRequestModel req) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('لغو درخواست مرخصی'),
        content: Text(
            'آیا از لغو درخواست مرخصی مورخ ${req.sessionDateJalali} اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              await _requestsRepo.cancelLeaveRequest(req.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('درخواست مرخصی لغو گردید')),
              );
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید لغو'),
          ),
        ],
      ),
    );
  }

  // --- دیالوگ ثبت و ویرایش سانس جبرانی ---
  void _showCreateOrEditMakeupDialog({
    MakeupBookingModel? existingBooking,
    ChildProfileModel? activeChild,
  }) {
    final isEditing = existingBooking != null;
    final parentState = ref.read(parentControllerProvider);
    final child = activeChild ?? parentState.activeChild;

    final availableSlots = List<AvailableMakeupSlotModel>.from(
        _requestsRepo.getAvailableMakeupSlots(''));
    if (availableSlots.isEmpty) {
      availableSlots.add(
        AvailableMakeupSlotModel(
          classId: existingBooking?.targetClassId ?? 'cls-general',
          courseTitle: existingBooking?.targetCourseTitle ??
              'سانس جبرانی هماهنگ‌شده با آموزشگاه',
          teacherName: existingBooking?.targetTeacherName ?? 'استاد منتخب',
          roomName: existingBooking?.targetRoomName ?? 'اتاق و سایت',
          dayName: 'برنامه هماهنگ‌شده',
          dateJalali: 'جلسه بعدی',
          timeRange: '۱۶:۰۰ الی ۱۸:۰۰',
          remainingCapacity: 5,
        ),
      );
    }

    AvailableMakeupSlotModel selectedSlot = isEditing
        ? availableSlots.firstWhere(
            (s) => s.classId == existingBooking.targetClassId,
            orElse: () => availableSlots.first,
          )
        : availableSlots.first;

    final notesCtrl = TextEditingController(
      text: isEditing
          ? existingBooking.notes
          : 'رزرو سانس جبرانی با هماهنگی استاد',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEditing
                          ? 'ویرایش سانس جلسه جبرانی'
                          : 'رزرو جلسه جبرانی (Makeup Session)',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),

                Text('هنرجو: ${child?.fullName ?? ''}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                const Text('علت: جبران غیبت موجه جلسه ۵ تصویرسازی (۱۴۰۵/۰۶/۱۸)',
                    style: TextStyle(color: Colors.grey, fontSize: 11)),
                const SizedBox(height: 16),

                const Text('انتخاب سانس موازی دارای ظرفیت خالی:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),

                // لیست انتخاب سانس‌های موازی
                ...availableSlots.map((slot) {
                  final isSelected = slot.classId == selectedSlot.classId;
                  return InkWell(
                    onTap: () => setModalState(() => selectedSlot = slot),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF0D9488).withOpacity(0.08)
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF0D9488)
                              : Colors.grey.shade300,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected
                                ? const Color(0xFF0D9488)
                                : Colors.grey,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  slot.courseTitle,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${slot.dayName} ${slot.dateJalali} • ${slot.timeRange} (${slot.roomName})',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700),
                                ),
                                Text(
                                  'مدرس: ${slot.teacherName}',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Text(
                              '${JalaliUtils.toPersianDigits(slot.remainingCapacity.toString())} صندلی',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: 'یادداشت یا هماهنگی لازم',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),

                ElevatedButton.icon(
                  onPressed: () async {
                    if (isEditing) {
                      final updated = existingBooking.copyWith(
                        targetClassId: selectedSlot.classId,
                        targetCourseTitle: selectedSlot.courseTitle,
                        targetTeacherName: selectedSlot.teacherName,
                        targetRoomName: selectedSlot.roomName,
                        targetDateJalali: selectedSlot.dateJalali,
                        targetTime: selectedSlot.timeRange,
                        notes: notesCtrl.text.trim(),
                      );
                      await _requestsRepo.updateMakeupBooking(updated);
                    } else {
                      final currentUser =
                          ref.read(authControllerProvider).session?.user;
                      final newBooking = MakeupBookingModel(
                        id: 'mkp-${DateTime.now().millisecondsSinceEpoch}',
                        studentId: child?.studentId ?? '',
                        studentName: child?.fullName ?? '',
                        parentId: currentUser?.userId ?? '',
                        parentName: currentUser?.fullName ?? '',
                        sourceLeaveId: '',
                        sourceCourseTitle: '',
                        sourceMissedDateJalali: '',
                        targetClassId: selectedSlot.classId,
                        targetCourseTitle: selectedSlot.courseTitle,
                        targetTeacherName: selectedSlot.teacherName,
                        targetRoomName: selectedSlot.roomName,
                        targetDateJalali: selectedSlot.dateJalali,
                        targetTime: selectedSlot.timeRange,
                        notes: notesCtrl.text.trim(),
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await _requestsRepo.createMakeupBooking(newBooking);
                    }

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isEditing
                            ? 'سانس جلسه جبرانی با موفقیت به‌روزرسانی شد'
                            : 'رزرو جلسه جبرانی با موفقیت ثبت شد و در انتظار تایید نهایی قرار گرفت'),
                        backgroundColor: const Color(0xFF0D9488),
                      ),
                    );
                  },
                  icon:
                      Icon(isEditing ? Icons.save : Icons.check_circle_outline),
                  label: Text(isEditing
                      ? 'ذخیره تغییرات سانس'
                      : 'تایید و ثبت نهایی رزرو جبرانی'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmCancelMakeup(MakeupBookingModel booking) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('لغو رزرو جلسه جبرانی'),
        content: Text(
            'آیا از لغو رزرو سانس ${booking.targetDateJalali} (${booking.targetCourseTitle}) اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              await _requestsRepo.cancelMakeupBooking(booking.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('رزرو جلسه جبرانی لغو گردید')),
              );
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید لغو'),
          ),
        ],
      ),
    );
  }
}
