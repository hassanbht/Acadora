import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/equipment_controller.dart';
import '../data/equipment_repository.dart';
import 'widgets/asset_card_widget.dart';
import 'widgets/quick_loan_dialog.dart';

class EquipmentInventoryScreen extends ConsumerStatefulWidget {
  const EquipmentInventoryScreen({super.key});

  @override
  ConsumerState<EquipmentInventoryScreen> createState() =>
      _EquipmentInventoryScreenState();
}

class _EquipmentInventoryScreenState
    extends ConsumerState<EquipmentInventoryScreen> {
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

  void _showManagementDialog() {
    showDialog(
      context: context,
      builder: (ctx) => const _CategoryAndLocationManagementDialog(),
    );
  }

  void _showAddOrEditAssetDialog({AssetModel? assetToEdit}) {
    final formKey = GlobalKey<FormState>();
    final isEditing = assetToEdit != null;

    final nameCtrl = TextEditingController(text: assetToEdit?.assetName ?? '');
    final serialCtrl =
        TextEditingController(text: assetToEdit?.serialNumber ?? '');

    final state = ref.read(equipmentControllerProvider);
    final availableCategories =
        state.categories.where((c) => c != 'همه').toList();
    final availableLocations =
        state.locations.where((l) => l != 'همه').toList();

    String selectedCategory = (assetToEdit != null &&
            availableCategories.contains(assetToEdit.category))
        ? assetToEdit.category
        : (availableCategories.isNotEmpty
            ? availableCategories.first
            : 'ابزارهای دیجیتال');

    String selectedLocation = (assetToEdit != null &&
            availableLocations.contains(assetToEdit.location))
        ? assetToEdit.location
        : (availableLocations.isNotEmpty
            ? availableLocations.first
            : 'انبار مرکزی');

    String selectedCondition = assetToEdit?.condition ?? 'عالی';
    String selectedStatus = assetToEdit?.status ?? 'available';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final currentState = ref.watch(equipmentControllerProvider);
          final cats =
              currentState.categories.where((c) => c != 'همه').toList();
          final locs = currentState.locations.where((l) => l != 'همه').toList();

          if (!cats.contains(selectedCategory) && cats.isNotEmpty) {
            selectedCategory = cats.first;
          }
          if (!locs.contains(selectedLocation) && locs.isNotEmpty) {
            selectedLocation = locs.first;
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_note : Icons.add_box_outlined,
                  color: const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Text(
                  isEditing ? 'ویرایش کالا / تجهیز' : 'تعریف کالا / مال جدید',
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
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام کالا / تجهیز *',
                        hintText: 'مثال: دوربین Canon 850D',
                        prefixIcon: const Icon(Icons.inventory_2_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'نام کالا الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    // Category Dropdown with inline add option
                    Builder(
                      builder: (context) {
                        final uniqueCats = cats.where((c) => c != '__ADD_NEW_CAT__').toSet().toList();
                        final effectiveCat = uniqueCats.contains(selectedCategory)
                            ? selectedCategory
                            : (uniqueCats.isNotEmpty ? uniqueCats.first : null);

                        return DropdownButtonFormField<String>(
                          value: effectiveCat,
                          decoration: InputDecoration(
                            labelText: 'نوع / دسته‌بندی کالا *',
                            prefixIcon: const Icon(Icons.category_outlined),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          items: [
                            ...uniqueCats.map(
                                (c) => DropdownMenuItem(value: c, child: Text(c))),
                            const DropdownMenuItem(
                              value: '__ADD_NEW_CAT__',
                              child: Text('+ تعریف نوع کالا جدید...',
                                  style: TextStyle(
                                      color: Color(0xFF0D9488),
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                          onChanged: (val) async {
                            if (val == '__ADD_NEW_CAT__') {
                              final newCat = await _promptStringInput(
                                  'تعریف نوع کالا جدید',
                                  'نام دسته‌بندی کالا را وارد کنید');
                              if (newCat != null && newCat.isNotEmpty) {
                                final res = ref
                                    .read(equipmentControllerProvider.notifier)
                                    .addCategory(newCat);
                                if (res.isSuccess) {
                                  setDialogState(
                                      () => selectedCategory = newCat.trim());
                                } else {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(res.error.message)));
                                  }
                                }
                              }
                            } else if (val != null) {
                              setDialogState(() => selectedCategory = val);
                            }
                          },
                          validator: (v) => v == null || v.isEmpty
                              ? 'نوع کالا الزامی است'
                              : null,
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: serialCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'شماره سریال / کد اموال *',
                        hintText: 'WCM-9942-881',
                        prefixIcon: const Icon(Icons.qr_code_2),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'کد اموال/سریال الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    // Location Dropdown with inline add option
                    Builder(
                      builder: (context) {
                        final uniqueLocs = locs.where((l) => l != '__ADD_NEW_LOC__').toSet().toList();
                        final effectiveLoc = uniqueLocs.contains(selectedLocation)
                            ? selectedLocation
                            : (uniqueLocs.isNotEmpty ? uniqueLocs.first : null);

                        return DropdownButtonFormField<String>(
                          value: effectiveLoc,
                          decoration: InputDecoration(
                            labelText: 'انبار / محل استقرار *',
                            prefixIcon: const Icon(Icons.warehouse_outlined),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          items: [
                            ...uniqueLocs.map(
                                (l) => DropdownMenuItem(value: l, child: Text(l))),
                            const DropdownMenuItem(
                              value: '__ADD_NEW_LOC__',
                              child: Text('+ تعریف انبار جدید...',
                                  style: TextStyle(
                                      color: Color(0xFF0D9488),
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                          onChanged: (val) async {
                            if (val == '__ADD_NEW_LOC__') {
                              final newLoc = await _promptStringInput(
                                  'تعریف انبار / محل جدید',
                                  'نام انبار یا اتاق جدید را وارد کنید');
                              if (newLoc != null && newLoc.isNotEmpty) {
                                final res = ref
                                    .read(equipmentControllerProvider.notifier)
                                    .addLocation(newLoc);
                                if (res.isSuccess) {
                                  setDialogState(
                                      () => selectedLocation = newLoc.trim());
                                } else {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(res.error.message)));
                                  }
                                }
                              }
                            } else if (val != null) {
                              setDialogState(() => selectedLocation = val);
                            }
                          },
                          validator: (v) => v == null || v.isEmpty
                              ? 'محل استقرار الزامی است'
                              : null,
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: const ['عالی', 'سالم', 'نیازمند سرویس'].contains(selectedCondition)
                          ? selectedCondition
                          : 'سالم',
                      decoration: InputDecoration(
                        labelText: 'وضعیت سلامت فنی',
                        prefixIcon:
                            const Icon(Icons.health_and_safety_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'عالی',
                            child: Text('عالی (کاملاً نو و دست‌نخورده)')),
                        DropdownMenuItem(
                            value: 'سالم', child: Text('سالم (آماده کارکرد)')),
                        DropdownMenuItem(
                            value: 'نیازمند سرویس',
                            child: Text('نیازمند سرویس / تعمیرات')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedCondition = val);
                        }
                      },
                    ),
                    if (isEditing) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: const ['available', 'loaned', 'maintenance'].contains(selectedStatus)
                            ? selectedStatus
                            : 'available',
                        decoration: InputDecoration(
                          labelText: 'وضعیت اموال',
                          prefixIcon: const Icon(Icons.info_outline),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'available',
                              child: Text('موجود در انبار/اتاق')),
                          DropdownMenuItem(
                              value: 'loaned', child: Text('به امانت رفته')),
                          DropdownMenuItem(
                              value: 'maintenance',
                              child: Text('در دست تعمیر')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedStatus = val);
                          }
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
                    final res = await ref
                        .read(equipmentControllerProvider.notifier)
                        .updateAsset(
                          assetId: assetToEdit.assetId,
                          assetName: nameCtrl.text.trim(),
                          category: selectedCategory,
                          serialNumber: serialCtrl.text.trim(),
                          condition: selectedCondition,
                          location: selectedLocation,
                          status: selectedStatus,
                          currentBorrowerName: assetToEdit.currentBorrowerName,
                          borrowedJalaliDate: assetToEdit.borrowedJalaliDate,
                          dueJalaliDate: assetToEdit.dueJalaliDate,
                        );

                    if (res.isSuccess && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF0D9488),
                          content: Text(
                              'مشخصات «${nameCtrl.text.trim()}» بروزرسانی شد.'),
                        ),
                      );
                    }
                  } else {
                    final res = await ref
                        .read(equipmentControllerProvider.notifier)
                        .createAsset(
                          assetName: nameCtrl.text.trim(),
                          category: selectedCategory,
                          serialNumber: serialCtrl.text.trim(),
                          condition: selectedCondition,
                          location: selectedLocation,
                        );

                    if (res.isSuccess && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF0D9488),
                          content: Text(
                              'کالای «${nameCtrl.text.trim()}» با موفقیت در انبار اموال ثبت شد.'),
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

  Future<String?> _promptStringInput(String title, String hint,
      {String initialValue = ''}) async {
    final controller = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('تأیید'),
          ),
        ],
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
            Text('حذف مال / تجهیز',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
              final res = await ref
                  .read(equipmentControllerProvider.notifier)
                  .deleteAsset(asset.assetId);
              if (mounted) {
                if (res.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.green.shade700,
                      content: Text(
                          'کالای «${asset.assetName}» با موفقیت از انبار اموال حذف شد.'),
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
    final notifier = ref.read(equipmentControllerProvider.notifier);

    final filteredAssets = state.assets.where((asset) {
      if (state.selectedCategory != 'همه' &&
          asset.category != state.selectedCategory) {
        return false;
      }
      if (state.selectedLocation != 'همه' &&
          asset.location != state.selectedLocation) {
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
            icon: const Icon(Icons.settings_suggest_outlined),
            tooltip: 'مدیریت نوع کالا و انبارها',
            onPressed: () => _showManagementDialog(),
          ),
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
          // Search Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'جستجوی نام کالا، شماره سریال یا انبار استقرار...',
                prefixIcon: const Icon(Icons.search, size: 20),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (val) => notifier.setSearchQuery(val.trim()),
            ),
          ),

          // Category Chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('نوع کالا (دسته‌بندی):',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey)),
                    InkWell(
                      onTap: () => _showManagementDialog(),
                      child: const Text('مدیریت انواع کالا و انبارها',
                          style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF0D9488),
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.categories.map((cat) {
                      final isSelected = state.selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label:
                              Text(cat, style: const TextStyle(fontSize: 12)),
                          selected: isSelected,
                          selectedColor:
                              const Color(0xFF0D9488).withOpacity(0.2),
                          onSelected: (selected) {
                            if (selected) notifier.setCategory(cat);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Warehouse / Location Filter Chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('انبار / محل استقرار:',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey)),
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.locations.map((loc) {
                      final isSelected = state.selectedLocation == loc;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          avatar: isSelected
                              ? const Icon(Icons.warehouse,
                                  size: 14, color: Color(0xFF0D9488))
                              : null,
                          label:
                              Text(loc, style: const TextStyle(fontSize: 12)),
                          selected: isSelected,
                          selectedColor: Colors.blue.withOpacity(0.2),
                          onSelected: (selected) {
                            if (selected) notifier.setLocation(loc);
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

          // Assets List
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredAssets.isEmpty
                    ? const Center(
                        child: Text('هیچ کالایی با این مشخصات و فیلتر یافت نشد',
                            style: TextStyle(color: Colors.grey)),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(
                            left: 16, right: 16, top: 12, bottom: 80),
                        itemCount: filteredAssets.length,
                        itemBuilder: (context, index) {
                          final asset = filteredAssets[index];
                          return AssetCardWidget(
                            asset: asset,
                            onEdit: () =>
                                _showAddOrEditAssetDialog(assetToEdit: asset),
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
                                    final res = await notifier.loanAsset(
                                      assetId: asset.assetId,
                                      borrowerName: borrowerName,
                                      borrowerType: borrowerType,
                                      dueDateJalali: dueDateJalali,
                                      depositNotes: depositNotes,
                                    );
                                    if (res.isSuccess && mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          backgroundColor: Color(0xFF10B981),
                                          content: Text(
                                              'امانت کالا با موفقیت ثبت شد.'),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              );
                            },
                            onReturn: () async {
                              final res = await notifier.returnAsset(
                                assetId: asset.assetId,
                                conditionOnReturn: 'سالم',
                              );
                              if (res.isSuccess && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF0284C7),
                                    content: Text(
                                        'عودت کالا ثبت شد و در وضعیت موجود در انبار قرار گرفت.'),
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

class _CategoryAndLocationManagementDialog extends ConsumerWidget {
  const _CategoryAndLocationManagementDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(equipmentControllerProvider);
    final notifier = ref.read(equipmentControllerProvider.notifier);

    final categories = state.categories.where((c) => c != 'همه').toList();
    final locations = state.locations.where((l) => l != 'همه').toList();

    return DefaultTabController(
      length: 2,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Column(
          children: [
            Row(
              children: [
                Icon(Icons.tune, color: Color(0xFF0D9488)),
                SizedBox(width: 8),
                Text('مدیریت انواع کالا و انبارها',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            SizedBox(height: 12),
            TabBar(
              labelColor: Color(0xFF0D9488),
              unselectedLabelColor: Colors.grey,
              indicatorColor: Color(0xFF0D9488),
              tabs: [
                Tab(text: 'انواع کالا (دسته‌بندی)'),
                Tab(text: 'انبارها و اتاق‌ها'),
              ],
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 340,
          child: TabBarView(
            children: [
              // Tab 1: Categories
              Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        final name = await _promptName(
                            context,
                            'تعریف نوع کالا جدید',
                            'نام دسته‌بندی را وارد کنید');
                        if (name != null && name.isNotEmpty) {
                          final res = notifier.addCategory(name);
                          if (!res.isSuccess && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(res.error.message)));
                          }
                        }
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('تعریف نوع کالا جدید',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final cat = categories[idx];
                        return ListTile(
                          dense: true,
                          title: Text(cat,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    size: 18, color: Colors.blueGrey),
                                onPressed: () async {
                                  final newName = await _promptName(
                                      context,
                                      'ویرایش نوع کالا',
                                      'نام جدید را وارد کنید',
                                      initialValue: cat);
                                  if (newName != null &&
                                      newName.isNotEmpty &&
                                      newName != cat) {
                                    final res =
                                        notifier.editCategory(cat, newName);
                                    if (!res.isSuccess && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content:
                                                  Text(res.error.message)));
                                    }
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: Colors.red),
                                onPressed: () {
                                  final res = notifier.deleteCategory(cat);
                                  if (!res.isSuccess && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: Colors.red.shade700,
                                        content: Text(res.error.message),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              // Tab 2: Warehouses / Locations
              Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        final name = await _promptName(
                            context,
                            'تعریف انبار جدید',
                            'نام انبار یا اتاق را وارد کنید');
                        if (name != null && name.isNotEmpty) {
                          final res = notifier.addLocation(name);
                          if (!res.isSuccess && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(res.error.message)));
                          }
                        }
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('تعریف انبار / محل جدید',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      itemCount: locations.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final loc = locations[idx];
                        return ListTile(
                          dense: true,
                          title: Text(loc,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    size: 18, color: Colors.blueGrey),
                                onPressed: () async {
                                  final newName = await _promptName(
                                      context,
                                      'ویرایش انبار',
                                      'نام جدید انبار را وارد کنید',
                                      initialValue: loc);
                                  if (newName != null &&
                                      newName.isNotEmpty &&
                                      newName != loc) {
                                    final res =
                                        notifier.editLocation(loc, newName);
                                    if (!res.isSuccess && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content:
                                                  Text(res.error.message)));
                                    }
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: Colors.red),
                                onPressed: () {
                                  final res = notifier.deleteLocation(loc);
                                  if (!res.isSuccess && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: Colors.red.shade700,
                                        content: Text(res.error.message),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('بستن'),
          ),
        ],
      ),
    );
  }

  static Future<String?> _promptName(
      BuildContext context, String title, String hint,
      {String initialValue = ''}) async {
    final controller = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }
}
