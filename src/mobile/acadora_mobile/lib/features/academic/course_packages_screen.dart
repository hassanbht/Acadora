import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

final coursePackageIndexProvider = StateProvider.autoDispose<int>((ref) => 0);
final coursePackageAddonsProvider =
    StateProvider.autoDispose<Set<String>>((ref) => {});

class PackageAddonModel {
  final String id;
  final String title;
  final int priceTomans;
  final bool isMandatory;
  final String? description;

  PackageAddonModel({
    required this.id,
    required this.title,
    required this.priceTomans,
    this.isMandatory = false,
    this.description,
  });
}

class CoursePackageModel {
  final String id;
  final String title;
  final int sessionCount;
  final int validityDays;
  final int basePriceTomans;
  final int discountTomans;
  final List<PackageAddonModel> addons;

  CoursePackageModel({
    required this.id,
    required this.title,
    required this.sessionCount,
    required this.validityDays,
    required this.basePriceTomans,
    this.discountTomans = 0,
    this.addons = const [],
  });

  int get finalPriceTomans => basePriceTomans - discountTomans;
}

class CoursePackagesScreen extends ConsumerStatefulWidget {
  final List<CoursePackageModel>? samplePackages;
  final Function(CoursePackageModel package, List<String> selectedAddonIds)?
      onPurchase;

  const CoursePackagesScreen({
    super.key,
    this.samplePackages,
    this.onPurchase,
  });

  @override
  ConsumerState<CoursePackagesScreen> createState() =>
      _CoursePackagesScreenState();
}

class _CoursePackagesScreenState extends ConsumerState<CoursePackagesScreen> {
  late List<CoursePackageModel> _packages;

