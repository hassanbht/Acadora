import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/equipment_controller.dart';
import '../data/equipment_repository.dart';
import 'widgets/asset_card_widget.dart';
import 'widgets/quick_loan_dialog.dart';

class EquipmentInventoryScreen extends ConsumerStatefulWidget {
  const EquipmentInventoryScreen({super.key});

  @override
  ConsumerState<EquipmentInventoryScreen> createState() => _EquipmentInventoryScreenState();
}

class _EquipmentInventoryScreenState extends ConsumerState<EquipmentInventoryScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(equipmentControllerProvider.notifier).loadAssets();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddOrEditAssetDialog({AssetModel? assetToEdit}) {
    final formKey = GlobalKey<FormState>();
    final isEditing = assetToEdit != null;

    final nameCtrl = TextEditingController(text: assetToEdit?.assetName ?? '');
    final categoryCtrl = TextEditingController(text: assetToEdit?.category ?? 'ابزارهای دیجیتال');
    final serialCtrl = TextEditingController(text: assetToEdit?.serialNumber ?? '');
    final locationCtrl = TextEditingController(text: assetToEdit?.location ?? 'انبار مرکزی');

    String selectedCondition = assetToEdit?.condition ?? 'عالی';
    String selectedStatus = assetToEdit?.status ?? 'available';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_note : Icons.add_box_outlined,
                  color: const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Text(
                  isEditing ? 'ویرایش کالا / تجهیز' : 'تعریف کالا / مال جدید',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام کالا / تجهیز *',
                        hintText: 'مثال: دوربین Canon 850D',
                        prefixIcon: const Icon(Icons.inventory_2_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'نام کالا الزامی است' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: categoryCtrl,
                      decoration: InputDecoration(
                        labelText: 'دسته‌بندی / نوع کالا *',
                        hintText: 'مثال: ابزارهای دیجیتال، سازهای موسیقی، تجهیزات عکاسی',
                        prefixIcon: const Icon(Icons.category_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'نوع/دسته‌بندی الزامی است' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: serialCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'شماره سریال / کد اموال *',
                        hintText: 'WCM-9942-881',
                        prefixIcon: const Icon(Icons.qr_code_2),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'کد اموال/سریال الزامی است' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: locationCtrl,
                      decoration: InputDecoration(
                        labelText: 'محل استقرار / آتلیه *',
                        hintText: 'آتلیه عکاسی، کلاس ۱، انبار مرکزی',
                        prefixIcon: const Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'محل استقرار الزامی است' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedCondition,
                      decoration: InputDecoration(
                        labelText: 'وضعیت سلامت فنی',
                        prefixIcon: const Icon(Icons.health_and_safety_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'عالی', child: Text('عالی (کاملاً نو و دست‌نخورده)')),
                        DropdownMenuItem(value: 'سالم', child: Text('سالم (آماده کارکرد)')),
                        DropdownMenuItem(value: 'نیازمند سرویس', child: Text('نیازمند سرویس / تعمیرات')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedCondition = val);
                      },
                    ),
                    if (isEditing) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedStatus,
                        decoration: InputDecoration(
                          labelText: 'وضعیت اموال',
                          prefixIcon: const Icon(Icons.info_outline),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'available', child: Text('موجود در انبار/آتلیه')),
                          DropdownMenuItem(value: 'loaned', child: Text('به امانت رفته')),
                          DropdownMenuItem(value: 'maintenance', child: Text('در دست تعمیر')),
                        ],
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedStatus = val);
                        },
                      ),
                    ],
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

                  if (isEditing) {
                    final res = await ref.read(equipmentControllerProvider.notifier).updateAsset(
                          assetId: assetToEdit.assetId,
                          assetName: nameCtrl.text.trim(),
                          category: categoryCtrl.text.trim(),
                          serialNumber: serialCtrl.text.trim(),
                          condition: selectedCondition,
                          location: locationCtrl.text.trim(),
                          status: selectedStatus,
                          currentBorrowerName: assetToEdit.currentBorrowerName,
                          borrowedJalaliDate: assetToEdit.borrowedJalaliDate,
                          dueJalaliDate: assetToEdit.dueJalaliDate,
                        );

                    if (res.isSuccess && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF0D9488),
                          content: Text('مشخصات «${nameCtrl.text.trim()}» بروزرسانی شد.'),
                        ),
                      );
                    }
                  } else {
                    final res = await ref.read(equipmentControllerProvider.notifier).createAsset(
                          assetName: nameCtrl.text.trim(),
                          category: categoryCtrl.text.trim(),
                          serialNumber: serialCtrl.text.trim(),
                          condition: selectedCondition,
                          location: locationCtrl.text.trim(),
                        );

                    if (res.isSuccess && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF0D9488),
                          content: Text('کالای «${nameCtrl.text.trim()}» با موفقیت در انبار اموال ثبت شد.'),
                        ),
                      );
                    }
                  }
                },
                child: Text(isEditing ? 'ذخیره تغییرات' : 'ایجاد کالا'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteAssetDialog(AssetModel asset) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('حذف مال / تجهیز', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'آیا از حذف کالا / مال «${asset.assetName}» (سریال: ${asset.serialNumber}) اطمینان دارید؟',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'توجه: بر اساس قوانین سیستم، اموالی که هم‌اکنون به امانت رفته‌اند قابل حذف نمی‌باشند.',
              style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
            ),
          ],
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
              final res = await ref.read(equipmentControllerProvider.notifier).deleteAsset(asset.assetId);
              if (mounted) {
                if (res.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.green.shade700,
                      content: Text('کالای «${asset.assetName}» با موفقیت از انبار اموال حذف شد.'),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.red.shade700,
                      content: Text(res.error.message),
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              }
            },
            child: const Text('حذف مال'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(equipmentControllerProvider);
    final theme = Theme.of(context);

    // Compute dynamic categories from state
    final categories = [
      'همه',
      ...{
        ...state.assets.map((a) => a.category),
        'ابزارهای دیجیتال',
        'سازهای موسیقی',
        'تجهیزات عکاسی',
      }
    ];

    final filteredAssets = state.assets.where((asset) {
      if (state.selectedCategory != 'همه' && asset.category != state.selectedCategory) {
        return false;
      }
      if (state.searchQuery.isNotEmpty) {
        final q = state.searchQuery.toLowerCase();
        return asset.assetName.toLowerCase().contains(q) ||
            asset.serialNumber.toLowerCase().contains(q) ||
            asset.location.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('انبار اموال و تجهیزات کارگاهی'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'تعریف مال / کالا جدید',
            onPressed: () => _showAddOrEditAssetDialog(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditAssetDialog(),
        icon: const Icon(Icons.add),
        label: const Text('تعریف کالا / تجهیز جدید'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'جستجوی نام کالا، شماره سریال یا آتلیه استقرار...',
                prefixIcon: const Icon(Icons.search, size: 20),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (val) => ref.read(equipmentControllerProvider.notifier).setSearchQuery(val.trim()),
            ),
          ),

          // Categories horizontal chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categories.map((cat) {
                  final isSelected = state.selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          ref.read(equipmentControllerProvider.notifier).setCategory(cat);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 12),

          // Assets List
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredAssets.isEmpty
                    ? const Center(
                        child: Text('هیچ کالایی در این دسته‌بندی یافت نشد', style: TextStyle(color: Colors.grey)),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 80),
                        itemCount: filteredAssets.length,
                        itemBuilder: (context, index) {
                          final asset = filteredAssets[index];
                          return AssetCardWidget(
                            asset: asset,
                            onEdit: () => _showAddOrEditAssetDialog(assetToEdit: asset),
                            onDelete: () => _showDeleteAssetDialog(asset),
                            onLoan: () {
                              showDialog(
                                context: context,
                                builder: (context) => QuickLoanDialog(
                                  asset: asset,
                                  onSubmit: ({
                                    required borrowerName,
                                    required borrowerType,
                                    required dueDateJalali,
                                    depositNotes,
                                  }) async {
                                    final res = await ref.read(equipmentControllerProvider.notifier).loanAsset(
                                          assetId: asset.assetId,
                                          borrowerName: borrowerName,
                                          borrowerType: borrowerType,
                                          dueDateJalali: dueDateJalali,
                                          depositNotes: depositNotes,
                                        );
                                    if (res.isSuccess && mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          backgroundColor: Color(0xFF10B981),
                                          content: Text('امانت کالا با موفقیت ثبت شد.'),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              );
                            },
                            onReturn: () async {
                              final res = await ref.read(equipmentControllerProvider.notifier).returnAsset(
                                    assetId: asset.assetId,
                                    conditionOnReturn: 'سالم',
                                  );
                              if (res.isSuccess && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF0284C7),
                                    content: Text('عودت کالا ثبت شد و در وضعیت موجود در انبار قرار گرفت.'),
                                  ),
                                );
                              }
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

