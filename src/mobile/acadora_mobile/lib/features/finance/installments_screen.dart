import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../../core/network/api_client.dart';
import 'presentation/widgets/payping_payment_sheet.dart';

enum InstallmentMobileStatus { paid, pending, overdue }

class InstallmentItemModel {
  final String id;
  final int installmentNumber;
  final int totalInstallments;
  final int amountTomans;
  final int paidAmountTomans;
  final int penaltyTomans;
  final DateTime dueDate;
  final DateTime? paidDate;
  final InstallmentMobileStatus status;

  /// Phase 4: the server invoice this installment belongs to (online payment always pays an invoice; the installment
  /// id was previously sent as if it were an invoice id).
  final String? invoiceId;

  InstallmentItemModel({
    required this.id,
    this.invoiceId,
    required this.installmentNumber,
    required this.totalInstallments,
    required this.amountTomans,
    this.paidAmountTomans = 0,
    this.penaltyTomans = 0,
    required this.dueDate,
    this.paidDate,
    required this.status,
  });
}

class InstallmentsScreen extends StatefulWidget {
  final String invoiceTitle;
  final String? invoiceId;
  final List<InstallmentItemModel>? sampleInstallments;
  final Function(InstallmentItemModel installment)? onPay;

  const InstallmentsScreen({
    super.key,
    this.invoiceTitle = 'شهریه دوره انیمیشن و جلوه‌های ویژه',
    this.invoiceId,
    this.sampleInstallments,
    this.onPay,
  });

  @override
  State<InstallmentsScreen> createState() => _InstallmentsScreenState();
}

