import 'package:flutter/material.dart';
import '../../../registration/application/registration_wizard_controller.dart';
import '../../../registration/presentation/registration_wizard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/staff_controller.dart';
import '../../data/staff_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../forms/presentation/widgets/registration_form_details_sheet.dart';
import 'comprehensive_enrollment_screen.dart';
import '../../../finance/presentation/card_to_card_verification_screen.dart';

import '../../application/registered_enrollments_controller.dart';

class RegisteredEnrollmentsScreen extends ConsumerStatefulWidget {
  const RegisteredEnrollmentsScreen({super.key});

  @override
  ConsumerState<RegisteredEnrollmentsScreen> createState() =>
      _RegisteredEnrollmentsScreenState();
}

class _RegisteredEnrollmentsScreenState
    extends ConsumerState<RegisteredEnrollmentsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(staffControllerProvider);
    final filterState = ref.watch(registeredEnrollmentsControllerProvider);
    final filterNotifier =
        ref.read(registeredEnrollmentsControllerProvider.notifier);
    final theme = Theme.of(context);

    // Deduplicate in-memory forms list to guarantee zero duplicate rows
    final seen = <String>{};
    final uniqueForms = state.registeredForms.where((item) {
      final key = '${item.studentNationalCode}_${item.courseTitle}';
      if (seen.contains(item.id) ||
          seen.contains(item.trackingCode) ||
          (item.studentNationalCode.isNotEmpty && seen.contains(key))) {
        return false;
      }
      if (item.id.isNotEmpty) seen.add(item.id);
      if (item.trackingCode.isNotEmpty) seen.add(item.trackingCode);
      if (item.studentNationalCode.isNotEmpty) seen.add(key);
      return true;
    }).toList();

    final filteredList = uniqueForms.where((item) {
      // Search filter
      final q = filterState.searchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        final matchesName = item.studentFullName.toLowerCase().contains(q);
        final matchesCode = item.studentNationalCode.contains(q);
        final matchesCourse = item.courseTitle.toLowerCase().contains(q);
        final matchesTracking = item.trackingCode.toLowerCase().contains(q);
        final matchesPhone = item.mobilePhone.contains(q);
        if (!matchesName &&
            !matchesCode &&
            !matchesCourse &&
            !matchesTracking &&
            !matchesPhone) {
          return false;
        }
      }

      // Filter chips
      if (filterState.selectedFilter == 'pos' && item.paymentMethod != 'pos') {
        return false;
      }
      if (filterState.selectedFilter == 'other' && item.paymentMethod == 'pos') {
        return false;
      }
      if (filterState.selectedFilter == 'discounted' &&
          item.discountTomans <= 0) {
        return false;
      }

      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'پرونده‌ها و فرم‌های ثبت‌نام',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              'آموزشگاه هنرهای تجسمی سیب • مدیریت پذیرش و بایگانی اسناد',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.fact_check_outlined),
            tooltip: 'کارتابل بررسی و تایید مالی فیش‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CardToCardVerificationScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بروزرسانی لیست',
            onPressed: () {
              ref.read(staffControllerProvider.notifier).loadRegisteredForms();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push<ComprehensiveRegistrationModel?>(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  const RegistrationWizardScreen(mode: RegistrationMode.staff),
            ),
          );
          if (result != null) {
            ref.read(staffControllerProvider.notifier).loadRegisteredForms();
          }
        },
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('ثبت‌نام جدید'),
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) => filterNotifier.setSearchQuery(val),
                  decoration: InputDecoration(
                    hintText:
                        'جستجو بر اساس نام هنرجو، کدملی، شماره همراه یا کد پیگیری...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: filterState.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              filterNotifier.clearSearch();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text(
                            'همه (${JalaliUtils.toPersianDigits(state.registeredForms.length.toString())})'),
                        selected: filterState.selectedFilter == 'all',
                        selectedColor:
                            theme.colorScheme.primary.withOpacity(0.18),
                        onSelected: (_) =>
                            filterNotifier.setSelectedFilter('all'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('کارت‌خوان POS'),
                        selected: filterState.selectedFilter == 'pos',
                        selectedColor: Colors.teal.shade100,
                        onSelected: (_) =>
                            filterNotifier.setSelectedFilter('pos'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('نقدی / فیش واریزی'),
                        selected: filterState.selectedFilter == 'other',
                        selectedColor: Colors.amber.shade100,
                        onSelected: (_) =>
                            filterNotifier.setSelectedFilter('other'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('دارای تخفیف'),
                        selected: filterState.selectedFilter == 'discounted',
                        selectedColor: Colors.purple.shade100,
                        onSelected: (_) =>
                            filterNotifier.setSelectedFilter('discounted'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Registrations List or Empty State
          Expanded(
            child: filteredList.isEmpty
                ? _buildEmptyState(theme, state.registeredForms.isEmpty)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                    itemCount: filteredList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filteredList[index];
                      return _buildRegistrationCard(context, item, theme);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isOverallEmpty) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.folder_open_outlined,
                size: 64,
                color: Color(0xFF0D9488),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isOverallEmpty
                  ? 'هنوز پرونده ثبت‌نامی در سامانه ثبت نشده است'
                  : 'موردی منطبق با جستجوی شما یافت نشد',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isOverallEmpty
                  ? 'برای ثبت‌نام هنرجوی جدید و تکمیل فرم جامع ۵ مرحله‌ای، روی دکمه زیر کلیک کنید.'
                  : 'لطفاً عبارت جستجو را تغییر دهید یا فیلترها را پاک نمایید.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            if (isOverallEmpty) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const RegistrationWizardScreen(mode: RegistrationMode.staff),
                    ),
                  );
                  ref
                      .read(staffControllerProvider.notifier)
                      .loadRegisteredForms();
                },
                icon: const Icon(Icons.add),
                label: const Text('ثبت‌نام هنرجوی جدید'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRegistrationCard(
    BuildContext context,
    ComprehensiveRegistrationModel item,
    ThemeData theme,
  ) {
    final isSettled = item.isPaymentApproved || item.paymentMethod == 'pos';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Student name, Tracking code badge, Date
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primary.withOpacity(0.12),
                  foregroundColor: theme.colorScheme.primary,
                  radius: 20,
                  child: const Icon(Icons.person, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.studentFullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isSettled
                                  ? Colors.green.shade50
                                  : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isSettled
                                    ? Colors.green.shade300
                                    : Colors.amber.shade300,
                              ),
                            ),
                            child: Text(
                              isSettled ? 'تسویه شده' : 'نیازمند بررسی مالی',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isSettled
                                    ? Colors.green.shade800
                                    : Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'کد پیگیری: ${item.trackingCode} • ${item.signedAtJalali ?? ""}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Key Info Grid
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    Icons.school_outlined,
                    'کلاس انتخابی',
                    item.courseTitle,
                    subtext: item.teacherName,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    Icons.badge_outlined,
                    'کد ملی هنرجو',
                    JalaliUtils.toPersianDigits(item.studentNationalCode),
                    subtext: 'فرزند ${item.fatherName}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    Icons.phone_android_outlined,
                    'شماره تماس',
                    JalaliUtils.toPersianDigits(item.mobilePhone),
                    subtext: 'ولی: ${item.parentName}',
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    Icons.payments_outlined,
                    'شهریه پرداختی',
                    '${JalaliUtils.toPersianDigits(_formatNumber(item.finalPayableTomans))} تومان',
                    subtext: item.discountTomans > 0
                        ? 'تخفیف: ${JalaliUtils.toPersianDigits(_formatNumber(item.discountTomans))} ت'
                        : _getPaymentMethodLabel(item.paymentMethod),
                    isBoldValue: true,
                    valueColor: const Color(0xFF047857),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Action Buttons: View Details, Edit, Delete
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isSettled) ...[
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CardToCardVerificationScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.fact_check_outlined, size: 15),
                    label: const Text('بررسی و تایید مالی',
                        style: TextStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // View Full Form Sheet
                OutlinedButton.icon(
                  onPressed: () {
                    RegistrationFormDetailsSheet.show(context, item);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('مشاهده کامل',
                      style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(width: 8),

                // Edit Form
                ElevatedButton.icon(
                  onPressed: () async {
                    final updated =
                        await Navigator.push<ComprehensiveRegistrationModel?>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ComprehensiveEnrollmentScreen(
                          existingRegistration: item,
                        ),
                      ),
                    );
                    if (updated != null && context.mounted) {
                      ref
                          .read(staffControllerProvider.notifier)
                          .loadRegisteredForms();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'پرونده «${updated.studentFullName}» با موفقیت بروزرسانی شد.'),
                          backgroundColor: const Color(0xFF047857),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('ویرایش', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(width: 8),

                // Delete Form with Confirmation
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.red, size: 20),
                  tooltip: 'حذف پرونده',
                  onPressed: () => _confirmDeleteRegistration(context, item),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(
    IconData icon,
    String title,
    String value, {
    String? subtext,
    bool isBoldValue = false,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.blueGrey),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isBoldValue ? FontWeight.bold : FontWeight.w600,
                  color: valueColor ?? Colors.black87,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtext != null && subtext.isNotEmpty)
                Text(
                  subtext,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmDeleteRegistration(
    BuildContext context,
    ComprehensiveRegistrationModel item,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 26),
            SizedBox(width: 8),
            Text('تایید حذف پرونده ثبت‌نام',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'آیا از حذف پرونده ثبت‌نام هنرجو «${item.studentFullName}» (کد پیگیری: ${item.trackingCode}) اطمینان دارید؟\nاین عملیات قابل بازگشت نیست.',
          style: const TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(staffControllerProvider.notifier)
                  .deleteRegistration(
                    item.id,
                    trackingCode: item.trackingCode,
                  );

              if (context.mounted) {
                if (res.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'پرونده ثبت‌نام «${item.studentFullName}» با موفقیت حذف گردید.'),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res.error.message),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('بله، حذف شود'),
          ),
        ],
      ),
    );
  }

  String _getPaymentMethodLabel(String method) {
    switch (method) {
      case 'pos':
        return 'کارت‌خوان POS';
      case 'cash':
        return 'نقدی صندوق';
      case 'card_to_card':
        return 'کارت به کارت';
      case 'online':
        return 'آنلاین';
      default:
        return method;
    }
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
