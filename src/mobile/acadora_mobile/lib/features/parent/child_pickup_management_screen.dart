import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class AuthorizedPickupModel {
  final String id;
  final String fullName;
  final String nationalCode;
  final String phoneNumber;
  final String relationship;
  final String? photoUrl;
  final bool isActive;
  final String? notes;

  AuthorizedPickupModel({
    required this.id,
    required this.fullName,
    required this.nationalCode,
    required this.phoneNumber,
    required this.relationship,
    this.photoUrl,
    this.isActive = true,
    this.notes,
  });
}

class AuthorizedPersonsNotifier
    extends StateNotifier<List<AuthorizedPickupModel>> {
  AuthorizedPersonsNotifier(super.initial);

  void addPerson(AuthorizedPickupModel person) {
    state = [...state, person];
  }

  void setPersons(List<AuthorizedPickupModel> persons) {
    state = persons;
  }

  void toggleStatus(String id, bool val) {
    state = state.map((p) {
      if (p.id == id) {
        return AuthorizedPickupModel(
          id: p.id,
          fullName: p.fullName,
          nationalCode: p.nationalCode,
          phoneNumber: p.phoneNumber,
          relationship: p.relationship,
          photoUrl: p.photoUrl,
          isActive: val,
          notes: p.notes,
        );
      }
      return p;
    }).toList();
  }
}

final authorizedPersonsProvider = StateNotifierProvider.autoDispose<
    AuthorizedPersonsNotifier, List<AuthorizedPickupModel>>((ref) {
  return AuthorizedPersonsNotifier([
    AuthorizedPickupModel(
      id: 'p-1',
      fullName: 'زهرا رضایی',
      nationalCode: '0019876543',
      phoneNumber: '09121234567',
      relationship: 'مادر',
      isActive: true,
    ),
    AuthorizedPickupModel(
      id: 'p-2',
      fullName: 'حسین بهتویی',
      nationalCode: '0012345678',
      phoneNumber: '09127654321',
      relationship: 'پدر',
      isActive: true,
    ),
    AuthorizedPickupModel(
      id: 'p-3',
      fullName: 'محمود احمدی',
      nationalCode: '0034567890',
      phoneNumber: '09351112233',
      relationship: 'راننده سرویس',
      isActive: false,
      notes: 'مجاز فقط روزهای سه‌شنبه',
    ),
  ]);
});

class ChildPickupManagementScreen extends ConsumerStatefulWidget {
  final String studentName;
  final List<AuthorizedPickupModel>? initialPersons;
  final Function(AuthorizedPickupModel person)? onAddPerson;
  final Function(String personId, bool active)? onToggleStatus;

  const ChildPickupManagementScreen({
    super.key,
    this.studentName = 'آرتین بهتویی',
    this.initialPersons,
    this.onAddPerson,
    this.onToggleStatus,
  });

  @override
  ConsumerState<ChildPickupManagementScreen> createState() =>
      _ChildPickupManagementScreenState();
}