  @override
  void initState() {
    super.initState();
    _packages = widget.samplePackages ?? _getDefaultPackages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _packages.isNotEmpty) {
        final mandatory = _packages[0]
            .addons
            .where((a) => a.isMandatory)
            .map((a) => a.id)
            .toSet();
        ref.read(coursePackageAddonsProvider.notifier).state = mandatory;
      }
    });
  }

  List<CoursePackageModel> _getDefaultPackages() {
    return [
      CoursePackageModel(
        id: 'pkg-1',
        title: 'پکیج طلایی نقاشی و کاراکترسازی دیجیتال',
        sessionCount: 16,
        validityDays: 120,
        basePriceTomans: 1500000,
        discountTomans: 200000,
        addons: [
          PackageAddonModel(
              id: 'add-1',
              title: 'قلم نوری تخصصی کودک',
              priceTomans: 350000,
              isMandatory: false,
              description: 'سازگار با نرم‌افزارهای تبلت '),
          PackageAddonModel(
              id: 'add-2',
              title: 'کتابچه تمرین و کاراکترسازی',
              priceTomans: 100000,
              isMandatory: true,
              description: 'محتوای رسمی آکادمی'),
          PackageAddonModel(
              id: 'add-3',
              title: 'اشتراک گالری آنلاین آثار',
              priceTomans: 80000,
              isMandatory: false,
              description: 'نمایش دائمی آثار در پورتال والدین'),
        ],
      ),
      CoursePackageModel(
        id: 'pkg-2',
        title: 'پکیج استاندارد انیمیشن دوبعدی',
        sessionCount: 12,
        validityDays: 90,
        basePriceTomans: 1100000,
        discountTomans: 0,
        addons: [
          PackageAddonModel(
              id: 'add-4',
              title: 'فلش مموری پروژه‌ها و استوری‌بورد',
              priceTomans: 120000,
              isMandatory: false),
        ],
      ),
    ];
  }

  int _calculateTotalTomans(
      CoursePackageModel currentPkg, Set<String> selectedAddonIds) {
    int total = currentPkg.finalPriceTomans;
    for (final addon in currentPkg.addons) {
      if (selectedAddonIds.contains(addon.id)) {
        total += addon.priceTomans;
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final selectedPackageIndex = ref.watch(coursePackageIndexProvider);
    final selectedAddonIds = ref.watch(coursePackageAddonsProvider);
    final currentPkg =
        (_packages.isNotEmpty && selectedPackageIndex < _packages.length)
            ? _packages[selectedPackageIndex]
            : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('پکیج‌ها و بسته‌های آموزشی'),
      ),
      body: currentPkg == null
          ? const Center(child: Text('پکیجی یافت نشد'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Package Selector Carousel / Tabs
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(_packages.length, (index) {
                        final pkg = _packages[index];
                        final isSelected = selectedPackageIndex == index;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(pkg.title),
                            selected: isSelected,
                            selectedColor: AcadoraTheme.primary.withAlpha(50),
                            onSelected: (val) {
                              if (val) {
                                ref
                                    .read(coursePackageIndexProvider.notifier)
                                    .state = index;
                                final mandatory = _packages[index]
                                    .addons
                                    .where((a) => a.isMandatory)
                                    .map((a) => a.id)
                                    .toSet();
                                ref
                                    .read(coursePackageAddonsProvider.notifier)
                                    .state = mandatory;
                              }
                            },
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Main Package Card
                  Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                          color: AcadoraTheme.primary, width: 1.5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  currentPkg.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                              ),
                              if (currentPkg.discountTomans > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color:
                                        AcadoraTheme.errorColor.withAlpha(30),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'تخفیف ویژه ${JalaliUtils.toPersianDigits(currentPkg.discountTomans.toString())} تومان',
                                    style: const TextStyle(
                                        color: AcadoraTheme.errorColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildFeatureBadge(Icons.class_outlined,
                                  '${JalaliUtils.toPersianDigits(currentPkg.sessionCount.toString())} جلسه'),
                              const SizedBox(width: 8),
                              _buildFeatureBadge(Icons.timelapse_outlined,
                                  'اعتبار ${JalaliUtils.toPersianDigits(currentPkg.validityDays.toString())} روز'),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('قیمت پایه پکیج:'),
                              Text(
                                '${JalaliUtils.toPersianDigits(currentPkg.finalPriceTomans.toString())} تومان',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AcadoraTheme.primary,
                                    fontSize: 16),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    'اقلام جانبی و افزونه‌های آموزشی',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),

                  // Addons List
                  if (currentPkg.addons.isEmpty)
                    const Text('این پکیج فاقد اقلام جانبی است.')
                  else
                    ...currentPkg.addons.map((addon) {
                      final isChecked = selectedAddonIds.contains(addon.id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: CheckboxListTile(
                          value: isChecked,
                          title: Text(addon.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: addon.description != null
                              ? Text(addon.description!,
                                  style: const TextStyle(fontSize: 12))
                              : null,
                          secondary: Text(
                            '+ ${JalaliUtils.toPersianDigits(addon.priceTomans.toString())} تومان',
                            style: TextStyle(
                              color: addon.isMandatory
                                  ? Colors.grey
                                  : AcadoraTheme.secondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          onChanged: addon.isMandatory
                              ? null // Mandatory addons cannot be unchecked
                              : (bool? value) {
                                  final current = Set<String>.from(
                                      ref.read(coursePackageAddonsProvider));
                                  if (value == true) {
                                    current.add(addon.id);
                                  } else {
                                    current.remove(addon.id);
                                  }
                                  ref
                                      .read(
                                          coursePackageAddonsProvider.notifier)
                                      .state = current;
                                },
                        ),
                      );
                    }),

                  const SizedBox(height: 24),

                  // Total & Purchase Button
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AcadoraTheme.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withAlpha(15),
                            blurRadius: 8,
                            offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('مجموع قابل پرداخت:',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 15)),
                            Text(
                              '${JalaliUtils.toPersianDigits(_calculateTotalTomans(currentPkg, selectedAddonIds).toString())} تومان',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: AcadoraTheme.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            widget.onPurchase
                                ?.call(currentPkg, selectedAddonIds.toList());
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'فاکتور پکیج «${currentPkg.title}» با موفقیت صادر گردید.'),
                                backgroundColor: AcadoraTheme.successColor,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('صدور فاکتور و پرداخت آنلاین'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildFeatureBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.withAlpha(30),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey[700]),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: Colors.grey[800], fontSize: 12)),
        ],
      ),
    );
  }
}
