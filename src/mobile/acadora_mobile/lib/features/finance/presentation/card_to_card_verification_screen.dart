import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../staff/application/staff_controller.dart';
import '../../staff/data/staff_repository.dart';
import '../../../core/jalali_utils.dart';
import '../../forms/presentation/widgets/registration_form_details_sheet.dart';

class CardToCardVerificationScreen extends ConsumerStatefulWidget {
  const CardToCardVerificationScreen({super.key});

  @override
  ConsumerState<CardToCardVerificationScreen> createState() =>
      _CardToCardVerificationScreenState();
}

class _CardToCardVerificationScreenState
    extends ConsumerState<CardToCardVerificationScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedFilter = 'pending'; // 'pending', 'approved', 'rejected', 'all'

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(staffControllerProvider.notifier).loadRegisteredForms();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }

  void _confirmApprovePayment(ComprehensiveRegistrationModel item) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.verified, color: Color(0xFF047857), size: 24),
            SizedBox(width: 8),
            Text(
              'تایید و تسویه واریزی کارت‌به‌کارت',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'آیا واریز فیش شماره «${item.paymentRefNumber}» مربوط به هنرجو «${item.studentFullName}» برای دوره «${item.courseTitle}» را تایید می‌نمایید؟',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مبلغ واریزی:', style: TextStyle(fontSize: 12)),
                      Text(
                        '${JalaliUtils.toPersianDigits(_formatNumber(item.finalPayableTomans))} تومان',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade900,
                            fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('شماره پیگیری:', style: TextStyle(fontSize: 12)),
                      Text(
                        item.paymentRefNumber,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                            fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'با تایید شما، وضعیت پرونده در کل سامانه به «تسویه شده» تغییر یافته و بدهی مالی هنرجو صفر می‌گردد.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(staffControllerProvider.notifier)
                  .verifyCardToCardPayment(
                    registrationId: item.id,
                    approve: true,
                    approvedBy: 'مدیر امور مالی آموزشگاه',
                  );
              if (res.isSuccess && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'واریزی کارت‌به‌کارت هنرجو «${item.studentFullName}» با موفقیت تایید و تسویه شد.'),
                    backgroundColor: const Color(0xFF047857),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: const Text('تایید و ثبت تسویه'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  void _promptRejectPayment(ComprehensiveRegistrationModel item) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text(
              'رد فیش واریزی کارت‌به‌کارت',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'علت عدم تایید فیش شماره «${item.paymentRefNumber}» مربوط به «${item.studentFullName}» را وارد نمایید:',
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'علت رد فیش *',
                hintText: 'مثال: عدم تطابق با گردش حساب / شماره پیگیری نامعتبر',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('لطفاً علت رد فیش را وارد نمایید'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              final res = await ref
                  .read(staffControllerProvider.notifier)
                  .verifyCardToCardPayment(
                    registrationId: item.id,
                    approve: false,
                    rejectReason: reason,
                    approvedBy: 'مدیر امور مالی آموزشگاه',
                  );
              if (res.isSuccess && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'فیش واریزی با علت «$reason» رد شد و به وضعیت نیازمند پیگیری رفت.'),
                    backgroundColor: Colors.red.shade800,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('ثبت رد فیش'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(staffControllerProvider);
    final theme = Theme.of(context);

    // Filter items: Only card-to-card registrations (or any registration that is pending financial review)
    final allCardPayments = state.registeredForms.where((f) {
      return f.paymentMethod == 'card_to_card' ||
          (!f.isPaymentApproved && f.paymentMethod != 'pos');
    }).toList();

    // Counts for KPI Cards
    final pendingCount = allCardPayments
        .where((f) => !f.isPaymentApproved && f.paymentRejectReason == null)
        .length;
    final pendingAmount = allCardPayments
        .where((f) => !f.isPaymentApproved && f.paymentRejectReason == null)
        .fold<int>(0, (sum, f) => sum + f.finalPayableTomans);

    final approvedCount =
        allCardPayments.where((f) => f.isPaymentApproved).length;
    final approvedAmount = allCardPayments
        .where((f) => f.isPaymentApproved)
        .fold<int>(0, (sum, f) => sum + f.finalPayableTomans);

    final rejectedCount = allCardPayments
        .where((f) => !f.isPaymentApproved && f.paymentRejectReason != null)
        .length;

    // Search and tab filtered list
    final query = _searchCtrl.text.trim().toLowerCase();
    final displayedList = allCardPayments.where((f) {
      // Tab filter
      if (_selectedFilter == 'pending') {
        if (f.isPaymentApproved || f.paymentRejectReason != null) return false;
      } else if (_selectedFilter == 'approved') {
        if (!f.isPaymentApproved) return false;
      } else if (_selectedFilter == 'rejected') {
        if (f.isPaymentApproved || f.paymentRejectReason == null) return false;
      }

      // Query filter
      if (query.isNotEmpty) {
        final matchesName = f.studentFullName.toLowerCase().contains(query);
        final matchesRef = f.paymentRefNumber.toLowerCase().contains(query);
        final matchesTracking = f.trackingCode.toLowerCase().contains(query);
        final matchesCourse = f.courseTitle.toLowerCase().contains(query);
        final matchesPhone = f.mobilePhone.contains(query);
        if (!matchesName &&
            !matchesRef &&
            !matchesTracking &&
            !matchesCourse &&
            !matchesPhone) {
          return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'کارتابل تایید واریزی‌های کارت‌به‌کارت',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              'بررسی شماره‌های پیگیری بانکی، تطابق فیش‌ها و صدور تسویه رسمی',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بروزرسانی داده‌ها از سرور',
            onPressed: () {
              ref.read(staffControllerProvider.notifier).loadRegisteredForms();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // KPI Summary Cards
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.grey.shade50,
            child: Row(
              children: [
                Expanded(
                  child: _buildKpiCard(
                    title: 'نیازمند بررسی مالی',
                    countText: '${JalaliUtils.toPersianDigits(pendingCount.toString())} فیش',
                    amountText: '${JalaliUtils.toPersianDigits(_formatNumber(pendingAmount))} ت',
                    color: Colors.amber.shade800,
                    bgColor: Colors.amber.shade50,
                    icon: Icons.hourglass_top,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildKpiCard(
                    title: 'تایید و تسویه شده',
                    countText: '${JalaliUtils.toPersianDigits(approvedCount.toString())} فیش',
                    amountText: '${JalaliUtils.toPersianDigits(_formatNumber(approvedAmount))} ت',
                    color: const Color(0xFF047857),
                    bgColor: Colors.green.shade50,
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildKpiCard(
                    title: 'رد شده / نیازمند اصلاح',
                    countText: '${JalaliUtils.toPersianDigits(rejectedCount.toString())} فیش',
                    amountText: 'مشاهده جزئیات',
                    color: Colors.red.shade700,
                    bgColor: Colors.red.shade50,
                    icon: Icons.cancel_outlined,
                  ),
                ),
              ],
            ),
          ),

          // Search and Filter Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'جستجوی نام هنرجو، شماره پیگیری بانکی، کد رهگیری...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter Segment Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.hourglass_empty, size: 16),
                  label: Text('در انتظار بررسی (${JalaliUtils.toPersianDigits(pendingCount.toString())})'),
                  selected: _selectedFilter == 'pending',
                  selectedColor: Colors.amber.shade100,
                  onSelected: (s) => setState(() => _selectedFilter = 'pending'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.verified, size: 16),
                  label: Text('تایید و تسویه شده (${JalaliUtils.toPersianDigits(approvedCount.toString())})'),
                  selected: _selectedFilter == 'approved',
                  selectedColor: Colors.green.shade100,
                  onSelected: (s) => setState(() => _selectedFilter = 'approved'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.cancel_outlined, size: 16),
                  label: Text('رد شده (${JalaliUtils.toPersianDigits(rejectedCount.toString())})'),
                  selected: _selectedFilter == 'rejected',
                  selectedColor: Colors.red.shade100,
                  onSelected: (s) => setState(() => _selectedFilter = 'rejected'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.list_alt, size: 16),
                  label: Text('همه موارد (${JalaliUtils.toPersianDigits(allCardPayments.length.toString())})'),
                  selected: _selectedFilter == 'all',
                  selectedColor: theme.colorScheme.primary.withOpacity(0.18),
                  onSelected: (s) => setState(() => _selectedFilter = 'all'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Divider(height: 1),

          // List of Receipt Cards
          Expanded(
            child: displayedList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          query.isNotEmpty
                              ? 'فیش واریزی با این مشخصات یافت نشد'
                              : (_selectedFilter == 'pending'
                                  ? 'هیچ فیش واریزی در انتظار بررسی مالی وجود ندارد'
                                  : 'موردی در این دسته یافت نشد'),
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'تراکنش‌های ثبت‌نام کارت‌به‌کارت بلافاصله در این کارتابل ثبت و قابل تایید هستند.',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: displayedList.length,
                    itemBuilder: (ctx, index) {
                      final item = displayedList[index];
                      return _buildReceiptCard(context, item, theme);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String countText,
    required String amountText,
    required Color color,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            countText,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.bold, color: color),
          ),
          Text(
            amountText,
            style: TextStyle(fontSize: 10, color: color.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptCard(
    BuildContext context,
    ComprehensiveRegistrationModel item,
    ThemeData theme,
  ) {
    final isApproved = item.isPaymentApproved;
    final isRejected = !isApproved && item.paymentRejectReason != null;

    final badgeColor = isApproved
        ? const Color(0xFF047857)
        : (isRejected ? Colors.red.shade800 : Colors.amber.shade900);
    final badgeBg = isApproved
        ? Colors.green.shade50
        : (isRejected ? Colors.red.shade50 : Colors.amber.shade50);
    final badgeBorder = isApproved
        ? Colors.green.shade300
        : (isRejected ? Colors.red.shade300 : Colors.amber.shade300);
    final statusText = isApproved
        ? 'تسویه شده (تایید مالی)'
        : (isRejected ? 'رد شده: ${item.paymentRejectReason}' : 'نیازمند بررسی مالی');

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isApproved
              ? Colors.green.shade200
              : (isRejected ? Colors.red.shade200 : Colors.amber.shade200),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Student name, Status Badge
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primary.withOpacity(0.12),
                  child: const Icon(Icons.person, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              item.studentFullName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: badgeBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isApproved
                                      ? Icons.check_circle
                                      : (isRejected
                                          ? Icons.cancel
                                          : Icons.schedule),
                                  size: 13,
                                  color: badgeColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  statusText,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: badgeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'دوره: ${item.courseTitle} • مدرس: ${item.teacherName} • کد رهگیری: ${item.trackingCode}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Prominent Payment Reference Box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long,
                          color: Color(0xFF0D9488), size: 20),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'شماره پیگیری واریز کارت‌به‌کارت:',
                            style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                          ),
                          const SizedBox(height: 2),
                          SelectableText(
                            item.paymentRefNumber.isNotEmpty
                                ? item.paymentRefNumber
                                : 'ثبت نشده',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: 'کپی شماره پیگیری',
                    onPressed: () {
                      Clipboard.setData(
                          ClipboardData(text: item.paymentRefNumber));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('شماره پیگیری در کلیپبورد کپی شد'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Amount, discount and contact details
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مبلغ نهایی پرداختی: ${JalaliUtils.toPersianDigits(_formatNumber(item.finalPayableTomans))} تومان',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      if (item.discountTomans > 0)
                        Text(
                          'تخفیف کسر شده: ${JalaliUtils.toPersianDigits(_formatNumber(item.discountTomans))} تومان',
                          style: TextStyle(
                              fontSize: 11, color: Colors.green.shade800),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'تماس: ${JalaliUtils.toPersianDigits(item.mobilePhone)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    Text(
                      'تاریخ: ${item.signedAtJalali ?? ""}',
                      style: TextStyle(
                          fontSize: 10, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ],
            ),

            if (item.paymentApprovedAtJalali != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified, size: 14, color: Color(0xFF047857)),
                    const SizedBox(width: 6),
                    Text(
                      'تایید شده در: ${item.paymentApprovedAtJalali} • توسط: ${item.paymentApprovedBy ?? "امور مالی"}',
                      style: TextStyle(
                          fontSize: 10,
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Action Buttons Row
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    RegistrationFormDetailsSheet.show(context, item);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('مشاهده کامل پرونده',
                      style: TextStyle(fontSize: 11)),
                ),
                const Spacer(),
                if (!isApproved) ...[
                  OutlinedButton.icon(
                    onPressed: () => _promptRejectPayment(item),
                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: const Text('رد فیش',
                        style: TextStyle(fontSize: 11, color: Colors.red)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _confirmApprovePayment(item),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('تایید و تسویه مالی',
                        style: TextStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF047857),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    onPressed: () => _promptRejectPayment(item),
                    icon: const Icon(Icons.undo, size: 14),
                    label: const Text('تغییر وضعیت به رد شده',
                        style: TextStyle(fontSize: 11)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