class _ChildPickupManagementScreenState
    extends ConsumerState<ChildPickupManagementScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.initialPersons != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(authorizedPersonsProvider.notifier).setPersons(widget.initialPersons!);
      });
    }
  }

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    final nationalCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final relationCtrl = TextEditingController(text: 'بستگان');
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('افزودن فرد مجاز به تحویل کودک'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'نام و نام خانوادگی')),
              TextField(
                  controller: nationalCtrl,
                  decoration: const InputDecoration(labelText: 'کد ملی')),
              TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'شماره تماس'),
                  keyboardType: TextInputType.phone),
              TextField(
                  controller: relationCtrl,
                  decoration: const InputDecoration(
                      labelText: 'نسبت با کودک (پدر/مادر/سرویس/...)')),
              TextField(
                  controller: notesCtrl,
                  decoration:
                      const InputDecoration(labelText: 'یادداشت یا شرایط خاص')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('لطفاً نام و نام خانوادگی را وارد کنید')),
                );
                return;
              }
              if (!JalaliUtils.isValidIranianMobile(phoneCtrl.text)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              if (nationalCtrl.text.trim().isNotEmpty &&
                  !JalaliUtils.isValidIranianNationalCode(nationalCtrl.text)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'کد ملی وارد شده نامعتبر است (باید ۱۰ رقم و بر مبنای الگوریتم ثبت احوال باشد)'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              final newPerson = AuthorizedPickupModel(
                id: 'p-${DateTime.now().millisecondsSinceEpoch}',
                fullName: nameCtrl.text.trim(),
                nationalCode: nationalCtrl.text.trim(),
                phoneNumber: phoneCtrl.text.trim(),
                relationship: relationCtrl.text.trim(),
                notes: notesCtrl.text.trim().isEmpty
                    ? null
                    : notesCtrl.text.trim(),
                isActive: true,
              );
              ref.read(authorizedPersonsProvider.notifier).addPerson(newPerson);
              widget.onAddPerson?.call(newPerson);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      '«${newPerson.fullName}» به لیست افراد مجاز اضافه شد.'),
                  backgroundColor: AcadoraTheme.successColor,
                ),
              );
            },
            child: const Text('ثبت شخص مجاز'),
          ),
        ],
      ),
    );
  }

  void _showPickupPassSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_scanner, color: AcadoraTheme.primary),
                SizedBox(width: 8),
                Text('مجوز الکترونیکی تحویل کودک',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            Text('فرزند: ${widget.studentName}',
                style: const TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 16),
            // Simulated QR pass
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AcadoraTheme.primary, width: 2),
              ),
              child: const Center(
                child: Icon(Icons.qr_code_2,
                    size: 120, color: AcadoraTheme.primaryDark),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AcadoraTheme.accent.withAlpha(30),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'رمز امنیتی گیت: ${JalaliUtils.toPersianDigits('8492')}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AcadoraTheme.accent),
              ),
            ),
            const SizedBox(height: 8),
            const Text('این بارکد را به متصدی خروج آموزشگاه نشان دهید.',
                style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persons = ref.watch(authorizedPersonsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت تحویل کودک و اشخاص مجاز'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code),
            tooltip: 'کارت مجوز تحویل کودک',
            onPressed: _showPickupPassSheet,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Notice Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AcadoraTheme.primary.withAlpha(20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AcadoraTheme.primary.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.security,
                      color: AcadoraTheme.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('امنیت تحویل: ${widget.studentName}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 2),
                        const Text(
                          'کودک شما فقط و فقط به افراد فعال در این لیست و با احراز هویت تحویل داده می‌شود.',
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('اشخاص دارای مجوز تحویل',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                TextButton.icon(
                  onPressed: _showAddDialog,
                  icon: const Icon(Icons.person_add, size: 18),
                  label: const Text('افزودن شخص جدید'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // List of Persons
            ...persons.map((person) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: person.isActive
                        ? AcadoraTheme.primary.withAlpha(80)
                        : Colors.grey.withAlpha(60),
                  ),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        person.isActive ? AcadoraTheme.primary : Colors.grey,
                    child: Text(
                      person.relationship.isNotEmpty
                          ? person.relationship[0]
                          : 'ف',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(person.fullName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: person.isActive
                              ? AcadoraTheme.primary.withAlpha(30)
                              : Colors.grey.withAlpha(30),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          person.relationship,
                          style: TextStyle(
                              fontSize: 11,
                              color: person.isActive
                                  ? AcadoraTheme.primaryDark
                                  : Colors.grey[700]),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    'شماره تماس: ${JalaliUtils.toPersianDigits(person.phoneNumber)}${person.notes != null ? " | ${person.notes}" : ""}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Switch(
                    value: person.isActive,
                    activeColor: AcadoraTheme.primary,
                    onChanged: (val) {
                      ref
                          .read(authorizedPersonsProvider.notifier)
                          .toggleStatus(person.id, val);
                      widget.onToggleStatus?.call(person.id, val);
                    },
                  ),
                ),
              );
            }),

            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _showPickupPassSheet,
              icon: const Icon(Icons.qr_code_2),
              label: const Text('نمایش بارکد و رمز تحویل فرزند امروز'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }
}
