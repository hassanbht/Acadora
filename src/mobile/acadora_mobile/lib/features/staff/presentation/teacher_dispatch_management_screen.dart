import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TeacherDispatchModel {
  final String id;
  final String teacherName;
  final String substituteTeacherName;
  final String sourceBranch;
  final String targetBranch;
  final String atelierName;
  final String jalaliDate;
  final String timeSlot;
  final String status; // pending, deployed, completed, substituted

  const TeacherDispatchModel({
    required this.id,
    required this.teacherName,
    this.substituteTeacherName = '',
    required this.sourceBranch,
    required this.targetBranch,
    required this.atelierName,
    required this.jalaliDate,
    required this.timeSlot,
    this.status = 'pending',
  });

  TeacherDispatchModel copyWith({
    String? id,
    String? teacherName,
    String? substituteTeacherName,
    String? sourceBranch,
    String? targetBranch,
    String? atelierName,
    String? jalaliDate,
    String? timeSlot,
    String? status,
  }) {
    return TeacherDispatchModel(
      id: id ?? this.id,
      teacherName: teacherName ?? this.teacherName,
      substituteTeacherName:
          substituteTeacherName ?? this.substituteTeacherName,
      sourceBranch: sourceBranch ?? this.sourceBranch,
      targetBranch: targetBranch ?? this.targetBranch,
      atelierName: atelierName ?? this.atelierName,
      jalaliDate: jalaliDate ?? this.jalaliDate,
      timeSlot: timeSlot ?? this.timeSlot,
      status: status ?? this.status,
    );
  }
}

class TeacherDispatchesNotifier
    extends StateNotifier<List<TeacherDispatchModel>> {
  TeacherDispatchesNotifier() : super(const []);

  void addDispatch(TeacherDispatchModel dispatch) {
    state = [dispatch, ...state];
  }

  void updateDispatch(TeacherDispatchModel updated) {
    state = state.map((d) => d.id == updated.id ? updated : d).toList();
  }

  void deleteDispatch(String id) {
    state = state.where((d) => d.id != id).toList();
  }
}

final teacherDispatchesProvider = StateNotifierProvider<
    TeacherDispatchesNotifier, List<TeacherDispatchModel>>((ref) {
  return TeacherDispatchesNotifier();
});

final teacherDispatchFilterBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'همه شعب');

final _dispatchSourceBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'شعبه مرکزی');
final _dispatchTargetBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'شعبه تجریش');
final _dispatchAtelierProvider =
    StateProvider.autoDispose<String>((ref) => 'آتلیه انیمیشن و کامپیوتر');
final _dispatchStatusProvider =
    StateProvider.autoDispose<String>((ref) => 'pending');

class TeacherDispatchManagementScreen extends ConsumerStatefulWidget {
  const TeacherDispatchManagementScreen({super.key});

  @override
  ConsumerState<TeacherDispatchManagementScreen> createState() =>
      _TeacherDispatchManagementScreenState();
}

