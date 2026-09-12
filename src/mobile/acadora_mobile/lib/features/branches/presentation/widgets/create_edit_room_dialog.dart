import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/branches_repository.dart';
import '../../application/branches_controller.dart';

class CreateEditRoomDialog extends ConsumerStatefulWidget {
  final RoomScheduleModel? roomToEdit;
  final String? defaultBranchId;

  const CreateEditRoomDialog({
    super.key,
    this.roomToEdit,
    this.defaultBranchId,
  });

  @override
  ConsumerState<CreateEditRoomDialog> createState() =>
      _CreateEditRoomDialogState();
}

class _CreateEditRoomDialogState extends ConsumerState<CreateEditRoomDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _capacityCtrl;
  late TextEditingController _timeSlotCtrl;
  late TextEditingController _classTitleCtrl;
  late TextEditingController _instructorCtrl;

  String? _selectedBranchId;

  @override
  void initState() {
    super.initState();
    final r = widget.roomToEdit;
    _nameCtrl = TextEditingController(text: r?.roomName ?? '');
    _capacityCtrl = TextEditingController(text: r?.capacity.toString() ?? '12');
    _timeSlotCtrl =
        TextEditingController(text: r?.timeSlotJalali ?? 'سانس آزاد');
    _classTitleCtrl = TextEditingController(text: r?.currentClassTitle ?? '');
    _instructorCtrl = TextEditingController(text: r?.instructorName ?? '');

    _selectedBranchId = r?.branchId ?? widget.defaultBranchId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _capacityCtrl.dispose();
    _timeSlotCtrl.dispose();
    _classTitleCtrl.dispose();
    _instructorCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.roomToEdit != null;
    final branchesState = ref.watch(branchesControllerProvider);
    final branches = branchesState.branches;
    final currentBranch = branchesState.currentBranch;

    // Deduplicate branches by branchId and ensure uniqueness
    final uniqueBranches = <String, BranchModel>{};
    for (final b in branches) {
      uniqueBranches[b.branchId] = b;
    }

    // Determine the safe branchId value for the dropdown
    String? effectiveBranchId;
    if (_selectedBranchId != null && uniqueBranches.containsKey(_selectedBranchId)) {
      effectiveBranchId = _selectedBranchId;
    } else if (widget.defaultBranchId != null && uniqueBranches.containsKey(widget.defaultBranchId)) {
      effectiveBranchId = widget.defaultBranchId;
    } else if (currentBranch != null && uniqueBranches.containsKey(currentBranch.branchId)) {
      effectiveBranchId = currentBranch.branchId;
    } else if (uniqueBranches.isNotEmpty) {
      effectiveBranchId = uniqueBranches.keys.first;
    } else {
      effectiveBranchId = null;
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isEditing
                            ? Icons.edit_note
                            : Icons.meeting_room_outlined,
                        color: const Color(0xFF0D9488),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isEditing
                            ? 'ویرایش مشخصات اتاق / سالن'
                            : 'تعریف اتاق و سالن جدید',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(height: 24),

                // انتخاب شعبه
                DropdownButtonFormField<String>(
                  value: effectiveBranchId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'شعبه آموزشگاه *',
                    hintText: uniqueBranches.isEmpty
                        ? 'ابتدا شعبه تعریف کنید'
                        : 'انتخاب شعبه',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  items: uniqueBranches.values
                      .map((b) => DropdownMenuItem<String>(
                            value: b.branchId,
                            child: Text(b.name,
                                style: const TextStyle(fontSize: 13)),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedBranchId = val;
                      });
                    }
                  },
                  validator: (v) {
                    if (uniqueBranches.isEmpty) {
                      return 'ابتدا شعبه آموزشگاه را تعریف کنید';
                    }
                    if (v == null || v.isEmpty) {
                      return 'انتخاب شعبه الزامی است';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // نام اتاق
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'نام اتاق / سالن *',
                    hintText: 'مثال: اتاق طراحی و نقاشی ۱',
                    prefixIcon: const Icon(Icons.meeting_room, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'نام اتاق الزامی است'
                      : null,
                ),
                const SizedBox(height: 14),

                // ظرفیت اتاق
                TextFormField(
                  controller: _capacityCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'ظرفیت اتاق (نفر) *',
                    hintText: '۱۲',
                    prefixIcon:
                        const Icon(Icons.people_outline, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'ظرفیت الزامی است';
                    if (int.tryParse(v.trim()) == null) return 'عدد نامعتبر است';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // سانس / یادداشت زمان‌بندی
                TextFormField(
                  controller: _timeSlotCtrl,
                  decoration: InputDecoration(
                    labelText: 'توضیحات سانس یا بازه زمانی فعالیت',
                    hintText: 'مثال: ۱۵:۰۰ الی ۱۷:۰۰ یا سانس آزاد',
                    prefixIcon: const Icon(Icons.access_time, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 20),

                // Bottom Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _saveRoom(effectiveBranchId),
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(isEditing
                          ? 'ذخیره تغییرات اتاق'
                          : 'ثبت و تعریف اتاق'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveRoom(String? effectiveBranchId) async {
    if (!_formKey.currentState!.validate()) return;

    final branchIdToSave = effectiveBranchId ?? _selectedBranchId ?? '';
    if (branchIdToSave.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لطفاً یک شعبه را انتخاب کنید'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final controller = ref.read(branchesControllerProvider.notifier);
    final isEditing = widget.roomToEdit != null;
    final cap = int.tryParse(_capacityCtrl.text.trim()) ?? 12;

    if (isEditing) {
      final updated = widget.roomToEdit!.copyWith(
        branchId: branchIdToSave,
        roomName: _nameCtrl.text.trim(),
        capacity: cap,
        timeSlotJalali: _timeSlotCtrl.text.trim().isNotEmpty
            ? _timeSlotCtrl.text.trim()
            : 'سانس آزاد',
        currentClassTitle: _classTitleCtrl.text.trim().isNotEmpty
            ? _classTitleCtrl.text.trim()
            : null,
        instructorName: _instructorCtrl.text.trim().isNotEmpty
            ? _instructorCtrl.text.trim()
            : null,
      );
      await controller.updateRoom(updated);
    } else {
      await controller.createRoom(
        branchId: branchIdToSave,
        roomName: _nameCtrl.text.trim(),
        capacity: cap,
        timeSlotJalali: _timeSlotCtrl.text.trim().isNotEmpty
            ? _timeSlotCtrl.text.trim()
            : 'سانس آزاد',
        currentClassTitle: _classTitleCtrl.text.trim().isNotEmpty
            ? _classTitleCtrl.text.trim()
            : null,
        instructorName: _instructorCtrl.text.trim().isNotEmpty
            ? _instructorCtrl.text.trim()
            : null,
      );
    }

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEditing
              ? 'مشخصات اتاق با موفقیت به‌روزرسانی شد'
              : 'اتاق جدید با موفقیت ایجاد گردید'),
          backgroundColor: const Color(0xFF0D9488),
        ),
      );
    }
  }
}
