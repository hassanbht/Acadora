import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/jalali_utils.dart';
import '../application/person_directory_controller.dart';
import '../data/person_repository.dart';
import 'person_edit_dialog.dart';

class PersonDirectoryScreen extends ConsumerStatefulWidget {
  const PersonDirectoryScreen({super.key, this.initialRegisteredOnly = false});

  final bool initialRegisteredOnly;

  static Future<void> open(BuildContext context, {bool registeredOnly = false}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PersonDirectoryScreen(initialRegisteredOnly: registeredOnly),
      ),
    );
  }

  @override
  ConsumerState<PersonDirectoryScreen> createState() => _PersonDirectoryScreenState();
}

class _PersonDirectoryScreenState extends ConsumerState<PersonDirectoryScreen> {
  final _searchController = TextEditingController();

  // Filters: null = all, or Student, Guardian, Teacher, Staff
  String? _selectedType;
  late bool _registeredOnly;

  @override
  void initState() {
    super.initState();
    _registeredOnly = widget.initialRegisteredOnly;
    Future.microtask(() {
      ref.read(personDirectoryControllerProvider.notifier).load(
            registeredOnly: _registeredOnly,
          );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    ref.read(personDirectoryControllerProvider.notifier).load(
          query: query,
          type: _selectedType,
          registeredOnly: _registeredOnly,
        );
  }

  void _onTypeFilterChanged(String? type, {bool registeredOnly = false}) {
    setState(() {
      _selectedType = type;
      _registeredOnly = registeredOnly;
    });
    ref.read(personDirectoryControllerProvider.notifier).load(
          type: type,
          clearType: type == null,
          registeredOnly: registeredOnly,
          query: _searchController.text.trim(),
        );
  }

  String _typeLabel(String type) {
    return switch (type.toLowerCase()) {
      'student' => 'هنرجو',
      'guardian' => 'ولی / سرپرست',
      'teacher' => 'استاد / مدرس',
      'staff' => 'کادر و پرسنل',
      _ => type,
    };
  }

  Color _typeColor(String type, BuildContext context) {
    return switch (type.toLowerCase()) {
      'student' => Colors.teal,
      'guardian' => Colors.purple,
      'teacher' => Colors.indigo,
      'staff' => Colors.orange.shade800,
      _ => Theme.of(context).colorScheme.primary,
    };
  }

  IconData _typeIcon(String type) {
    return switch (type.toLowerCase()) {
      'student' => Icons.school_outlined,
      'guardian' => Icons.family_restroom_outlined,
      'teacher' => Icons.psychology_outlined,
      'staff' => Icons.badge_outlined,
      _ => Icons.person_outline,
    };
  }

  void _showDetailSheet(BuildContext context, PersonListItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _PersonDetailSheet(
        personId: item.id,
        onEdited: () => ref.read(personDirectoryControllerProvider.notifier).refresh(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(personDirectoryControllerProvider);
    final controller = ref.read(personDirectoryControllerProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_registeredOnly ? 'هنرجویان ثبت‌نام‌شده' : 'بانک اطلاعات اشخاص (Person)'),
        actions: [
          IconButton(
            tooltip: 'تازه‌سازی',
            icon: const Icon(Icons.refresh),
            onPressed: controller.refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'جستجوی نام، کدملی، شماره همراه، شماره هنرجویی...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearch('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onSubmitted: _onSearch,
            ),
          ),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('همه اشخاص'),
                  selected: _selectedType == null && !_registeredOnly,
                  onSelected: (_) => _onTypeFilterChanged(null, registeredOnly: false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.how_to_reg, size: 16),
                  label: const Text('ثبت‌نام‌شده‌ها'),
                  selected: _registeredOnly,
                  onSelected: (_) => _onTypeFilterChanged('Student', registeredOnly: true),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.school, size: 16),
                  label: const Text('هنرجویان'),
                  selected: _selectedType == 'Student' && !_registeredOnly,
                  onSelected: (_) => _onTypeFilterChanged('Student', registeredOnly: false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.family_restroom, size: 16),
                  label: const Text('اولیا و سرپرستان'),
                  selected: _selectedType == 'Guardian',
                  onSelected: (_) => _onTypeFilterChanged('Guardian', registeredOnly: false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.psychology, size: 16),
                  label: const Text('اساتید'),
                  selected: _selectedType == 'Teacher',
                  onSelected: (_) => _onTypeFilterChanged('Teacher', registeredOnly: false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: const Icon(Icons.badge, size: 16),
                  label: const Text('پرسنل'),
                  selected: _selectedType == 'Staff',
                  onSelected: (_) => _onTypeFilterChanged('Staff', registeredOnly: false),
                ),
              ],
            ),
          ),

          // Total Count Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'تعداد کل: ${JalaliUtils.toPersianDigits(state.total.toString())} نفر',
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
            ),
          ),

          if (state.error != null)
            MaterialBanner(
              content: Text(state.error!.message),
              backgroundColor: Colors.red.shade50,
              actions: [
                TextButton(
                  onPressed: controller.refresh,
                  child: const Text('تلاش مجدد'),
                ),
              ],
            ),

          // List or Empty
          Expanded(
            child: state.loading && state.items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_search_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text(
                              'شخصی با مشخصات مورد نظر یافت نشد.',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: controller.refresh,
                        child: ListView.builder(
                          itemCount: state.items.length + (state.hasMore ? 1 : 0),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          itemBuilder: (context, i) {
                            if (i == state.items.length) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: state.loading
                                      ? const CircularProgressIndicator()
                                      : TextButton(
                                          onPressed: controller.loadMore,
                                          child: const Text('نمایش بیشتر'),
                                        ),
                                ),
                              );
                            }

                            final item = state.items[i];
                            final color = _typeColor(item.type, context);

                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: color.withOpacity(0.12),
                                  child: Icon(_typeIcon(item.type), color: color, size: 22),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.fullName,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _typeLabel(item.type),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        if (item.mobile != null && item.mobile!.isNotEmpty) ...[
                                          const Icon(Icons.phone_android, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(
                                            JalaliUtils.toPersianDigits(item.mobile!),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          const SizedBox(width: 12),
                                        ],
                                        if (item.nationalCodeLast4 != null) ...[
                                          const Icon(Icons.credit_card, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(
                                            'کد ملی: ...${JalaliUtils.toPersianDigits(item.nationalCodeLast4!)}',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (item.studentNumber != null || item.registrationCount > 0) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          if (item.studentNumber != null) ...[
                                            Text(
                                              'شماره هنرجو: ${item.studentNumber}',
                                              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                            ),
                                            const SizedBox(width: 12),
                                          ],
                                          if (item.registrationCount > 0)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: Colors.green.shade50,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.green.shade300),
                                              ),
                                              child: Text(
                                                '${JalaliUtils.toPersianDigits(item.registrationCount.toString())} ثبت‌نام',
                                                style: TextStyle(fontSize: 10, color: Colors.green.shade800),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'ویرایش شخص',
                                  onPressed: () async {
                                    final edited = await PersonEditDialog.show(context, item.id);
                                    if (edited == true) {
                                      controller.refresh();
                                    }
                                  },
                                ),
                                onTap: () => _showDetailSheet(context, item),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _PersonDetailSheet extends ConsumerWidget {
  const _PersonDetailSheet({required this.personId, required this.onEdited});

  final String personId;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(personDetailControllerProvider(personId));
    final detail = state.detail;
    final theme = Theme.of(context);

    if (state.loading && detail == null) {
      return const SizedBox(
        height: 250,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (detail == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('خطا در دریافت پرونده شخص'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.read(personDetailControllerProvider(personId).notifier).load(),
              child: const Text('تلاش مجدد'),
            ),
          ],
        ),
      );
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  detail.firstName.isNotEmpty ? detail.firstName.characters.first : '؟',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.fullName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'نوع شخص: ${detail.type}${detail.studentNumber != null ? ' (کد: ${detail.studentNumber})' : ''}',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              if (detail.canEdit)
                FilledButton.tonalIcon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final edited = await PersonEditDialog.show(context, personId);
                    if (edited == true) {
                      onEdited();
                    }
                  },
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('ویرایش'),
                ),
            ],
          ),
          const Divider(height: 28),

          // Identity and Contact Details
          _itemTile(Icons.credit_card, 'کد ملی', detail.nationalCode != null ? JalaliUtils.toPersianDigits(detail.nationalCode!) : 'ثبت نشده'),
          _itemTile(Icons.phone_iphone, 'شماره همراه', detail.mobile != null ? JalaliUtils.toPersianDigits(detail.mobile!) : 'ثبت نشده'),
          _itemTile(
            Icons.cake_outlined,
            'تاریخ تولد',
            detail.birthDateUtc != null
                ? JalaliUtils.formatJalali(DateTime.tryParse(detail.birthDateUtc!)?.toLocal() ?? DateTime.now())
                : 'ثبت نشده',
          ),
          _itemTile(Icons.alternate_email, 'ایمیل', detail.email ?? 'ثبت نشده'),
          _itemTile(Icons.contact_phone, 'تماس اضطراری', detail.emergencyContact ?? 'ثبت نشده'),
          _itemTile(Icons.location_on_outlined, 'آدرس', detail.address ?? 'ثبت نشده'),
          if (detail.loginUsername != null)
            _itemTile(Icons.account_circle_outlined, 'نام کاربری ورود', detail.loginUsername!),

          // Family Relatives
          if (detail.relatives.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('بستگان و اعضای متصل خانواده:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            for (final rel in detail.relatives)
              ListTile(
                dense: true,
                leading: const Icon(Icons.family_restroom, size: 20),
                title: Text(rel.fullName),
                subtitle: Text('نسبت: ${rel.relationship} (${rel.type})'),
              ),
          ],

          // Registrations
          if (detail.registrations.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('سوابق ثبت‌نام در دوره‌ها:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            for (final reg in detail.registrations)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  dense: true,
                  title: Text('${reg.courseTitle} — ${reg.classTitle}'),
                  subtitle: Text('شماره پرونده: ${reg.registrationNumber}'),
                  trailing: Chip(
                    label: Text(reg.status, style: const TextStyle(fontSize: 11)),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _itemTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade600),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