class _TeacherDispatchManagementScreenState
    extends ConsumerState<TeacherDispatchManagementScreen> {
  void _showAddOrEditDispatchDialog({TeacherDispatchModel? dispatchToEdit}) {
    final isEditing = dispatchToEdit != null;
    final formKey = GlobalKey<FormState>();

    final teacherCtrl =
        TextEditingController(text: dispatchToEdit?.teacherName ?? '');
    final substituteCtrl = TextEditingController(
        text: dispatchToEdit?.substituteTeacherName ?? '');
    final dateCtrl =
        TextEditingController(text: dispatchToEdit?.jalaliDate ?? '');
    final timeSlotCtrl = TextEditingController(
        text: dispatchToEdit?.timeSlot ?? '۱۰:۰۰ الی ۱۲:۳۰');

    ref.read(_dispatchSourceBranchProvider.notifier).state =
        dispatchToEdit?.sourceBranch ?? 'شعبه مرکزی';
    ref.read(_dispatchTargetBranchProvider.notifier).state =
        dispatchToEdit?.targetBranch ?? 'شعبه تجریش';
    ref.read(_dispatchAtelierProvider.notifier).state =
        dispatchToEdit?.atelierName ?? 'آتلیه انیمیشن و کامپیوتر';
    ref.read(_dispatchStatusProvider.notifier).state =
        dispatchToEdit?.status ?? 'pending';

    showDialog(
      context: context,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final currentSourceBranch = ref.watch(_dispatchSourceBranchProvider);
          final currentTargetBranch = ref.watch(_dispatchTargetBranchProvider);
          final currentAtelier = ref.watch(_dispatchAtelierProvider);
          final currentStatus = ref.watch(_dispatchStatusProvider);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_calendar : Icons.badge_outlined,
                  color: const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Text(
                  isEditing
                      ? 'ویرایش برنامه اعزام / استقرار استاد'
                      : 'ثبت برنامه اعزام / استقرار استاد جدید',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: teacherCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام استاد *',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'نام استاد الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: const ['شعبه مرکزی', 'شعبه تجریش']
                              .contains(currentSourceBranch)
                          ? currentSourceBranch
                          : 'شعبه مرکزی',
                      decoration: InputDecoration(
                        labelText: 'شعبه مبدا (استقرار اولیه) *',
                        prefixIcon: const Icon(Icons.business),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'شعبه مرکزی', child: Text('شعبه مرکزی')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          ref
                              .read(_dispatchSourceBranchProvider.notifier)
                              .state = val;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: const ['شعبه مرکزی', 'شعبه تجریش']
                              .contains(currentTargetBranch)
                          ? currentTargetBranch
                          : '',
                      decoration: InputDecoration(
                        labelText: 'شعبه مقصد (اعزام) *',
                        prefixIcon: const Icon(Icons.near_me_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'شعبه مرکزی', child: Text('شعبه مرکزی')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          ref
                              .read(_dispatchTargetBranchProvider.notifier)
                              .state = val;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: const [
                        'آتلیه انیمیشن و کامپیوتر',
                        'کارگاه طراحی شماره ۱',
                        'آتلیه عکاسی و نورپردازی',
                        'کلاس موسیقی ۱',
                      ].contains(currentAtelier)
                          ? currentAtelier
                          : 'آتلیه انیمیشن و کامپیوتر',
                      decoration: InputDecoration(
                        labelText: 'آتلیه / کارگاه استقرار *',
                        prefixIcon: const Icon(Icons.meeting_room_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'آتلیه انیمیشن و کامپیوتر',
                            child: Text('آتلیه انیمیشن و کامپیوتر')),
                        DropdownMenuItem(
                            value: 'کارگاه طراحی شماره ۱',
                            child: Text('کارگاه طراحی شماره ۱')),
                        DropdownMenuItem(
                            value: 'آتلیه عکاسی و نورپردازی',
                            child: Text('آتلیه عکاسی و نورپردازی')),
                        DropdownMenuItem(
                            value: 'کلاس موسیقی ۱',
                            child: Text('کلاس موسیقی ۱')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          ref.read(_dispatchAtelierProvider.notifier).state =
                              val;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: dateCtrl,
                      decoration: InputDecoration(
                        labelText: 'تاریخ اعزام (جلالی) *',
                        hintText: '۱۴۰۳/۰۶/۱۲',
                        prefixIcon: const Icon(Icons.date_range),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'تاریخ اعزام الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: timeSlotCtrl,
                      decoration: InputDecoration(
                        labelText: 'سانس زمانی *',
                        hintText: '۱۰:۰۰ الی ۱۲:۳۰',
                        prefixIcon: const Icon(Icons.access_time),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'سانس الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: substituteCtrl,
                      decoration: InputDecoration(
                        labelText: 'استاد جایگزین (در صورت غیبت/جایگزینی)',
                        prefixIcon: const Icon(Icons.swap_horiz),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: const [
                        'pending',
                        'deployed',
                        'completed',
                        'substituted'
                      ].contains(currentStatus)
                          ? currentStatus
                          : 'pending',
                      decoration: InputDecoration(
                        labelText: 'وضعیت اعزام',
                        prefixIcon: const Icon(Icons.info_outline),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'pending', child: Text('در انتظار اعزام')),
                        DropdownMenuItem(
                            value: 'deployed', child: Text('مستقر در آتلیه')),
                        DropdownMenuItem(
                            value: 'completed', child: Text('تکمیل‌شده')),
                        DropdownMenuItem(
                            value: 'substituted',
                            child: Text('استاد جایگزین شد')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          ref.read(_dispatchStatusProvider.notifier).state =
                              val;
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('انصراف')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(ctx);

                  if (isEditing) {
                    ref.read(teacherDispatchesProvider.notifier).updateDispatch(
                          dispatchToEdit.copyWith(
                            teacherName: teacherCtrl.text.trim(),
                            substituteTeacherName: substituteCtrl.text.trim(),
                            sourceBranch:
                                ref.read(_dispatchSourceBranchProvider),
                            targetBranch:
                                ref.read(_dispatchTargetBranchProvider),
                            atelierName: ref.read(_dispatchAtelierProvider),
                            jalaliDate: dateCtrl.text.trim(),
                            timeSlot: timeSlotCtrl.text.trim(),
                            status: ref.read(_dispatchStatusProvider),
                          ),
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'برنامه اعزام «${teacherCtrl.text.trim()}» بروزرسانی شد.'),
                      ),
                    );
                  } else {
                    ref.read(teacherDispatchesProvider.notifier).addDispatch(
                          TeacherDispatchModel(
                            id: 'disp-${DateTime.now().millisecondsSinceEpoch}',
                            teacherName: teacherCtrl.text.trim(),
                            substituteTeacherName: substituteCtrl.text.trim(),
                            sourceBranch:
                                ref.read(_dispatchSourceBranchProvider),
                            targetBranch:
                                ref.read(_dispatchTargetBranchProvider),
                            atelierName: ref.read(_dispatchAtelierProvider),
                            jalaliDate: dateCtrl.text.trim(),
                            timeSlot: timeSlotCtrl.text.trim(),
                            status: ref.read(_dispatchStatusProvider),
                          ),
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'برنامه اعزام جدید «${teacherCtrl.text.trim()}» با موفقیت ثبت شد.'),
                      ),
                    );
                  }
                },
                child: Text(isEditing ? 'ذخیره تغییرات' : 'ثبت اعزام'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteDialog(TeacherDispatchModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('لغو و حذف برنامه اعزام',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
            'آیا از لغو و حذف اعزام «${item.teacherName}» به «${item.targetBranch}» اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(teacherDispatchesProvider.notifier)
                  .deleteDispatch(item.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    backgroundColor: Colors.red.shade700,
                    content: const Text('برنامه اعزام لغو و حذف شد.')),
              );
            },
            child: const Text('حذف برنامه اعزام'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dispatches = ref.watch(teacherDispatchesProvider);
    final selectedBranch = ref.watch(teacherDispatchFilterBranchProvider);

    final filtered = dispatches.where((d) {
      if (selectedBranch != 'همه شعب' && d.targetBranch != selectedBranch) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت استقرار و اعزام اساتید'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'تعریف اعزام جدید',
            onPressed: () => _showAddOrEditDispatchDialog(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditDispatchDialog(),
        icon: const Icon(Icons.add),
        label: const Text('ثبت اعزام استاد'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Filter Chips
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['همه شعب', 'شعبه مرکزی', 'شعبه تجریش'].map((branch) {
                  final isSelected = selectedBranch == branch;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(branch),
                      selected: isSelected,
                      selectedColor: const Color(0xFF0D9488).withOpacity(0.2),
                      onSelected: (selected) {
                        if (selected) {
                          ref
                              .read(
                                  teacherDispatchFilterBranchProvider.notifier)
                              .state = branch;
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('هیچ برنامه اعزامی یافت نشد',
                        style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      Color statusColor = Colors.amber.shade700;
                      String statusText = 'در انتظار اعزام';
                      if (item.status == 'deployed') {
                        statusColor = Colors.green.shade700;
                        statusText = 'مستقر در آتلیه';
                      } else if (item.status == 'completed') {
                        statusColor = Colors.blue.shade700;
                        statusText = 'تکمیل‌شده';
                      } else if (item.status == 'substituted') {
                        statusColor = Colors.purple.shade700;
                        statusText = 'استاد جایگزین';
                      }

                      return Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor:
                                        statusColor.withOpacity(0.1),
                                    child:
                                        Icon(Icons.badge, color: statusColor),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.teacherName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15)),
                                        const SizedBox(height: 2),
                                        Text(
                                            'از: ${item.sourceBranch} ⬅ به: ${item.targetBranch}',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.blueGrey)),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(statusText,
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: statusColor)),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('آتلیه: ${item.atelierName}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  Text('سانس: ${item.timeSlot}',
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text('تاریخ: ${item.jalaliDate}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              if (item.substituteTeacherName.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                    'استاد جایگزین: ${item.substituteTeacherName}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.purple.shade800)),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit,
                                        color: Colors.blueGrey, size: 20),
                                    onPressed: () =>
                                        _showAddOrEditDispatchDialog(
                                            dispatchToEdit: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red, size: 20),
                                    onPressed: () => _showDeleteDialog(item),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