class _InstallmentsScreenState extends State<InstallmentsScreen> {
  late List<InstallmentItemModel> _installments;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _installments = widget.sampleInstallments ?? [];
    if (widget.sampleInstallments == null) {
      if (widget.invoiceId != null && widget.invoiceId!.isNotEmpty) {
        _loadServerInstallments();
      } else {
        _installments = _getDefaultInstallments();
      }
    }
  }

  Future<void> _loadServerInstallments() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final res = await ApiClient().get<List<InstallmentItemModel>>(
        '/api/v1/parent/installments',
        queryParameters: {'invoiceId': widget.invoiceId},
        fromJson: (json) {
          final list = json as List;
          return list.map((item) {
            final m = item as Map<String, dynamic>;
            final statusStr = m['status']?.toString().toLowerCase() ?? 'pending';
            final status = statusStr == 'paid'
                ? InstallmentMobileStatus.paid
                : (statusStr == 'overdue' ? InstallmentMobileStatus.overdue : InstallmentMobileStatus.pending);
            return InstallmentItemModel(
              id: m['id']?.toString() ?? '',
              invoiceId: m['invoiceId']?.toString() ?? widget.invoiceId,
              installmentNumber: (m['installmentNumber'] as num?)?.toInt() ?? 1,
              totalInstallments: list.length,
              amountTomans: (m['amountTomans'] as num?)?.toInt() ?? 0,
              paidAmountTomans: (m['paidAmountTomans'] as num?)?.toInt() ?? 0,
              dueDate: m['dueDateUtc'] != null ? DateTime.tryParse(m['dueDateUtc'].toString()) ?? DateTime.now() : DateTime.now(),
              status: status,
            );
          }).toList();
        },
      );

      if (res.isSuccess && mounted) {
        setState(() {
          _installments = res.value;
          _isLoading = false;
        });
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        if (_installments.isEmpty) {
          _installments = _getDefaultInstallments();
        }
        _isLoading = false;
      });
    }
  }

  List<InstallmentItemModel> _getDefaultInstallments() {
    final now = DateTime.now();
    return [
      InstallmentItemModel(
        id: 'inst-1',
        installmentNumber: 1,
        totalInstallments: 3,
        amountTomans: 600000,
        paidAmountTomans: 600000,
        dueDate: now.subtract(const Duration(days: 30)),
        paidDate: now.subtract(const Duration(days: 32)),
        status: InstallmentMobileStatus.paid,
      ),
      InstallmentItemModel(
        id: 'inst-2',
        installmentNumber: 2,
        totalInstallments: 3,
        amountTomans: 600000,
        paidAmountTomans: 0,
        dueDate: now.add(const Duration(days: 5)),
        status: InstallmentMobileStatus.pending,
      ),
      InstallmentItemModel(
        id: 'inst-3',
        installmentNumber: 3,
        totalInstallments: 3,
        amountTomans: 600000,
        paidAmountTomans: 0,
        dueDate: now.add(const Duration(days: 35)),
        status: InstallmentMobileStatus.pending,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    int totalRemaining = 0;
    for (final inst in _installments) {
      if (inst.status != InstallmentMobileStatus.paid) {
        totalRemaining += (inst.amountTomans - inst.paidAmountTomans + inst.penaltyTomans);
      }
    }

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('برنامه اقساط و پرداختی‌ها')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('برنامه اقساط و پرداختی‌ها'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Invoice Summary Card
            Card(
              color: AcadoraTheme.primaryDark,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.invoiceTitle,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('مجموع مانده اقساط:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        Text(
                          '${JalaliUtils.toPersianDigits(totalRemaining.toString())} تومان',
                          style: const TextStyle(color: AcadoraTheme.accent, fontWeight: FontWeight.bold, fontSize: 17),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'جدول زمان‌بندی اقساط',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 12),

            // Timeline of Installments
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _installments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final inst = _installments[index];
                return _buildInstallmentCard(inst);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstallmentCard(InstallmentItemModel inst) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (inst.status) {
      case InstallmentMobileStatus.paid:
        statusColor = AcadoraTheme.successColor;
        statusText = 'تسویه شده';
        statusIcon = Icons.check_circle;
        break;
      case InstallmentMobileStatus.overdue:
        statusColor = AcadoraTheme.errorColor;
        statusText = 'دارای دیرکرد';
        statusIcon = Icons.warning_amber_rounded;
        break;
      case InstallmentMobileStatus.pending:
        statusColor = AcadoraTheme.accent;
        statusText = 'در انتظار سررسید';
        statusIcon = Icons.schedule;
        break;
    }

    final isPayable = inst.status != InstallmentMobileStatus.paid;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AcadoraTheme.primary.withAlpha(40),
                      child: Text(
                        JalaliUtils.toPersianDigits(inst.installmentNumber.toString()),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AcadoraTheme.primary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'قسط ${JalaliUtils.toPersianDigits(inst.installmentNumber.toString())} از ${JalaliUtils.toPersianDigits(inst.totalInstallments.toString())}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'سررسید: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(inst.dueDate))}',
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
                Text(
                  '${JalaliUtils.toPersianDigits(inst.amountTomans.toString())} تومان',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            if (inst.penaltyTomans > 0) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('جریمه دیرکرد:', style: TextStyle(color: AcadoraTheme.errorColor, fontSize: 12)),
                  Text(
                    '+ ${JalaliUtils.toPersianDigits(inst.penaltyTomans.toString())} تومان',
                    style: const TextStyle(color: AcadoraTheme.errorColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ],
              ),
            ],
            if (isPayable) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  widget.onPay?.call(inst);
                  PayPingPaymentSheet.show(
                    context,
                    amountTomans: inst.amountTomans + inst.penaltyTomans,
                    title: 'پرداخت قسط شماره ${JalaliUtils.toPersianDigits(inst.installmentNumber.toString())}',
                    invoiceId: inst.invoiceId,
                    onPaymentSuccess: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('پرداخت قسط شماره ${JalaliUtils.toPersianDigits(inst.installmentNumber.toString())} با موفقیت در درگاه پی‌پینگ انجام شد.'),
                          backgroundColor: AcadoraTheme.successColor,
                        ),
                      );
                    },
                  );
                },
                icon: const Icon(Icons.payment, size: 16),
                label: const Text('پرداخت آنلاین این قسط'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
