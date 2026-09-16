import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/pos_terminal_repository.dart';

// ---------------------------------------------------------------------------
// Local Riverpod providers (UI state)
// ---------------------------------------------------------------------------

final _posSelectedBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'همه شعب');
final _posSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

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

  // ---------- Dialogs -------------------------------------------------------

  void _showAddOrEditPosDialog({PosTerminalModel? posToEdit}) {
    final repo = ref.read(posTerminalRepositoryProvider);
    final branches = repo.branches;
    final isEditing = posToEdit != null;
    final formKey = GlobalKey<FormState>();

    final titleCtrl = TextEditingController(text: posToEdit?.title ?? '');
    final merchantCtrl =
        TextEditingController(text: posToEdit?.merchantId ?? '');
    final terminalCtrl =
        TextEditingController(text: posToEdit?.terminalId ?? '');
    final accountCtrl =
        TextEditingController(text: posToEdit?.accountNumber ?? '');

    final iranianBanks = [
      'بانک ملت',
      'بانک سامان',
      'بانک ملی ایران',
      'بانک پاسارگاد',
      'بانک تجارت',
      'بانک سرمایه',
      'بانک صادرات',
      'بانک رفاه',
      'سایر',
    ];

    String selectedBank = iranianBanks.contains(posToEdit?.bankName)
        ? posToEdit!.bankName
        : iranianBanks.first;

    // Branch selection - در فرم جدید مقدار شعبه استقرار به اولین شعبه در صورت موجود بودن بایند می‌شود
    String? selectedBranchId = posToEdit?.branchId ?? (branches.isNotEmpty ? branches.first.id : null);
    String selectedBranchName = posToEdit?.branchName ?? (branches.isNotEmpty ? branches.first.name : '');
    if (branches.isNotEmpty && (selectedBranchId == null || !branches.any((b) => b.id == selectedBranchId))) {
      selectedBranchId = branches.first.id;
      selectedBranchName = branches.first.name;
    }
    bool isActive = posToEdit?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing
                      ? Icons.edit_attributes_outlined
                      : Icons.point_of_sale_outlined,
                  color: const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEditing
                        ? 'ویرایش پایانه فروشگاهی (POS)'
                        : 'تعریف پایانه فروشگاهی جدید',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // عنوان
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

                    // بانک عامل
                    DropdownButtonFormField<String>(
                      value: selectedBank,
                      decoration: InputDecoration(
                        labelText: 'بانک عامل *',
                        prefixIcon:
                            const Icon(Icons.account_balance_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: iranianBanks
                          .map((b) => DropdownMenuItem(
                              value: b, child: Text(b)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedBank = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    // شماره ترمینال
                    TextFormField(
                      controller: terminalCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'شماره ترمینال (Terminal ID) *',
                        prefixIcon: const Icon(Icons.numbers),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'شماره ترمینال الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    // شماره پذیرنده
                    TextFormField(
                      controller: merchantCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'شماره پذیرنده (Merchant ID)',
                        prefixIcon: const Icon(Icons.storefront_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // شعبه — از API
                    branches.isEmpty
                        ? TextFormField(
                            initialValue: selectedBranchName,
                            decoration: InputDecoration(
                              labelText: 'نام شعبه *',
                              prefixIcon:
                                  const Icon(Icons.business_outlined),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onChanged: (v) => selectedBranchName = v,
                          )
                        : DropdownButtonFormField<String>(
                            value: (selectedBranchId != null && branches.any((b) => b.id == selectedBranchId))
                                ? selectedBranchId
                                : (branches.isNotEmpty ? branches.first.id : null),
                            decoration: InputDecoration(
                              labelText: 'شعبه استقرار *',
                              prefixIcon:
                                  const Icon(Icons.business_outlined),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: branches
                                .map((b) => DropdownMenuItem(
                                    value: b.id, child: Text(b.name)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedBranchId = val;
                                  selectedBranchName = branches
                                      .firstWhere((b) => b.id == val)
                                      .name;
                                });
                              }
                            },
                            validator: (v) =>
                                v == null ? 'انتخاب شعبه الزامی است' : null,
                          ),
                    const SizedBox(height: 12),

                    // شبا / حساب
                    TextFormField(
                      controller: accountCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'شماره حساب / شبا متصل',
                        hintText: 'IR880120000000019284729101',
                        prefixIcon: const Icon(
                            Icons.account_balance_wallet_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // وضعیت
                    SwitchListTile(
                      title: const Text('وضعیت فعال پایانه'),
                      subtitle: Text(
                          isActive ? 'آماده تراکنش' : 'غیرفعال'),
                      value: isActive,
                      activeColor: const Color(0xFF0D9488),
                      onChanged: (val) =>
                          setDialogState(() => isActive = val),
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
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(ctx);

                  final terminal = PosTerminalModel(
                    id: posToEdit?.id ?? '',
                    title: titleCtrl.text.trim(),
                    bankName: selectedBank,
                    terminalId: terminalCtrl.text.trim(),
                    merchantId: merchantCtrl.text.trim(),
                    branchId: selectedBranchId ?? '',
                    branchName: selectedBranchName.trim(),
                    accountNumber: accountCtrl.text.trim(),
                    isActive: isActive,
                  );

                  final repo =
                      ref.read(posTerminalRepositoryProvider);
                  if (isEditing) {
                    await repo.updateTerminal(terminal);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'پایانه «${terminal.title}» بروزرسانی شد.'),
                      ));
                    }
                  } else {
                    await repo.addTerminal(terminal);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        backgroundColor: const Color(0xFF0D9488),
                        content: Text(
                            'پایانه «${terminal.title}» تعریف شد.'),
                      ));
                    }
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
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'آیا از حذف پایانه «${pos.title}» (ترمینال: ${pos.terminalId}) اطمینان دارید؟',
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
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(posTerminalRepositoryProvider)
                  .deleteTerminal(pos.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  backgroundColor: Colors.red.shade700,
                  content: Text('پایانه «${pos.title}» حذف گردید.'),
                ));
              }
            },
            child: const Text('حذف پایانه'),
          ),
        ],
      ),
    );
  }

  // ---------- Build ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(posTerminalRepositoryProvider);
    final selectedBranch = ref.watch(_posSelectedBranchProvider);
    final searchQuery = ref.watch(_posSearchQueryProvider);

    // Build branch filter chips from API data
    final branchNames = ['همه شعب', ...repo.branches.map((b) => b.name)];

    final filteredTerminals = repo.terminals.where((p) {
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
          if (repo.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'بروزرسانی',
              onPressed: () => ref.read(posTerminalRepositoryProvider).refresh(),
            ),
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
          // جستجو و فیلتر شعبه
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText:
                        'جستجوی عنوان پایانه، شماره ترمینال یا بانک...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (val) => ref
                      .read(_posSearchQueryProvider.notifier)
                      .state = val.trim(),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: branchNames.map((branch) {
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
                              ref
                                  .read(_posSelectedBranchProvider.notifier)
                                  .state = branch;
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

          // خطا
          if (repo.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(repo.error!,
                          style: const TextStyle(
                              color: Colors.red, fontSize: 13))),
                  TextButton(
                    onPressed: () =>
                        ref.read(posTerminalRepositoryProvider).refresh(),
                    child: const Text('تلاش مجدد'),
                  ),
                ],
              ),
            ),

          // لیست پایانه‌ها
          Expanded(
            child: repo.isLoading && repo.terminals.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filteredTerminals.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.point_of_sale_outlined,
                                size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text('هیچ پایانه کارتخوانی یافت نشد',
                                style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => _showAddOrEditPosDialog(),
                              icon: const Icon(Icons.add),
                              label: const Text('تعریف اولین پایانه'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredTerminals.length,
                        itemBuilder: (context, index) {
                          final item = filteredTerminals[index];
                          return _buildPosCard(item);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildPosCard(PosTerminalModel item) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                        ? const Color(0xFF0D9488).withOpacity(0.1)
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text('${item.bankName} — ${item.branchName}',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600)),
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('شماره ترمینال: ${item.terminalId}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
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
                      .read(posTerminalRepositoryProvider)
                      .toggleStatus(item.id),
                  icon: Icon(
                      item.isActive
                          ? Icons.block
                          : Icons.check_circle_outline,
                      size: 16),
                  label:
                      Text(item.isActive ? 'غیرفعال‌سازی' : 'فعال‌سازی'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.edit,
                      color: Colors.blueGrey, size: 20),
                  onPressed: () =>
                      _showAddOrEditPosDialog(posToEdit: item),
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
  }
}
