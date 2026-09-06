import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PosTerminalModel {
  final String id;
  final String title;
  final String bankName;
  final String merchantId;
  final String terminalId;
  final String branchName;
  final String accountNumber;
  final bool isActive;

  const PosTerminalModel({
    required this.id,
    required this.title,
    required this.bankName,
    required this.merchantId,
    required this.terminalId,
    required this.branchName,
    required this.accountNumber,
    this.isActive = true,
  });

  PosTerminalModel copyWith({
    String? id,
    String? title,
    String? bankName,
    String? merchantId,
    String? terminalId,
    String? branchName,
    String? accountNumber,
    bool? isActive,
  }) {
    return PosTerminalModel(
      id: id ?? this.id,
      title: title ?? this.title,
      bankName: bankName ?? this.bankName,
      merchantId: merchantId ?? this.merchantId,
      terminalId: terminalId ?? this.terminalId,
      branchName: branchName ?? this.branchName,
      accountNumber: accountNumber ?? this.accountNumber,
      isActive: isActive ?? this.isActive,
    );
  }
}

class PosTerminalsNotifier extends StateNotifier<List<PosTerminalModel>> {
  PosTerminalsNotifier()
      : super([
          const PosTerminalModel(
            id: 'pos-01',
            title: 'کارتخوان شماره ۱ پذیرش مرکزی',
            bankName: 'بانک ملت',
            merchantId: '6940381',
            terminalId: '88492011',
            branchName: 'شعبه مرکزی',
            accountNumber: 'IR880120000000019284729101',
            isActive: true,
          ),
          const PosTerminalModel(
            id: 'pos-02',
            title: 'کارتخوان شماره ۲ بوفه و فروشگاه اموال',
            bankName: 'بانک سامان',
            merchantId: '4410294',
            terminalId: '77291044',
            branchName: 'شعبه مرکزی',
            accountNumber: 'IR440560000000028471029402',
            isActive: true,
          ),
          const PosTerminalModel(
            id: 'pos-03',
            title: 'کارتخوان اتاق تجریش',
            bankName: 'بانک ملی',
            merchantId: '9920194',
            terminalId: '33104928',
            branchName: 'شعبه تجریش',
            accountNumber: 'IR120170000000039284710403',
            isActive: true,
          ),
        ]);

  void addPos(PosTerminalModel pos) {
    state = [pos, ...state];
  }

  void updatePos(PosTerminalModel updated) {
    state = state.map((p) => p.id == updated.id ? updated : p).toList();
  }

  void deletePos(String id) {
    state = state.where((p) => p.id != id).toList();
  }

  void toggleStatus(String id) {
    state = state.map((p) {
      if (p.id == id) {
        return p.copyWith(isActive: !p.isActive);
      }
      return p;
    }).toList();
  }
}

final posTerminalsProvider =
    StateNotifierProvider<PosTerminalsNotifier, List<PosTerminalModel>>((ref) {
  return PosTerminalsNotifier();
});

final posSelectedBranchProvider = StateProvider.autoDispose<String>((ref) => 'همه شعب');
final posSearchQueryProvider = StateProvider.autoDispose<String>((ref) => '');

class PosTerminalManagementScreen extends ConsumerStatefulWidget {
  const PosTerminalManagementScreen({super.key});

  @override
  ConsumerState<PosTerminalManagementScreen> createState() =>
      _PosTerminalManagementScreenState();
}

