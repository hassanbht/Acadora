import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/forms_controller.dart';
import '../data/forms_repository.dart';
import 'widgets/registration_form_details_sheet.dart';
import '../../staff/data/staff_repository.dart';

final formsInboxFilterProvider =
    StateProvider.autoDispose<String>((ref) => 'all');

class FormsInboxScreen extends ConsumerStatefulWidget {
  const FormsInboxScreen({super.key});

  @override
  ConsumerState<FormsInboxScreen> createState() => _FormsInboxScreenState();
}

class _FormsInboxScreenState extends ConsumerState<FormsInboxScreen> {
 // 'all', 'pending', 'approved', 'rejected'

  @override
  Widget build(BuildContext context) {
    final selectedFilter = ref.watch(formsInboxFilterProvider);
    final state = ref.watch(formsControllerProvider);
    final theme = Theme.of(context);

    final filteredList = state.submissions.where((s) {
      if (selectedFilter == 'all') return true;
      return s.status == selectedFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('صندوق کارتابل فرم‌ها و رضایت‌نامه‌ها'),
      ),
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.grey.shade50,
            child: Row(
              children: [
                _buildFilterChip('all', 'همه (${state.submissions.length})'),
                const SizedBox(width: 8),
                _buildFilterChip('pending', 'در انتظار بررسی'),
                const SizedBox(width: 8),
                _buildFilterChip('approved', 'تایید شده'),
              ],
            ),
          ),

          const Divider(height: 1),

          // Submissions List
          Expanded(
            child: filteredList.isEmpty
                ? const Center(child: Text('هیچ فرمی در این دسته‌بندی یافت نشد', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredList.length,
                    itemBuilder: (context, index) {
                      final item = filteredList[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.assignment, color: theme.colorScheme.primary, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.templateTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  _buildStatusBadge(item.status),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'تکمیل‌کننده: ${item.submitterName} • تاریخ: ${item.submittedAtJalali}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              ),
                              const SizedBox(height: 10),

                              // Hash integrity badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.fingerprint, size: 16, color: Colors.blueGrey),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'پلمپ امنیتی SHA-256: ${item.signatureHash.substring(0, 16)}...',
                                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Colors.blueGrey),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton.icon(
                                    onPressed: () {
                                      final regModel = ComprehensiveRegistrationModel(
                                        id: item.submissionId,
                                        trackingCode: 'REG-1405-${item.submissionId.toUpperCase()}',
                                        studentFullName: item.fieldValues['student_name'] ?? 'هنرجو',
                                        fatherName: item.fieldValues['father_name'] ?? 'ثبت‌شده',
                                        studentNationalCode: item.fieldValues['national_code'] ?? '۰۰۱۲۳۴۵۶۷۸',
                                        studentBirthDateJalali: '۱۳۹۲/۰۴/۱۵',
                                        homeAddress: item.fieldValues['address'] ?? 'تهران، آموزشگاه سیب',
                                        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
                                        mobilePhone: item.fieldValues['mobile_phone'] ?? '۰۹۱۲۱۱۱۰۰۰۱',
                                        referralSources: ['اینستاگرام', 'نزدیکی به منزل'],
                                        motivation: item.fieldValues['motivation'] ?? 'فراگیری هنر و خلاقیت دیجیتال',
                                        healthAndAllergies: item.fieldValues['health_notes'] ?? 'سلامت کامل، عدم حساسیت',
                                        livingSituation: item.fieldValues['living_situation'] ?? 'پدر و مادر',
                                        classId: 'cls-1',
                                        courseTitle: item.fieldValues['course_title'] ?? item.templateTitle,
                                        teacherName: item.fieldValues['teacher_name'] ?? 'استاد مهدی نادری',
                                        scheduleDays: 'پنج‌شنبه‌ها',
                                        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
                                        tuitionFeeTomans: 3200000,
                                        discountTomans: 200000,
                                        finalPayableTomans: 3000000,
                                        paymentMethod: 'pos',
                                        paymentRefNumber: 'POS-998877',
                                        parentName: item.submitterName,
                                        parentNationalCode: '۰۰۱۴۴۵۵۶۶۷',
                                        parentSignatureBase64: 'data:image/png;base64,signatureSeal',
                                        rulesAccepted: true,
                                        conductAccepted: true,
                                        sha256IntegrityHash: item.signatureHash,
                                        isSigned: true,
                                        signedAtJalali: item.submittedAtJalali,
                                      );
                                      RegistrationFormDetailsSheet.show(context, regModel);
                                    },
                                    icon: const Icon(Icons.visibility_outlined, size: 16, color: Color(0xFF0D9488)),
                                    label: const Text('مشاهده پرونده و فرم کامل', style: TextStyle(fontSize: 12, color: Color(0xFF0D9488))),
                                  ),
                                  if (item.status == 'pending') ...[
                                    Row(
                                      children: [
                                        OutlinedButton(
                                          onPressed: () {
                                            ref.read(formsControllerProvider.notifier).updateStatus(item.submissionId, 'rejected');
                                          },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.red,
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          ),
                                          child: const Text('رد', style: TextStyle(fontSize: 11)),
                                        ),
                                        const SizedBox(width: 6),
                                        ElevatedButton(
                                          onPressed: () {
                                            ref.read(formsControllerProvider.notifier).updateStatus(item.submissionId, 'approved');
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                backgroundColor: Color(0xFF10B981),
                                                content: Text('فرم با موفقیت تایید شد و به پرونده ضمیمه گردید.'),
                                              ),
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF0D9488),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                          child: const Text('تایید نهایی', style: TextStyle(fontSize: 11)),
                                        ),
                                      ],
                                    ),
                                  ],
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

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = ref.watch(formsInboxFilterProvider) == filterKey;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          ref.read(formsInboxFilterProvider.notifier).state = filterKey;
        }
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    return switch (status) {
      'approved' => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green.shade300),
          ),
          child: const Text('تایید شده', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      'rejected' => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.shade300),
          ),
          child: const Text('رد شده', style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      _ => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade300),
          ),
          child: Text('در انتظار بررسی', style: TextStyle(color: Colors.amber.shade900, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
    };
  }
}
