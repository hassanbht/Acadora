import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/services/certificate_pdf_service.dart';
import '../../academic/data/academic_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../evaluations/digital_certificate_viewer_screen.dart';
import '../data/certificates_repository.dart';
import '../application/certificates_controller.dart';
import 'widgets/create_edit_certificate_dialog.dart';

final courseCertificatesSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

final courseCertificatesCourseFilterProvider =
    StateProvider.autoDispose<String>((ref) => 'all');

class CourseCertificatesManagementScreen extends ConsumerStatefulWidget {
  final String? initialCourseId;

  const CourseCertificatesManagementScreen({
    super.key,
    this.initialCourseId,
  });

  @override
  ConsumerState<CourseCertificatesManagementScreen> createState() =>
      _CourseCertificatesManagementScreenState();
}

class _CourseCertificatesManagementScreenState
    extends ConsumerState<CourseCertificatesManagementScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.initialCourseId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(courseCertificatesCourseFilterProvider.notifier).state =
            widget.initialCourseId!;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final academicRepo = ref.watch(academicRepositoryProvider);
    final coursesMap = <String, String>{
      'all': 'همه دوره‌ها',
      for (final c in academicRepo.courses) c.id: c.title,
    };

    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final issuerName = user?.fullName ?? '';

    final certState = ref.watch(certificatesControllerProvider);
    final selectedCourseId = ref.watch(courseCertificatesCourseFilterProvider);
    final searchQuery = ref.watch(courseCertificatesSearchProvider);
    final certificates = certState.certificates.where((c) {
      if (selectedCourseId != 'all' && c.courseId != selectedCourseId) return false;
      if (searchQuery.isNotEmpty &&
          !c.studentName.toLowerCase().contains(searchQuery.toLowerCase()) &&
          !c.certificateNumber.toLowerCase().contains(searchQuery.toLowerCase()) &&
          !c.courseTitle.toLowerCase().contains(searchQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت و صدور گواهی‌نامه‌های دوره'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'راهنمای گواهی‌نامه‌ها',
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateDialog(issuerName),
        icon: const Icon(Icons.workspace_premium),
        label: const Text('صدور گواهی‌نامه جدید'),
        backgroundColor: const Color(0xFFD97706),
      ),
      body: Column(
        children: [
          // ۱. بنر طلایی خلاصه آمار مدارک
          _buildStatsBanner(certState.certificates.length),

          // ۲. نوار جستجو و فیلتر دوره‌ها
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => ref.read(courseCertificatesSearchProvider.notifier).state = val.trim(),
                  decoration: InputDecoration(
                    hintText: 'جستجو بر اساس نام هنرجو، نام دوره یا کد رهگیری...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  ),
                ),
                const SizedBox(height: 8),

                // فیلتر چیپ‌های دوره
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: coursesMap.entries.map((e) {
                      final isSelected = selectedCourseId == e.key;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(e.value, style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                          selected: isSelected,
                          selectedColor: const Color(0xFFD97706).withOpacity(0.15),
                          labelStyle: TextStyle(
                            color: isSelected ? const Color(0xFF92400E) : Colors.black87,
                          ),
                          onSelected: (val) {
                            if (val) ref.read(courseCertificatesCourseFilterProvider.notifier).state = e.key;
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // ۳. لیست گواهی‌نامه‌های رسمی
          Expanded(
            child: certificates.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.workspace_premium_outlined, size: 54, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text('گواهی‌نامه‌ای با این مشخصات یافت نشد', style: TextStyle(color: Colors.grey, fontSize: 13)),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _openCreateDialog(issuerName),
                          icon: const Icon(Icons.add),
                          label: const Text('صدور اولین گواهی‌نامه'),
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: certificates.length,
                    itemBuilder: (context, index) {
                      final cert = certificates[index];
                      return _buildCertificateCard(cert, issuerName);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsBanner(int totalCount) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF78350F), Color(0xFFB45309), Color(0xFFD97706)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB45309).withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.workspace_premium, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'سامانه استعلام و صدور گواهی‌نامه‌های پایان دوره',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  'کلیه مدارک دارای مهر اصالت دیجیتال، QR کد و شناسه یکتای قابل استعلام هستند.',
                  style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  JalaliUtils.toPersianDigits(totalCount.toString()),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFFB45309)),
                ),
                const Text('مدرک صادرشده', style: TextStyle(fontSize: 9, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCertificateCard(CourseCertificateModel cert, String issuerName) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: const Color(0xFFD97706).withOpacity(0.4),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Certificate Number & Grade Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified, color: Color(0xFFD97706), size: 18),
                    const SizedBox(width: 6),
                    Text(
                      cert.certificateNumber,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace'),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                  ),
                  child: Text(
                    'رتبه: ${cert.grade} (${JalaliUtils.toPersianDigits(cert.scorePercent.toString())}٪)',
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Student Name & Course
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFD97706).withOpacity(0.12),
                  child: const Icon(Icons.person, color: Color(0xFFB45309)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cert.studentName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Text(
                        cert.courseTitle,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Details Chips
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _buildInfoChip(Icons.access_time, '${JalaliUtils.toPersianDigits(cert.courseHours.toString())} ساعت آموزشی'),
                _buildInfoChip(Icons.school_outlined, 'مربی: ${cert.instructorName}'),
                _buildInfoChip(Icons.calendar_today_outlined, 'صدور: ${cert.issueDateJalali}'),
              ],
            ),

            const Divider(height: 22),

            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFD97706), size: 20),
                  tooltip: 'صدور و اشتراک PDF مدرک',
                  onPressed: () {
                    CertificatePdfService.showExportAndShareSheet(
                      context,
                      CertificateModel(
                        certificateNumber: cert.certificateNumber,
                        studentFullName: cert.studentName,
                        courseTitle: cert.courseTitle,
                        teacherName: cert.instructorName,
                        grade: cert.grade,
                        scorePercent: cert.scorePercent,
                        issueDate: cert.issueDate,
                        verificationUrl: cert.verificationUrl,
                      ),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  tooltip: 'حذف مدرک',
                  onPressed: () => _confirmDeleteCertificate(cert),
                ),
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  onPressed: () => _openEditDialog(cert, issuerName),
                  icon: const Icon(Icons.edit, size: 15),
                  label: const Text('ویرایش', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _viewCertificateScreen(cert),
                  icon: const Icon(Icons.workspace_premium, size: 16),
                  label: const Text('مشاهده سند رسمی', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.grey.shade700),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, color: Colors.grey.shade800)),
        ],
      ),
    );
  }

  void _openCreateDialog(String issuerName) {
    final selectedCourseId = ref.read(courseCertificatesCourseFilterProvider);
    showDialog(
      context: context,
      builder: (ctx) => CreateEditCertificateDialog(
        defaultCourseId: selectedCourseId != 'all' ? selectedCourseId : null,
        defaultInstructorName: issuerName,
      ),
    );
  }

  void _openEditDialog(CourseCertificateModel cert, String issuerName) {
    showDialog(
      context: context,
      builder: (ctx) => CreateEditCertificateDialog(
        existingCertificate: cert,
        defaultInstructorName: issuerName,
      ),
    );
  }

  void _viewCertificateScreen(CourseCertificateModel cert) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DigitalCertificateViewerScreen(
          sampleCertificate: CertificateModel(
            certificateNumber: cert.certificateNumber,
            studentFullName: cert.studentName,
            courseTitle: cert.courseTitle,
            teacherName: cert.instructorName,
            grade: cert.grade,
            scorePercent: cert.scorePercent,
            issueDate: cert.issueDate,
            verificationUrl: cert.verificationUrl,
          ),
        ),
      ),
    );
  }

  void _confirmDeleteCertificate(CourseCertificateModel cert) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف گواهی‌نامه رسمی'),
        content: Text('آیا از ابطال و حذف گواهی‌نامه ${cert.studentName} با شماره ${cert.certificateNumber} اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              await ref.read(certificatesControllerProvider.notifier).deleteCertificate(cert.certificateId);
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('گواهی‌نامه با موفقیت حذف گردید')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید حذف'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('راهنمای گواهی‌نامه‌های رسمی دوره'),
        content: const Text(
          'کلیه گواهی‌نامه‌های صادره از سوی آموزشگاه دارای کد رهگیری اختصاصی و QR کد تایید اصالت برخط هستند. پس از صدور، اولیا و هنرجویان می‌توانند در پرتال خود نسخه دیجیتال یا چاپی PDF را دریافت نمایند.',
        ),
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('متوجه شدم')),
        ],
      ),
    );
  }
}