class _PosTerminalManagementScreenState
    extends ConsumerState<PosTerminalManagementScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddOrEditPosDialog({PosTerminalModel? posToEdit}) {
    final isEditing = posToEdit != null;
    final formKey = GlobalKey<FormState>();

    final titleCtrl = TextEditingController(text: posToEdit?.title ?? '');
    final bankCtrl =
        TextEditingController(text: posToEdit?.bankName ?? 'بانک ملت');
    final merchantCtrl =
        TextEditingController(text: posToEdit?.merchantId ?? '');
    final terminalCtrl =
        TextEditingController(text: posToEdit?.terminalId ?? '');
    final branchCtrl =
        TextEditingController(text: posToEdit?.branchName ?? 'شعبه مرکزی');
    final accountCtrl =
        TextEditingController(text: posToEdit?.accountNumber ?? '');
    bool isActive = posToEdit?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing
                      ? Icons.edit_attributes_outlined
                      : Icons.point_of_sale_outlined,
                  color: const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Text(
                  isEditing
                      ? 'ویرایش پایانه فروشگاهی (POS)'
                      : 'تعریف پایانه فروشگاهی (POS) جدید',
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
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'عنوان کارتخوان / پایانه *',
                        hintText: 'مثال: کارتخوان صندوق پذیرش',
                        prefixIcon: const Icon(Icons.credit_card),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'عنوان پایانه الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: [
                        'بانک ملت',
                        'بانک سامان',
                        'بانک ملی',
                        'بانک پاسارگاد',
                        'بانک تجارت',
                        'بانک سرمایه',
                        'سایر'
                      ].contains(bankCtrl.text)
                          ? bankCtrl.text
                          : 'بانک ملت',
                      decoration: InputDecoration(
                        labelText: 'بانک عامل *',
                        prefixIcon: const Icon(Icons.account_balance_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'بانک ملت', child: Text('بانک ملت')),
                        DropdownMenuItem(
                            value: 'بانک سامان', child: Text('بانک سامان')),
                        DropdownMenuItem(
                            value: 'بانک ملی', child: Text('بانک ملی ایران')),
                        DropdownMenuItem(
                            value: 'بانک پاسارگاد',
                            child: Text('بانک پاسارگاد')),
                        DropdownMenuItem(
                            value: 'بانک تجارت', child: Text('بانک تجارت')),
                        DropdownMenuItem(
                            value: 'بانک سرمایه', child: Text('بانک سرمایه')),
                      ],
                      onChanged: (val) {
                        if (val != null) bankCtrl.text = val;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: terminalCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'شماره ترمینال (Terminal ID) *',
                        hintText: '88492011',
                        prefixIcon: const Icon(Icons.numbers),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'شماره ترمینال الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: merchantCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'شماره پذیرنده (Merchant ID)',
                        hintText: '6940381',
                        prefixIcon: const Icon(Icons.storefront_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: ['شعبه مرکزی', 'شعبه تجریش', 'شعبه آنلاین']
                              .contains(branchCtrl.text)
                          ? branchCtrl.text
                          : 'شعبه مرکزی',
                      decoration: InputDecoration(
                        labelText: 'شعبه استقرار *',
                        prefixIcon: const Icon(Icons.business_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'شعبه مرکزی', child: Text('شعبه مرکزی')),
                        DropdownMenuItem(
                            value: 'شعبه تجریش', child: Text('شعبه تجریش')),
                        DropdownMenuItem(
                            value: 'شعبه آنلاین', child: Text('شعبه آنلاین')),
                      ],
                      onChanged: (val) {
                        if (val != null) branchCtrl.text = val;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: accountCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'شماره حساب / شبا متصل',
                        hintText: 'IR880120000000019284729101',
                        prefixIcon:
                            const Icon(Icons.account_balance_wallet_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('وضعیت فعال پایانه'),
                      subtitle: Text(isActive
                          ? 'دستگاه آماده تراکنش است'
                          : 'دستگاه غیرفعال شد'),
                      value: isActive,
                      activeColor: const Color(0xFF0D9488),
                      onChanged: (val) => setDialogState(() => isActive = val),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(ctx);

                  if (isEditing) {
                    ref.read(posTerminalsProvider.notifier).updatePos(
                          posToEdit.copyWith(
                            title: titleCtrl.text.trim(),
                            bankName: bankCtrl.text.trim(),
                            terminalId: terminalCtrl.text.trim(),
                            merchantId: merchantCtrl.text.trim(),
                            branchName: branchCtrl.text.trim(),
                            accountNumber: accountCtrl.text.trim(),
                            isActive: isActive,
                          ),
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'مشخصات پایانه «${titleCtrl.text.trim()}» بروزرسانی شد.'),
                      ),
                    );
                  } else {
                    ref.read(posTerminalsProvider.notifier).addPos(
                          PosTerminalModel(
                            id: 'pos-${DateTime.now().millisecondsSinceEpoch}',
                            title: titleCtrl.text.trim(),
                            bankName: bankCtrl.text.trim(),
                            terminalId: terminalCtrl.text.trim(),
                            merchantId: merchantCtrl.text.trim(),
                            branchName: branchCtrl.text.trim(),
                            accountNumber: accountCtrl.text.trim(),
                            isActive: isActive,
                          ),
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'پایانه کارتخوان «${titleCtrl.text.trim()}» با موفقیت تعریف شد.'),
                      ),
                    );
                  }
                },
                child: Text(isEditing ? 'ذخیره تغییرات' : 'افزودن کارتخوان'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeletePosDialog(PosTerminalModel pos) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('حذف پایانه فروشگاهی (POS)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'آیا از حذف پایانه «${pos.title}» (ترمینال: ${pos.terminalId}) اطمینان دارید؟',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(posTerminalsProvider.notifier).deletePos(pos.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: Colors.red.shade700,
                  content: Text('پایانه «${pos.title}» حذف گردید.'),
                ),
              );
            },
            child: const Text('حذف پایانه'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final terminals = ref.watch(posTerminalsProvider);
    final selectedBranch = ref.watch(posSelectedBranchProvider);
    final searchQuery = ref.watch(posSearchQueryProvider);

    final filteredTerminals = terminals.where((p) {
      if (selectedBranch != 'همه شعب' && p.branchName != selectedBranch) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return p.title.toLowerCase().contains(q) ||
            p.terminalId.toLowerCase().contains(q) ||
            p.bankName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('تعریف و مدیریت پایانه‌های فروشگاه (POS)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_card),
            tooltip: 'تعریف کارتخوان جدید',
            onPressed: () => _showAddOrEditPosDialog(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditPosDialog(),
        icon: const Icon(Icons.add),
        label: const Text('تعریف پوز جدید'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Filter & Search
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'جستجوی عنوان پایانه، شماره ترمینال یا بانک...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (val) => ref.read(posSearchQueryProvider.notifier).state = val.trim(),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      'همه شعب',
                      'شعبه مرکزی',
                      'شعبه تجریش',
                      'شعبه آنلاین'
                    ].map((branch) {
                      final isSelected = selectedBranch == branch;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(branch),
                          selected: isSelected,
                          selectedColor:
                              const Color(0xFF0D9488).withOpacity(0.2),
                          onSelected: (selected) {
                            if (selected) {
                              ref.read(posSelectedBranchProvider.notifier).state = branch;
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 12),

          // POS Terminals List
          Expanded(
            child: filteredTerminals.isEmpty
                ? const Center(
                    child: Text('هیچ پایانه کارتخوانی یافت نشد',
                        style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredTerminals.length,
                    itemBuilder: (context, index) {
                      final item = filteredTerminals[index];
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
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: item.isActive
                                          ? const Color(0xFF0D9488)
                                              .withOpacity(0.1)
                                          : Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.point_of_sale,
                                      color: item.isActive
                                          ? const Color(0xFF0D9488)
                                          : Colors.grey,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.title,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15)),
                                        const SizedBox(height: 2),
                                        Text(
                                            '${item.bankName} — ${item.branchName}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade600)),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: item.isActive
                                          ? Colors.green.shade50
                                          : Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.isActive ? 'فعال' : 'غیرفعال',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: item.isActive
                                              ? Colors.green.shade700
                                              : Colors.red.shade700),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('شماره ترمینال: ${item.terminalId}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  if (item.merchantId.isNotEmpty)
                                    Text('پذیرنده: ${item.merchantId}',
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              if (item.accountNumber.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text('شبا/حساب: ${item.accountNumber}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.blueGrey),
                                    textDirection: TextDirection.ltr),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => ref
                                        .read(posTerminalsProvider.notifier)
                                        .toggleStatus(item.id),
                                    icon: Icon(
                                        item.isActive
                                            ? Icons.block
                                            : Icons.check_circle_outline,
                                        size: 16),
                                    label: Text(item.isActive
                                        ? 'غیرفعال‌سازی'
                                        : 'فعال‌سازی'),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.edit,
                                        color: Colors.blueGrey, size: 20),
                                    onPressed: () => _showAddOrEditPosDialog(
                                        posToEdit: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red, size: 20),
                                    onPressed: () => _showDeletePosDialog(item),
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
