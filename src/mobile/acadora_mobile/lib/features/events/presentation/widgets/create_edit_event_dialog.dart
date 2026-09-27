import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';
import '../../../../core/widgets/rich_text_editor.dart';
import '../../data/events_repository.dart';
import '../../application/events_controller.dart';
import '../event_types_management_screen.dart';
import '../../../branches/data/branches_repository.dart';
import '../../../branches/application/branches_controller.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../users/application/user_management_controller.dart';

/// دیالوگ استاندارد، ریسپانسیو و متصل به سرور جهت تعریف یا ویرایش رویدادها و کارگاه‌های آموزشی
class CreateEditEventDialog extends ConsumerStatefulWidget {
  final EventModel? eventToEdit;

  const CreateEditEventDialog({
    super.key,
    this.eventToEdit,
  });

  @override
  ConsumerState<CreateEditEventDialog> createState() =>
      _CreateEditEventDialogState();
}

class _CreateEditEventDialogState extends ConsumerState<CreateEditEventDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _instructorCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _dateCtrl;

  late String _currentDescription;
  late String _selectedTypeCode;
  String? _selectedBranchId;
  RoomScheduleModel? _selectedRoom;

  List<BranchModel> _serverBranches = [];
  List<RoomScheduleModel> _serverRooms = [];
  bool _loadingLocations = false;
  bool _isSubmitting = false;

  int get _currentCapacity =>
      ThousandsSeparatorInputFormatter.toInt(_capacityCtrl.text, 0);

  RoomScheduleModel? get _currentRoom {
    final loc = _locationCtrl.text.trim();
    if (loc.isEmpty) return null;
    if (_selectedRoom != null &&
        (loc == '${_selectedRoom!.roomName} (ظرفیت ${_selectedRoom!.capacity} نفر)' ||
            loc == _selectedRoom!.roomName ||
            loc.startsWith(_selectedRoom!.roomName))) {
      return _selectedRoom;
    }
    for (final r in _serverRooms) {
      if (loc == '${r.roomName} (ظرفیت ${r.capacity} نفر)' ||
          loc == '${r.roomName} (ظرفیت: ${r.capacity} نفر)' ||
          loc == r.roomName ||
          loc.startsWith(r.roomName)) {
        return r;
      }
    }
    return null;
  }

  bool get _hasCapacityMismatch {
    final room = _currentRoom;
    final cap = _currentCapacity;
    return room != null && room.capacity > 0 && cap > 0 && cap > room.capacity;
  }

  void _onCapacityChanged() {
    if (mounted) setState(() {});
  }

  void _onLocationChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final ev = widget.eventToEdit;

    _titleCtrl = TextEditingController(text: ev?.title ?? '');
    _currentDescription = ev?.description ?? '';
    _instructorCtrl = TextEditingController(text: ev?.instructorNames ?? '');
    _locationCtrl = TextEditingController(text: ev?.locationDetails ?? '');
    _locationCtrl.addListener(_onLocationChanged);

    _capacityCtrl = TextEditingController(
      text: JalaliUtils.formatNumber(ev?.capacity ?? 20, persianDigits: false),
    );
    _capacityCtrl.addListener(_onCapacityChanged);

    _durationCtrl = TextEditingController(
      text: (ev?.durationHours ?? 4.0).toString(),
    );
    _priceCtrl = TextEditingController(
      text: JalaliUtils.formatNumber(ev?.ticketPriceTomans ?? 450000,
          persianDigits: false),
    );
    _dateCtrl = TextEditingController(
      text: ev != null
          ? JalaliUtils.toPersianDigits(
              JalaliUtils.formatJalali(ev.startDateTimeUtc))
          : JalaliUtils.toPersianDigits(
              JalaliUtils.formatJalali(DateTime.now().add(const Duration(days: 4)))),
    );

    _selectedBranchId = ev?.branchId;

    // بارگذاری اولیه داده‌های شعب و اتاق‌ها از سرور
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  @override
  void dispose() {
    _capacityCtrl.removeListener(_onCapacityChanged);
    _locationCtrl.removeListener(_onLocationChanged);
    _titleCtrl.dispose();
    _instructorCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _durationCtrl.dispose();
    _priceCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    // بارگذاری لیست اساتید در صورت خالی بودن
    final academicRepo = ref.read(academicRepositoryProvider);
    if (academicRepo.teachers.isEmpty) {
      academicRepo.reload();
    }
    final userMgmt = ref.read(userManagementControllerProvider.notifier);
    if (ref.read(userManagementControllerProvider).users.isEmpty) {
      userMgmt.loadUsers();
    }

    // بارگذاری لیست شعب و اتاق‌های زنده از سرور
    await _fetchServerBranchesAndRooms();
  }

  Future<void> _fetchServerBranchesAndRooms() async {
    if (!mounted) return;
    setState(() => _loadingLocations = true);

    try {
      final branchesRepo = ref.read(branchesRepositoryProvider);
      final branchesRes = await branchesRepo.getBranches();

      if (branchesRes.isSuccess && branchesRes.value.isNotEmpty) {
        _serverBranches = branchesRes.value;
        final allRooms = <RoomScheduleModel>[];

        for (final b in _serverBranches) {
          final roomsRes = await branchesRepo.getRoomSchedules(b.branchId);
          if (roomsRes.isSuccess) {
            allRooms.addAll(roomsRes.value);
          }
        }
        _serverRooms = allRooms;
      } else {
        // Fallback به استیت کنترلر شعب
        final branchesState = ref.read(branchesControllerProvider);
        _serverBranches = branchesState.branches;
        _serverRooms = branchesState.roomSchedules;
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _loadingLocations = false);
    }
  }

  List<TeacherItem> _getCombinedTeachers() {
    final academicTeachers = ref.watch(academicRepositoryProvider).teachers;
    final userTeachers = ref
        .watch(userManagementControllerProvider)
        .users
        .where((u) =>
            u.role.toLowerCase() == 'teacher' ||
            u.role.toLowerCase() == 'instructor')
        .map((u) => TeacherItem(
              id: u.userId,
              fullName: u.fullName,
              mobile: u.phoneNumber,
              skills: 'مدرس رسمی',
            ));

    final combined = <TeacherItem>[];
    final seenNames = <String>{};

    for (final t in [...academicTeachers, ...userTeachers]) {
      final clean = t.fullName.trim();
      if (clean.isNotEmpty && !seenNames.contains(clean.toLowerCase())) {
        seenNames.add(clean.toLowerCase());
        combined.add(t);
      }
    }
    return combined;
  }

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF0D9488);
    try {
      final buffer = StringBuffer();
      if (hex.length == 6 || hex.length == 7) buffer.write('ff');
      buffer.write(hex.replaceFirst('#', ''));
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return const Color(0xFF0D9488);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.eventToEdit != null;
    final availableEventTypes = ref
        .watch(eventsControllerProvider)
        .eventTypes
        .where((t) => t.isActive)
        .toList();

    // تعیین نوع انتخاب‌شده
    if (widget.eventToEdit != null) {
      final match = availableEventTypes.firstWhere(
        (t) =>
            t.code.toLowerCase() == widget.eventToEdit!.type.toLowerCase() ||
            t.name == widget.eventToEdit!.type ||
            t.name == widget.eventToEdit!.typePersian,
        orElse: () => availableEventTypes.isNotEmpty
            ? availableEventTypes.first
            : EventTypeModel(id: '1', name: 'ورکشاپ آموزشی', code: 'workshop'),
      );
      _selectedTypeCode = match.code;
    } else {
      _selectedTypeCode = availableEventTypes.isNotEmpty
          ? availableEventTypes.first.code
          : 'workshop';
    }

    final combinedTeachers = _getCombinedTeachers();
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = min(screenWidth * 0.95, 620.0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        child: Column(
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isEditing ? Icons.edit_calendar : Icons.add_circle_outline,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEditing
                          ? 'ویرایش مشخصات کارگاه / رویداد'
                          : 'تعریف رویداد / کارگاه جدید',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'بستن',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // عنوان رویداد
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'عنوان کارگاه / رویداد *',
                        prefixIcon: const Icon(Icons.title, color: Color(0xFF0D9488)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // نوع رویداد
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: availableEventTypes.any((t) => t.code == _selectedTypeCode)
                          ? _selectedTypeCode
                          : (availableEventTypes.isNotEmpty ? availableEventTypes.first.code : null),
                      decoration: InputDecoration(
                        labelText: 'نوع رویداد',
                        prefixIcon: const Icon(Icons.category_outlined, color: Color(0xFF0D9488)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.settings_outlined, size: 18, color: Color(0xFF0D9488)),
                          tooltip: 'مدیریت انواع رویداد',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const EventTypesManagementScreen()),
                            );
                          },
                        ),
                      ),
                      items: availableEventTypes.map((t) {
                        final tColor = _parseColor(t.colorHex);
                        return DropdownMenuItem<String>(
                          value: t.code,
                          child: Row(
                            children: [
                              CircleAvatar(radius: 5, backgroundColor: tColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(t.name, overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedTypeCode = val);
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    // ظرفیت و مدت زمان
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _capacityCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsSeparatorInputFormatter()],
                            decoration: InputDecoration(
                              labelText: 'تعداد نفرات (ظرفیت) *',
                              prefixIcon: const Icon(Icons.people_outline),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              errorText: _hasCapacityMismatch
                                  ? 'بیشتر از ظرفیت اتاق (${_currentRoom!.capacity} نفر)'
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _durationCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'مدت زمان (ساعت) *',
                              prefixIcon: const Icon(Icons.timer_outlined),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // شهریه و قیمت بلیت
                    TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      decoration: InputDecoration(
                        labelText: 'شهریه / قیمت بلیت (تومان) *',
                        prefixIcon: const Icon(Icons.monetization_on_outlined, color: Color(0xFF0D9488)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // تاریخ برگزاری شمسی
                    TextField(
                      controller: _dateCtrl,
                      decoration: InputDecoration(
                        labelText: 'تاریخ برگزاری رویداد (شمسی) *',
                        hintText: 'مثال: ۱۴۰۵/۰۲/۱۵',
                        prefixIcon: const Icon(Icons.calendar_today, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.calendar_month, color: Color(0xFF0D9488)),
                          tooltip: 'انتخاب از تقویم شمسی',
                          onPressed: () async {
                            final picked = await JalaliUtils.showJalaliDatePicker(
                              context,
                              initialDate: _dateCtrl.text,
                            );
                            if (picked != null) {
                              setState(() => _dateCtrl.text = picked);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // انتخاب اساتید از لیست اساتید تعریف‌شده در سرور
                    TextField(
                      controller: _instructorCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام اساتید / مدرسان *',
                        hintText: 'انتخاب از لیست یا درج نام استاد',
                        prefixIcon: const Icon(Icons.person_pin_outlined, color: Color(0xFF0D9488)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        suffixIcon: PopupMenuButton<String>(
                          icon: const Icon(Icons.arrow_drop_down_circle_outlined, color: Color(0xFF0D9488)),
                          tooltip: 'انتخاب از اساتید ثبت‌شده در سامانه',
                          onSelected: (teacherName) {
                            setState(() {
                              final current = _instructorCtrl.text.trim();
                              if (current.isEmpty) {
                                _instructorCtrl.text = teacherName;
                              } else if (!current.contains(teacherName)) {
                                _instructorCtrl.text = '$current، $teacherName';
                              }
                            });
                          },
                          itemBuilder: (ctx) {
                            if (combinedTeachers.isEmpty) {
                              return [
                                const PopupMenuItem<String>(
                                  enabled: false,
                                  child: Text('استادی یافت نشد', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                ),
                              ];
                            }
                            return combinedTeachers.map((t) {
                              return PopupMenuItem<String>(
                                value: t.fullName,
                                child: Row(
                                  children: [
                                    const Icon(Icons.person, size: 16, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${t.fullName} (${t.skills ?? "مدرس تخصصی"})',
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // انتخاب محل برگزاری از شعب و اتاق‌های تعریف‌شده در سرور
                    TextField(
                      controller: _locationCtrl,
                      decoration: InputDecoration(
                        labelText: 'محل برگزاری (اتاق / شعبه / لینک)',
                        hintText: 'انتخاب از شعب و اتاق‌های سرور یا ثبت دستی',
                        prefixIcon: Icon(
                          _hasCapacityMismatch
                              ? Icons.warning_amber_rounded
                              : Icons.place_outlined,
                          color: _hasCapacityMismatch
                              ? Colors.red.shade700
                              : const Color(0xFF0D9488),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        errorText: _hasCapacityMismatch
                            ? 'ظرفیت اتاق (${_currentRoom!.capacity} نفر) کمتر از ظرفیت کارگاه ($_currentCapacity نفر) است'
                            : null,
                        suffixIcon: _loadingLocations
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            : PopupMenuButton<String>(
                                icon: const Icon(Icons.room_outlined, color: Color(0xFF0D9488)),
                                tooltip: 'انتخاب از شعب و اتاق‌های سرور',
                                onSelected: (loc) {
                                  setState(() {
                                    _locationCtrl.text = loc;
                                    final room = _serverRooms.where((r) =>
                                        loc == '${r.roomName} (ظرفیت ${r.capacity} نفر)' ||
                                        loc == r.roomName).firstOrNull;
                                    if (room != null) {
                                      _selectedRoom = room;
                                      _selectedBranchId = room.branchId;
                                      if (room.capacity > 0 &&
                                          _currentCapacity > 0 &&
                                          room.capacity < _currentCapacity) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'هشدار: ظرفیت اتاق «${room.roomName}» (${room.capacity} نفر) کمتر از ظرفیت کارگاه ($_currentCapacity نفر) است.',
                                            ),
                                            backgroundColor: Colors.orange.shade800,
                                            duration: const Duration(seconds: 4),
                                          ),
                                        );
                                      }
                                    } else {
                                      final branch = _serverBranches
                                          .where((b) => loc == 'شعبه ${b.name}')
                                          .firstOrNull;
                                      if (branch != null) {
                                        _selectedBranchId = branch.branchId;
                                      }
                                      _selectedRoom = null;
                                    }
                                  });
                                },
                                itemBuilder: (ctx) => [
                                  // گزینه رویداد آنلاین
                                  const PopupMenuItem<String>(
                                    value: 'بستر آنلاین / کلاس مجازی (لینک اختصاصی)',
                                    child: Row(
                                      children: [
                                        Icon(Icons.videocam_outlined, size: 16, color: Color(0xFF0D9488)),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text('بستر آنلاین / وبینار مجازی',
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                              overflow: TextOverflow.ellipsis),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // لیست شعب سرور
                                  if (_serverBranches.isNotEmpty) ...[
                                    const PopupMenuItem<String>(
                                      enabled: false,
                                      height: 28,
                                      child: Text(
                                        '─── شعب آکادمی (ثبت‌شده در سرور) ───',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                    ),
                                    ..._serverBranches.map((b) => PopupMenuItem<String>(
                                          value: 'شعبه ${b.name}',
                                          child: Row(
                                            children: [
                                              const Icon(Icons.domain, size: 16, color: Color(0xFF0F766E)),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'شعبه ${b.name}${b.address.isNotEmpty ? " (${b.address})" : ""}',
                                                  style: const TextStyle(fontSize: 13),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        )),
                                  ],

                                  // لیست اتاق‌ها و کارگاه‌های سرور
                                  if (_serverRooms.isNotEmpty) ...[
                                    const PopupMenuItem<String>(
                                      enabled: false,
                                      height: 28,
                                      child: Text(
                                        '─── اتاق‌ها و کارگاه‌های آموزشی (سرور) ───',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                    ),
                                    ..._serverRooms.map((r) {
                                      final isInsuff = r.capacity > 0 &&
                                          _currentCapacity > 0 &&
                                          r.capacity < _currentCapacity;
                                      return PopupMenuItem<String>(
                                        value: '${r.roomName} (ظرفیت ${r.capacity} نفر)',
                                        child: Row(
                                          children: [
                                            Icon(Icons.meeting_room,
                                                size: 16,
                                                color: isInsuff
                                                    ? Colors.red.shade700
                                                    : const Color(0xFF0D9488)),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '${r.roomName} (ظرفیت ${r.capacity} نفر)',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: isInsuff
                                                      ? Colors.red.shade700
                                                      : null,
                                                  fontWeight: isInsuff
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (isInsuff)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 4),
                                                child: Tooltip(
                                                  message: 'ظرفیت اتاق کمتر از کارگاه است',
                                                  child: Icon(
                                                    Icons.warning_amber_rounded,
                                                    size: 16,
                                                    color: Colors.red.shade700,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ],
                              ),
                      ),
                    ),
                    if (_hasCapacityMismatch)
                      Container(
                        margin: const EdgeInsets.only(top: 8, bottom: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded,
                                color: Colors.red.shade800, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'هشدار گنجایش: ظرفیت اتاق انتخابی «${_currentRoom!.roomName}» (${_currentRoom!.capacity} نفر) کمتر از ظرفیت کارگاه ($_currentCapacity نفر) است. لطفاً اتاقی با گنجایش مناسب انتخاب کنید یا ظرفیت کارگاه را کاهش دهید.',
                                style: TextStyle(
                                  color: Colors.red.shade900,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 18),

                    // توضیحات و سرفصل‌ها با استفاده از ویرایشگر متن غنی (Quill Rich Text)
                    AppRichTextEditor(
                      initialContent: _currentDescription,
                      labelText: 'توضیحات و سرفصل‌های کارگاه (Rich Text)',
                      hintText: 'شرح اهداف، سرفصل‌ها، پیش‌نیازها و لوازم مورد نیاز کارگاه...',
                      minHeight: 140,
                      onChanged: (val) {
                        _currentDescription = val;
                      },
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1),

            // Actions Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                    child: const Text('انصراف'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _saveEvent,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(isEditing ? Icons.save : Icons.check),
                    label: Text(isEditing ? 'ذخیره تغییرات' : 'ایجاد کارگاه'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveEvent() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('عنوان کارگاه الزامی است')),
      );
      return;
    }

    final capacity =
        ThousandsSeparatorInputFormatter.toInt(_capacityCtrl.text, 20);
    if (capacity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ظرفیت کارگاه باید بزرگتر از صفر باشد')),
      );
      return;
    }

    final room = _currentRoom;
    if (room != null && room.capacity > 0 && capacity > room.capacity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خطای گنجایش: ظرفیت اتاق انتخابی «${room.roomName}» (${room.capacity} نفر) کمتر از ظرفیت کارگاه ($capacity نفر) است. لطفاً اتاق بزرگ‌تری انتخاب فرمایید یا ظرفیت کارگاه را کاهش دهید.',
          ),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final durationHours = double.tryParse(_durationCtrl.text.trim()) ?? 4.0;
    final priceTomans =
        ThousandsSeparatorInputFormatter.toInt(_priceCtrl.text, 0);
    final instructors = _instructorCtrl.text.trim();
    final location = _locationCtrl.text.trim();
    final description = _currentDescription.trim();

    DateTime start;
    try {
      final clean = JalaliUtils.toEnglishDigits(_dateCtrl.text.trim());
      final parts = clean.split(RegExp(r'[/\\-]'));
      if (parts.length == 3) {
        final y = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        final d = int.parse(parts[2]);
        start = Jalali(y, m, d, 16, 0).toDateTime();
      } else {
        start = DateTime.now().add(const Duration(days: 4));
      }
    } catch (_) {
      start = DateTime.now().add(const Duration(days: 4));
    }
    final end = start.add(Duration(minutes: (durationHours * 60).round()));

    final typeInt = _selectedTypeCode == 'seminar'
        ? 2
        : _selectedTypeCode == 'exhibition'
            ? 3
            : _selectedTypeCode == 'competition'
                ? 4
                : 1;

    final controller = ref.read(eventsControllerProvider.notifier);

    if (widget.eventToEdit != null) {
      final res = await controller.updateEvent(
        id: widget.eventToEdit!.id,
        title: title,
        description: description,
        type: _selectedTypeCode,
        typeInt: typeInt,
        startDateTimeUtc: start.toUtc(),
        endDateTimeUtc: end.toUtc(),
        capacity: capacity,
        ticketPriceTomans: priceTomans,
        instructorNames: instructors,
        locationDetails: location,
        branchId: _selectedBranchId,
      );

      if (mounted) {
        setState(() => _isSubmitting = false);
        if (res.isSuccess) {
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.isSuccess
                ? 'کارگاه با موفقیت به‌روزرسانی شد'
                : 'خطا: ${res.error.message}'),
            backgroundColor: res.isSuccess ? Colors.green : Colors.red,
          ),
        );
      }
    } else {
      final res = await controller.createEvent(
        title: title,
        description: description,
        type: _selectedTypeCode,
        typeInt: typeInt,
        startDateTimeUtc: start.toUtc(),
        endDateTimeUtc: end.toUtc(),
        capacity: capacity,
        ticketPriceTomans: priceTomans,
        instructorNames: instructors,
        locationDetails: location,
        branchId: _selectedBranchId,
      );

      if (mounted) {
        setState(() => _isSubmitting = false);
        if (res.isSuccess) {
          Navigator.pop(context);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.isSuccess
                ? 'کارگاه جدید با موفقیت ایجاد شد'
                : 'خطا: ${res.error.message}'),
            backgroundColor: res.isSuccess ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }
}
