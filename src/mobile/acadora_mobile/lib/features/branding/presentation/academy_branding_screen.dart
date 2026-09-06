import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/branding_controller.dart';
import '../data/branding_repository.dart';
import 'widgets/color_palette_picker.dart';

final academyBrandingPreviewNotifierProvider =
    StateProvider.autoDispose<int>((ref) => 0);

class AcademyBrandingScreen extends ConsumerStatefulWidget {
  const AcademyBrandingScreen({super.key});

  @override
  ConsumerState<AcademyBrandingScreen> createState() => _AcademyBrandingScreenState();
}

class _AcademyBrandingScreenState extends ConsumerState<AcademyBrandingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _faNameController = TextEditingController();
  final _enNameController = TextEditingController();
  final _domainController = TextEditingController();
  final _watermarkController = TextEditingController();
  final _studentLabelController = TextEditingController(text: 'هنرجو');

  static const List<String> _commonStudentLabels = [
    'هنرجو',
    'زبان‌آموز',
    'دانش‌آموز',
    'کارآموز',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final b = ref.read(brandingControllerProvider).branding;
      if (b != null) {
        _faNameController.text = b.academyNamePersian;
        _enNameController.text = b.academyNameEnglish;
        _domainController.text = b.customDomain;
        _watermarkController.text = b.receiptWatermarkText;
        _studentLabelController.text = b.studentLabel.isNotEmpty ? b.studentLabel : 'هنرجو';
      }
    });
  }

  @override
  void dispose() {
    _faNameController.dispose();
    _enNameController.dispose();
    _domainController.dispose();
    _watermarkController.dispose();
    _studentLabelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(academyBrandingPreviewNotifierProvider);
    final state = ref.watch(brandingControllerProvider);
    final theme = Theme.of(context);
    final branding = state.branding;

    // Convert hex string to color
    final primaryColor = _hexToColor(state.selectedPrimaryHex);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تنظیمات وایت‌لیبل، هویت بصری و دامنه اختصاصی'),
      ),
      body: state.isLoading && branding == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Live Theme Preview Banner
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            primaryColor,
                            _hexToColor(state.selectedSecondaryHex),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.school, color: Colors.white, size: 28),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _faNameController.text.isNotEmpty
                                          ? _faNameController.text
                                          : (branding?.academyNamePersian ?? 'آکادمی تخصصی هنر'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _enNameController.text.isNotEmpty
                                          ? _enNameController.text
                                          : (branding?.academyNameEnglish ?? 'Acadora Academy'),
                                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.public, color: Colors.white70, size: 14),
                                const SizedBox(width: 6),
                                Text(
                                  'https://${_domainController.text.isNotEmpty ? _domainController.text : "portal.myacademy.ir"}',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Color Palette Selector
                    ColorPalettePicker(
                      selectedHex: state.selectedPrimaryHex,
                      onSelectPreset: (preset) {
                        ref.read(brandingControllerProvider.notifier).selectPreset(preset);
                      },
                    ),

                    const SizedBox(height: 24),
                    const Text('مشخصات برند و تابلو آموزشگاه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _faNameController,
                      decoration: InputDecoration(
                        labelText: 'نام رسمی آموزشگاه (فارسی) *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onChanged: (v) => ref.read(academyBrandingPreviewNotifierProvider.notifier).state++,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'نام فارسی الزامی است' : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _enNameController,
                      decoration: InputDecoration(
                        labelText: 'نام آموزشگاه (انگلیسی / لاتین) *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onChanged: (v) => ref.read(academyBrandingPreviewNotifierProvider.notifier).state++,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'نام انگلیسی الزامی است' : null,
                    ),

                    const SizedBox(height: 24),
                    const Text('دامنه اختصاصی و گواهی امنیتی SSL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _domainController,
                            decoration: InputDecoration(
                              labelText: 'دامنه اختصاصی (Custom Domain)',
                              hintText: 'portal.myacademy.ir',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                            onChanged: (v) => ref.read(academyBrandingPreviewNotifierProvider.notifier).state++,
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () async {
                            final res = await ref.read(brandingControllerProvider.notifier).verifyCustomDomain(
                                  _domainController.text.trim(),
                                );
                            if (res.isSuccess && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  backgroundColor: Color(0xFF10B981),
                                  content: Text('رکورد CNAME دامنه تایید شد و SSL امنیتی فعال است.'),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('بررسی DNS', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                    const Text('عنوان و اصطلاح مخاطبان سامانه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(
                      'عنوان و اصطلاحی که در فرم‌های ثبت‌نام، کارت ورود، لیست‌های حضور و غیاب و فاکتورها برای مخاطبان آموزشگاه به کار می‌رود:',
                      style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _commonStudentLabels.map((label) {
                        final isSelected = _studentLabelController.text == label;
                        return ChoiceChip(
                          label: Text(label),
                          selected: isSelected,
                          selectedColor: primaryColor.withOpacity(0.2),
                          onSelected: (selected) {
                            if (selected) {
                              _studentLabelController.text = label;
                              ref.read(academyBrandingPreviewNotifierProvider.notifier).state++;
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _studentLabelController,
                      decoration: InputDecoration(
                        labelText: 'عنوان انتخابی مخاطب (مثلاً هنرجو، زبان‌آموز، دانش‌آموز یا عنوان دلخواه) *',
                        prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onChanged: (v) => ref.read(academyBrandingPreviewNotifierProvider.notifier).state++,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'عنوان مخاطب نباید خالی باشد' : null,
                    ),

                    const SizedBox(height: 24),
                    const Text('سربرگ و پاورقی فاکتورها و مدارک', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _watermarkController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'متن مجوز و واترمارک فاکتورهای رسمی',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (_formKey.currentState!.validate()) {
                            final res = await ref.read(brandingControllerProvider.notifier).saveBranding(
                                  academyNamePersian: _faNameController.text.trim(),
                                  academyNameEnglish: _enNameController.text.trim(),
                                  customDomain: _domainController.text.trim(),
                                  receiptWatermarkText: _watermarkController.text.trim(),
                                  studentLabel: _studentLabelController.text.trim(),
                                );

                            if (res.isSuccess && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  backgroundColor: Color(0xFF10B981),
                                  content: Text('تنظیمات هویت بصری، عنوان مخاطبان و دامنه با موفقیت ذخیره شد.'),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.palette_outlined, size: 18),
                        label: const Text('ذخیره و اعمال تنظیمات برندینگ'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Color _hexToColor(String hexString) {
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
    buffer.write(hexString.replaceFirst('#', ''));
    return Color(int.parse(buffer.toString(), radix: 16));
  }
}
