import 'package:flutter/material.dart';
import '../data/academic_repository.dart';

class CourseDetailsScreen extends StatefulWidget {
  final String? preselectedCourseId;

  const CourseDetailsScreen({
    super.key,
    this.preselectedCourseId,
  });

  @override
  State<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends State<CourseDetailsScreen> {
  final AcademicRepository _repo = AcademicRepository.instance;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  void _showAddOfferingDialog() {
    final formKey = GlobalKey<FormState>();
    final courses = _repo.courses;
    
    if (courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ابتدا باید یک دوره اولیه تعریف کنید')),
      );
      return;
    }

    String selectedCourseId = widget.preselectedCourseId ?? courses.first.id;
    final teacherController = TextEditingController(text: 'استاد علیرضا کاظمی');
    final durationController = TextEditingController(text: '36');
    final syllabusController = TextEditingController();
    final startDateController = TextEditingController(text: '۱۴۰۳/۰۶/۱۵');
    final capacityController = TextEditingController(text: '12');

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 520,
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.assignment_turned_in, color: Color(0xFF0D9488), size: 24),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'مشخص کردن جزئیات و مشخصات اجرایی دوره',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        DropdownButtonFormField<String>(
                          value: selectedCourseId,
                          decoration: InputDecoration(
                            labelText: 'انتخاب دوره *',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          items: courses.map((c) {
                            return DropdownMenuItem<String>(
                              value: c.id,
                              child: Text('${c.title} (${c.code})'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedCourseId = val);
                            }
                          },
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: teacherController,
                          decoration: InputDecoration(
                            labelText: 'توسط چه استادی؟ (استاد دوره) *',
                            hintText: 'مثال: استاد علیرضا کاظمی',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'نام استاد الزامی است' : null,
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: durationController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'چند ساعت؟ (مدت دوره) *',
                                  suffixText: 'ساعت',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                                validator: (v) => (v == null || int.tryParse(v) == null) ? 'تعداد ساعت معتبر وارد کنید' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: capacityController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'ظرفیت دوره *',
                                  suffixText: 'نفر',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                                validator: (v) => (v == null || int.tryParse(v) == null) ? 'ظرفیت معتبر وارد کنید' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: startDateController,
                          decoration: InputDecoration(
                            labelText: 'تاریخ شروع *',
                            hintText: 'مثال: ۱۴۰۳/۰۶/۱۵',
                            prefixIcon: const Icon(Icons.calendar_today, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'تاریخ شروع الزامی است' : null,
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: syllabusController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'چه سرفصل‌هایی دارد؟ (سرفصل‌های آموزشی) *',
                            hintText: 'مثال: لایه‌ها، ترکیب‌بندی، رنگ‌شناسی، طراحی کاراکتر و ساخت پورتفولیو...',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.all(12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'سرفصل‌ها الزامی است' : null,
                        ),
                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('انصراف'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () {
                                if (formKey.currentState!.validate()) {
                                  _repo.addOfferingDetail(
                                    courseId: selectedCourseId,
                                    teacherName: teacherController.text,
                                    durationHours: int.parse(durationController.text),
                                    syllabus: syllabusController.text,
                                    startDateJalali: startDateController.text,
                                    capacity: int.parse(capacityController.text),
                                  );
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('جزئیات دوره با موفقیت ثبت شد'),
                                      backgroundColor: Color(0xFF0D9488),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('ذخیره جزئیات دوره'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final offerings = _repo.offerings;

    return Scaffold(
      appBar: AppBar(
        title: const Text('جزئیات و مشخصات دوره — آکادورا'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_task),
            onPressed: _showAddOfferingDialog,
            tooltip: 'تعریف جدید جزئیات',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo.shade800, Colors.indigo.shade600],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.indigo.withOpacity(0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.tune, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'جزئیات اجرایی دوره‌ها',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'تعریف مدرس، تعداد ساعات کل، سرفصل‌های آموزشی، تاریخ شروع و ظرفیت کلاس',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _showAddOfferingDialog,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('ثبت جزئیات جدید', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.indigo.shade900,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          // Offerings List
          Expanded(
            child: offerings.isEmpty
                ? const Center(child: Text('هیچ جزئیاتی ثبت نشده است'))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: offerings.length,
                    itemBuilder: (context, index) {
                      final item = offerings[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.indigo.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.courseCode,
                                      style: TextStyle(
                                        color: Colors.indigo.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item.courseTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),

                              Wrap(
                                spacing: 16,
                                runSpacing: 8,
                                children: [
                                  _buildInfoChip(Icons.person, 'استاد: ${item.teacherName}', Colors.purple),
                                  _buildInfoChip(Icons.access_time, 'مدت: ${item.durationHours} ساعت', Colors.blue),
                                  _buildInfoChip(Icons.calendar_today, 'تاریخ شروع: ${item.startDateJalali}', Colors.amber.shade900),
                                  _buildInfoChip(Icons.groups, 'ظرفیت: ${item.capacity} نفر', Colors.teal),
                                ],
                              ),
                              const SizedBox(height: 12),

                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.format_list_bulleted, size: 16, color: Color(0xFF0D9488)),
                                        SizedBox(width: 6),
                                        Text('سرفصل‌های آموزشی دوره:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.syllabus,
                                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                                    ),
                                  ],
                                ),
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

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade800),
        ),
      ],
    );
  }
}
