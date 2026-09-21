import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/theme.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';
import '../../academic/data/academic_repository.dart';
import '../data/requests_repository.dart';

final teacherLeaveRequestsSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');
final teacherLeaveRequestsStatusFilterProvider =
    StateProvider.autoDispose<RequestStatus?>((ref) => null);
final teacherLeaveRequestsLoadingProvider =
    StateProvider.autoDispose<bool>((ref) => false);

final teacherLeaveRequestsListProvider =
    FutureProvider.autoDispose<List<LeaveRequestModel>>((ref) async {
  ref.watch(requestsRepositoryProvider);
  final result = await RequestsRepository.instance.fetchTeacherLeaveRequests();
  if (result.isFailure) {
    throw result.error;
  }
  return result.value;
});

class TeacherLeaveRequestsScreen extends ConsumerStatefulWidget {
  const TeacherLeaveRequestsScreen({super.key});

  @override
  ConsumerState<TeacherLeaveRequestsScreen> createState() =>
      _TeacherLeaveRequestsScreenState();
}

class _TeacherLeaveRequestsScreenState
    extends ConsumerState<TeacherLeaveRequestsScreen> {
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final currentUser = authState.session?.user;
    final teacherName = currentUser?.fullName ?? '';
    final teacherPersonId = currentUser?.personId ?? '';

    final searchQuery = ref.watch(teacherLeaveRequestsSearchProvider);
    final statusFilter = ref.watch(teacherLeaveRequestsStatusFilterProvider);
    final leavesAsync = ref.watch(teacherLeaveRequestsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مرخصی‌های من'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: 'فیلتر وضعیت',
            onPressed: () => _showFilterDialog(context, statusFilter),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (val) => ref
                  .read(teacherLeaveRequestsSearchProvider.notifier)
                  .state = val.trim(),
              decoration: InputDecoration(
                hintText: 'جستجوی مرخصی...',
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
          ),

          // Leave requests list
          Expanded(
            child: leavesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, _) => _buildErrorState(error),
              data: (leaves) {
                final allLeaves = _filterLeaves(
                    leaves, statusFilter, searchQuery, teacherPersonId);
                if (allLeaves.isEmpty) {
                  return _buildEmptyState(searchQuery, statusFilter);
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(teacherLeaveRequestsListProvider);
                    await ref
                        .read(teacherLeaveRequestsListProvider.future)
                        .catchError((_) => const <LeaveRequestModel>[]);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: allLeaves.length,
                    itemBuilder: (context, index) {
                      return _buildLeaveRequestCard(allLeaves[index]);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _showCreateLeaveDialog(context, teacherName, teacherPersonId),
        icon: const Icon(Icons.add),
        label: const Text('ثبت مرخصی'),
        backgroundColor: const Color(0xFF0D9488),
      ),
    );
  }

  List<LeaveRequestModel> _filterLeaves(
    List<LeaveRequestModel> source,
    RequestStatus? statusFilter,
    String searchQuery,
    String teacherPersonId,
  ) {
    return source.where((r) {
      // فیلتر خودکار بر اساس استاد (فقط مرخصی‌های خودشان)
      if (teacherPersonId.isNotEmpty &&
          r.teacherPersonId.isNotEmpty &&
          r.teacherPersonId != teacherPersonId) {
        return false;
      }
      if (statusFilter != null && r.status != statusFilter) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return r.courseTitle.toLowerCase().contains(q) ||
            r.reasonCategory.toLowerCase().contains(q) ||
            r.sessionDateJalali.contains(q);
      }
      return true;
    }).toList();
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              error is AppError ? error.message : 'خطا در دریافت مرخصی‌ها',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => ref.invalidate(teacherLeaveRequestsListProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('تلاش دوباره'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String searchQuery, RequestStatus? statusFilter) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              searchQuery.isNotEmpty || statusFilter != null
                  ? 'مرخصی‌ای با این مشخصات یافت نشد'
                  : 'هنوز مرخصی‌ای ثبت نکرده‌اید.\nبا کلیک بر دکمه «+» اولین مرخصی خود را ثبت کنید.',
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

  Widget _buildLeaveRequestCard(LeaveRequestModel leave) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: leave.status.color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(leave.status.icon,
                          size: 14, color: leave.status.color),
                      const SizedBox(width: 4),
                      Text(
                        leave.status.titlePersian,
                        style: TextStyle(
                            color: leave.status.color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                if (leave.status == RequestStatus.pending)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        onPressed: () => _showEditLeaveDialog(context, leave),
                        tooltip: 'ویرایش',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 18),
                        onPressed: () => _confirmDeleteLeave(context, leave),
                        tooltip: 'حذف',
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  leave.sessionDateJalali,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (leave.sessionTime.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  const Icon(Icons.access_time, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(leave.sessionTime),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              leave.courseTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              'جلسه ${JalaliUtils.toPersianDigits(leave.sessionNumber.toString())}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    leave.reasonCategory,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  if (leave.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      leave.description,
                      style:
                          TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (leave.reviewerName != null) ...[
              const SizedBox(height: 8),
              Text(
                'بررسی‌کننده: ${leave.reviewerName}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showFilterDialog(BuildContext context, RequestStatus? currentFilter) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('فیلتر وضعیت'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<RequestStatus?>(
              title: const Text('همه'),
              value: null,
              groupValue: currentFilter,
              onChanged: (value) {
                ref
                    .read(teacherLeaveRequestsStatusFilterProvider.notifier)
                    .state = value;
                Navigator.pop(context);
              },
            ),
            ...RequestStatus.values.map((status) =>
                RadioListTile<RequestStatus?>(
                  title: Text(status.titlePersian),
                  value: status,
                  groupValue: currentFilter,
                  onChanged: (value) {
                    ref
                        .read(teacherLeaveRequestsStatusFilterProvider.notifier)
                        .state = value;
                    Navigator.pop(context);
                  },
                )),
          ],
        ),
      ),
    );
  }

  void _showCreateLeaveDialog(
      BuildContext context, String teacherName, String teacherPersonId) {
    final academicRepo = ref.read(academicRepositoryProvider);
    final classes = academicRepo.classes
        .where((c) => c.teacherId == teacherPersonId)
        .toList();

    if (classes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('شما هیچ کلاسی ندارید که بتوانید برای آن مرخصی ثبت کنید')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => _CreateLeaveDialog(
        classes: classes,
        onSuccess: () {
          Navigator.pop(context);
          ref.invalidate(teacherLeaveRequestsListProvider);
        },
      ),
    );
  }

  void _showEditLeaveDialog(BuildContext context, LeaveRequestModel leave) {
    showDialog(
      context: context,
      builder: (context) => _EditLeaveDialog(
        leave: leave,
        onSuccess: () {
          Navigator.pop(context);
          ref.invalidate(teacherLeaveRequestsListProvider);
        },
      ),
    );
  }

  void _confirmDeleteLeave(BuildContext context, LeaveRequestModel leave) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف مرخصی'),
        content: const Text('آیا از حذف این درخواست مرخصی اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              ref.read(teacherLeaveRequestsLoadingProvider.notifier).state =
                  true;

              try {
                final result = await RequestsRepository.instance
                    .cancelTeacherLeaveRequest(leave.id);

                if (result.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('مرخصی با موفقیت حذف شد'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  ref.invalidate(teacherLeaveRequestsListProvider);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(result.error.message),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('خطا در حذف مرخصی: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              } finally {
                ref.read(teacherLeaveRequestsLoadingProvider.notifier).state =
                    false;
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _CreateLeaveDialog extends ConsumerStatefulWidget {
  final List<ClassGroupItem> classes;
  final VoidCallback onSuccess;

  const _CreateLeaveDialog({
    required this.classes,
    required this.onSuccess,
  });

  @override
  ConsumerState<_CreateLeaveDialog> createState() => _CreateLeaveDialogState();
}

class _CreateLeaveDialogState extends ConsumerState<_CreateLeaveDialog> {
  final _formKey = GlobalKey<FormState>();
  final _selectedClassId = ValueNotifier<String?>(null);
  final _selectedDate = ValueNotifier<DateTime?>(null);
  final _sessionNumber = ValueNotifier<int>(1);
  final _selectedReason = ValueNotifier<String>('کسالت و بیماری');
  final _descriptionController = TextEditingController();
  final _attachmentNameController = TextEditingController();

  final List<String> _reasonCategories =
      kLeaveReasonCategoryOptions.map((o) => o.label).toList();

  @override
  void dispose() {
    _descriptionController.dispose();
    _attachmentNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedClassId.value == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً کلاس را انتخاب کنید')),
      );
      return;
    }

    if (_selectedDate.value == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً تاریخ مرخصی را انتخاب کنید')),
      );
      return;
    }

    ref.read(teacherLeaveRequestsLoadingProvider.notifier).state = true;

    try {
      final attachment = _attachmentNameController.text.trim();
      final result = await RequestsRepository.instance
          .createTeacherLeaveRequest(
        classGroupId: _selectedClassId.value!,
        leaveDateUtc: _selectedDate.value!,
        sessionNumber: _sessionNumber.value,
        reasonCategoryLabel: _selectedReason.value,
        description: _descriptionController.text.trim(),
        attachmentName: attachment.isEmpty ? null : attachment,
      );

      if (result.isSuccess) {
        widget.onSuccess();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('درخواست مرخصی با موفقیت ثبت شد'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error.message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطا در ثبت مرخصی: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      ref.read(teacherLeaveRequestsLoadingProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(teacherLeaveRequestsLoadingProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 600),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withOpacity(0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.event_busy, color: Color(0xFF0D9488)),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'ثبت درخواست مرخصی',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Form content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Class selection
                      ValueListenableBuilder<String?>(
                        valueListenable: _selectedClassId,
                        builder: (context, selectedClassId, _) {
                          return DropdownButtonFormField<String>(
                            value: selectedClassId,
                            decoration: const InputDecoration(
                              labelText: 'انتخاب کلاس',
                              prefixIcon: Icon(Icons.class_),
                              border: OutlineInputBorder(),
                            ),
                            items: widget.classes.map((c) {
                              return DropdownMenuItem(
                                value: c.id,
                                child: Text('${c.title} - ${c.courseTitle}'),
                              );
                            }).toList(),
                            onChanged: (value) =>
                                _selectedClassId.value = value,
                            validator: (value) => value == null
                                ? 'لطفاً کلاس را انتخاب کنید'
                                : null,
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Date selection
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: _selectedDate,
                        builder: (context, selectedDate, _) {
                          return InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime.now()
                                    .subtract(const Duration(days: 30)),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 90)),
                              );
                              if (picked != null) {
                                _selectedDate.value = picked;
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'تاریخ مرخصی',
                                prefixIcon: Icon(Icons.calendar_today),
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                selectedDate != null
                                    ? JalaliUtils.formatJalali(selectedDate)
                                    : 'تاریخ را انتخاب کنید',
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Session number
                      ValueListenableBuilder<int>(
                        valueListenable: _sessionNumber,
                        builder: (context, sessionNumber, _) {
                          return Row(
                            children: [
                              const Text('شماره جلسه: '),
                              const SizedBox(width: 8),
                              ...List.generate(5, (i) => i + 1).map((sessionNum) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: ChoiceChip(
                                    label: Text(JalaliUtils.toPersianDigits(
                                        sessionNum.toString())),
                                    selected: sessionNumber == sessionNum,
                                    onSelected: (selected) {
                                      if (selected) _sessionNumber.value = sessionNum;
                                    },
                                  ),
                                );
                              }),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Reason category
                      ValueListenableBuilder<String>(
                        valueListenable: _selectedReason,
                        builder: (context, selectedReason, _) {
                          return DropdownButtonFormField<String>(
                            value: selectedReason,
                            decoration: const InputDecoration(
                              labelText: 'دلیل مرخصی',
                              prefixIcon: Icon(Icons.info_outline),
                              border: OutlineInputBorder(),
                            ),
                            items: _reasonCategories.map((reason) {
                              return DropdownMenuItem(
                                value: reason,
                                child: Text(reason),
                              );
                            }).toList(),
                            onChanged: (value) =>
                                _selectedReason.value = value!,
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Description
                      TextField(
                        controller: _descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'توضیحات',
                          prefixIcon: Icon(Icons.description),
                          border: OutlineInputBorder(),
                          hintText: 'توضیحات بیشتر در مورد مرخصی...',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Attachment (optional)
                      TextField(
                        controller: _attachmentNameController,
                        decoration: const InputDecoration(
                          labelText: 'نام فایل پیوست (اختیاری)',
                          prefixIcon: Icon(Icons.attach_file),
                          border: OutlineInputBorder(),
                          hintText: 'اگر مستندی دارید، نام فایل را وارد کنید',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Footer buttons
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('انصراف'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('ثبت درخواست'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditLeaveDialog extends ConsumerStatefulWidget {
  final LeaveRequestModel leave;
  final VoidCallback onSuccess;

  const _EditLeaveDialog({
    required this.leave,
    required this.onSuccess,
  });

  @override
  ConsumerState<_EditLeaveDialog> createState() => _EditLeaveDialogState();
}

class _EditLeaveDialogState extends ConsumerState<_EditLeaveDialog> {
  final _formKey = GlobalKey<FormState>();
  final _selectedDate = ValueNotifier<DateTime?>(null);
  final _sessionNumber = ValueNotifier<int>(1);
  final _selectedReason = ValueNotifier<String>('کسالت و بیماری');
  final _descriptionController = TextEditingController();
  final _attachmentNameController = TextEditingController();

  final List<String> _reasonCategories =
      kLeaveReasonCategoryOptions.map((o) => o.label).toList();

  @override
  void initState() {
    super.initState();
    _selectedDate.value = widget.leave.leaveDateUtc?.toLocal();
    _sessionNumber.value = widget.leave.sessionNumber;
    _selectedReason.value = widget.leave.reasonCategory;
    _descriptionController.text = widget.leave.description;
    _attachmentNameController.text = widget.leave.attachmentName ?? '';
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _attachmentNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDate.value == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً تاریخ مرخصی را انتخاب کنید')),
      );
      return;
    }

    ref.read(teacherLeaveRequestsLoadingProvider.notifier).state = true;

    try {
      final attachment = _attachmentNameController.text.trim();
      final result = await RequestsRepository.instance
          .updateTeacherLeaveRequest(
        id: widget.leave.id,
        leaveDateUtc: _selectedDate.value!,
        sessionNumber: _sessionNumber.value,
        reasonCategoryLabel: _selectedReason.value,
        description: _descriptionController.text.trim(),
        attachmentName: attachment.isEmpty ? null : attachment,
      );

      if (result.isSuccess) {
        widget.onSuccess();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('درخواست مرخصی با موفقیت ویرایش شد'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error.message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطا در ویرایش مرخصی: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      ref.read(teacherLeaveRequestsLoadingProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(teacherLeaveRequestsLoadingProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 600),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withOpacity(0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.edit, color: Color(0xFF0D9488)),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'ویرایش درخواست مرخصی',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Form content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Class (read-only: تغییر کلاس توسط API ویرایش پشتیبانی نمی‌شود)
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'کلاس',
                          prefixIcon: Icon(Icons.class_),
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          widget.leave.courseTitle.isNotEmpty
                              ? widget.leave.courseTitle
                              : 'کلاس',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Date selection
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: _selectedDate,
                        builder: (context, selectedDate, _) {
                          return InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime.now()
                                    .subtract(const Duration(days: 30)),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 90)),
                              );
                              if (picked != null) {
                                _selectedDate.value = picked;
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'تاریخ مرخصی',
                                prefixIcon: Icon(Icons.calendar_today),
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                selectedDate != null
                                    ? JalaliUtils.formatJalali(selectedDate)
                                    : 'تاریخ را انتخاب کنید',
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Session number
                      ValueListenableBuilder<int>(
                        valueListenable: _sessionNumber,
                        builder: (context, sessionNumber, _) {
                          return Row(
                            children: [
                              const Text('شماره جلسه: '),
                              const SizedBox(width: 8),
                              ...List.generate(5, (i) => i + 1).map((sessionNum) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: ChoiceChip(
                                    label: Text(JalaliUtils.toPersianDigits(
                                        sessionNum.toString())),
                                    selected: sessionNumber == sessionNum,
                                    onSelected: (selected) {
                                      if (selected) _sessionNumber.value = sessionNum;
                                    },
                                  ),
                                );
                              }),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Reason category
                      ValueListenableBuilder<String>(
                        valueListenable: _selectedReason,
                        builder: (context, selectedReason, _) {
                          return DropdownButtonFormField<String>(
                            value: selectedReason,
                            decoration: const InputDecoration(
                              labelText: 'دلیل مرخصی',
                              prefixIcon: Icon(Icons.info_outline),
                              border: OutlineInputBorder(),
                            ),
                            items: _reasonCategories.map((reason) {
                              return DropdownMenuItem(
                                value: reason,
                                child: Text(reason),
                              );
                            }).toList(),
                            onChanged: (value) =>
                                _selectedReason.value = value!,
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Description
                      TextField(
                        controller: _descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'توضیحات',
                          prefixIcon: Icon(Icons.description),
                          border: OutlineInputBorder(),
                          hintText: 'توضیحات بیشتر در مورد مرخصی...',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Attachment (optional)
                      TextField(
                        controller: _attachmentNameController,
                        decoration: const InputDecoration(
                          labelText: 'نام فایل پیوست (اختیاری)',
                          prefixIcon: Icon(Icons.attach_file),
                          border: OutlineInputBorder(),
                          hintText: 'اگر مستندی دارید، نام فایل را وارد کنید',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Footer buttons
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('انصراف'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('ذخیره تغییرات'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
