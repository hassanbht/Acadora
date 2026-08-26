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
  final List<String> _categories = ['همه', 'ابزارهای دیجیتال', 'سازهای موسیقی', 'تجهیزات عکاسی'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(equipmentControllerProvider);
    final theme = Theme.of(context);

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
                children: _categories.map((cat) {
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
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredAssets.length,
                        itemBuilder: (context, index) {
                          final asset = filteredAssets[index];
                          return AssetCardWidget(
                            asset: asset,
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
