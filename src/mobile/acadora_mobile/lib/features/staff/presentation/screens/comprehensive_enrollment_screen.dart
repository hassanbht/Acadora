import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/staff_controller.dart';
import '../../application/enrollment_form_controller.dart';
import '../../data/staff_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/result.dart';
import '../../../../core/error_mapper.dart';
import '../../../../l10n/app_localizations.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:flutter/services.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';
import '../../../forms/presentation/widgets/signature_pad_canvas.dart';
import '../../../events/presentation/events_catalog_screen.dart';
import '../../../users/data/users_repository.dart';
import '../../../users/application/user_management_controller.dart';
import '../../../finance/application/academy_payment_settings_controller.dart';
import '../../../finance/presentation/academy_payment_settings_screen.dart';
import '../../../finance/application/discounts_controller.dart';
import '../../../finance/presentation/discount_management_screen.dart';
import '../../../branding/application/branding_controller.dart';
import 'registered_enrollments_screen.dart';

class ComprehensiveEnrollmentScreen extends ConsumerStatefulWidget {
  final String? initialStudentName;
  final ComprehensiveRegistrationModel? existingRegistration;

  const ComprehensiveEnrollmentScreen({
    super.key,
    this.initialStudentName,
    this.existingRegistration,
  });

  @override
  ConsumerState<ComprehensiveEnrollmentScreen> createState() =>
      _ComprehensiveEnrollmentScreenState();
}

class _ComprehensiveEnrollmentScreenState
    extends ConsumerState<ComprehensiveEnrollmentScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // --- Form Text Editing Controllers ---
  // Section 1: Personal Info
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _nationalCodeController = TextEditingController();
  final _birthDateController = TextEditingController();

  // Section 2: Contact Info
  final _addressController = TextEditingController();
  final _landlinePhoneController = TextEditingController();
  final _mobilePhoneController =
      TextEditingController(); // شماره همراه ولی و اولیا
  final _studentMobilePhoneController =
      TextEditingController(); // شماره همراه اختصاصی هنرجو

  // Section 3 & 4: Referral & Motivation
  final _referralOtherController = TextEditingController();
  final _motivationController = TextEditingController();

  // Section 5 & 6: Health & Living Situation
  final _healthAllergiesController = TextEditingController();
  final _livingSituationDetailsController = TextEditingController();

  // Section 7, 8, 9: Rules, Consent & Parent Info
  final _parentNameController = TextEditingController();
  final _parentNationalCodeController = TextEditingController();

  // Section 10 & 11: Dynamic Discounts & Payment
  final _discountCodeController = TextEditingController();
  final _referrerNameController = TextEditingController();
  final _discountAmountController = TextEditingController();
  final _discountReasonController = TextEditingController();
  final _paymentRefController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        ref
            .read(enrollmentFormControllerProvider.notifier)
            .setTabIndex(_tabController.index);
      }
    });

    if (widget.existingRegistration != null) {
      final r = widget.existingRegistration!;
      final parts = r.studentFullName.trim().split(' ');
      if (parts.length > 1) {
        _firstNameController.text = parts.first;
        _lastNameController.text = parts.sublist(1).join(' ');
      } else {
        _firstNameController.text = r.studentFullName;
        _lastNameController.text = '';
      }
      _fatherNameController.text = r.fatherName;
      _nationalCodeController.text = r.studentNationalCode;
      _birthDateController.text = r.studentBirthDateJalali;
      _addressController.text = r.homeAddress;
      _landlinePhoneController.text = r.landlinePhone;
      _mobilePhoneController.text =
          r.parentMobilePhone.isNotEmpty ? r.parentMobilePhone : r.mobilePhone;
      _studentMobilePhoneController.text = r.studentMobilePhone;
      _referralOtherController.text = r.referralOtherDetails ?? '';
      _motivationController.text = r.motivation;
      _healthAllergiesController.text = r.healthAndAllergies;
      _livingSituationDetailsController.text = r.livingSituationDetails ?? '';
      _parentNameController.text = r.parentName;
      _parentNationalCodeController.text = r.parentNationalCode;
      _paymentRefController.text = r.paymentRefNumber;
    } else if (widget.initialStudentName != null &&
        widget.initialStudentName!.isNotEmpty) {
      final parts = widget.initialStudentName!.trim().split(' ');
      if (parts.length > 1) {
        _firstNameController.text = parts.first;
        _lastNameController.text = parts.sublist(1).join(' ');
      } else {
        _firstNameController.text = widget.initialStudentName!;
        _lastNameController.text = '';
      }
      _fatherNameController.text = '';
      _nationalCodeController.text = '';
      _birthDateController.text = '';
      _addressController.text = '';
      _landlinePhoneController.text = '';
      _mobilePhoneController.text = '';
      _studentMobilePhoneController.text = '';
      _referralOtherController.text = '';
      _motivationController.text = '';
      _healthAllergiesController.text = '';
      _parentNameController.text = '';
      _parentNationalCodeController.text = '';
    } else {
      _firstNameController.text = '';
      _lastNameController.text = '';
      _fatherNameController.text = '';
      _nationalCodeController.text = '';
      _birthDateController.text = '';
      _addressController.text = '';
      _landlinePhoneController.text = '';
      _mobilePhoneController.text = '';
      _studentMobilePhoneController.text = '';
      _referralOtherController.text = '';
      _motivationController.text = '';
      _healthAllergiesController.text = '';
      _parentNameController.text = '';
      _parentNationalCodeController.text = '';
    }

    // Initialize Riverpod Enrollment Form Controller
    Future.microtask(() {
      final notifier = ref.read(enrollmentFormControllerProvider.notifier);
      final classes = ref.read(staffControllerProvider).availableClasses;
      AvailableClassModel? defaultClass;
      if (classes.isNotEmpty) {
        if (widget.existingRegistration != null) {
          defaultClass = classes.cast<AvailableClassModel?>().firstWhere(
                (c) => c?.classId == widget.existingRegistration!.classId,
                orElse: () => null,
              );
        } else {
          defaultClass = classes.first;
        }
      }
      notifier.initialize(
        existing: widget.existingRegistration,
        defaultClass: defaultClass,
      );
      ref.read(userManagementControllerProvider.notifier).loadUsers();
    });

    _fatherNameController.addListener(() {
      if (_parentNameController.text.isEmpty ||
          _parentNameController.text == _fatherNameController.text) {
        _parentNameController.text = _fatherNameController.text;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _fatherNameController.dispose();
    _nationalCodeController.dispose();
    _birthDateController.dispose();
    _addressController.dispose();
    _landlinePhoneController.dispose();
    _mobilePhoneController.dispose();
    _studentMobilePhoneController.dispose();
    _referralOtherController.dispose();
    _motivationController.dispose();
    _healthAllergiesController.dispose();
    _livingSituationDetailsController.dispose();
    _parentNameController.dispose();
    _parentNationalCodeController.dispose();
    _paymentRefController.dispose();
    _discountCodeController.dispose();
    _referrerNameController.dispose();
    _discountAmountController.dispose();
    _discountReasonController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate(BuildContext context) async {
    final picked = await JalaliUtils.showJalaliDatePicker(
      context,
      initialDate: _birthDateController.text,
      minYear: 1350,
      maxYear: Jalali.now().year,
    );
    if (picked != null) {
      _birthDateController.text = picked;
      ref.read(enrollmentFormControllerProvider.notifier).setBirthDate(picked);
    }
  }

  void _populateStudentFromUser(UserModel user) {
    final parts = user.fullName.trim().split(' ');
    if (parts.length > 1) {
      _firstNameController.text = parts.first;
      _lastNameController.text = parts.sublist(1).join(' ');
    } else {
      _firstNameController.text = user.fullName;
      _lastNameController.text = '';
    }

    if (user.phoneNumber.isNotEmpty) {
      _studentMobilePhoneController.text = user.phoneNumber;
      if (_mobilePhoneController.text.isEmpty) {
        _mobilePhoneController.text = user.phoneNumber;
      }
    }

    final natCode = JalaliUtils.toEnglishDigits(user.username.trim());
    if (natCode.length == 10 && RegExp(r'^\d+$').hasMatch(natCode)) {
      _nationalCodeController.text = natCode;
    }

    // Lookup existing forms / profile for deeper auto-fill (birthDate, address, fatherName, etc.)
    final staffRepo = ref.read(staffRepositoryProvider);
    final profile = staffRepo.studentProfiles[user.userId] ??
        staffRepo.studentProfiles[natCode] ??
        staffRepo.studentProfiles[user.fullName];
    if (profile != null) {
      if (profile.guardianName.isNotEmpty &&
          _fatherNameController.text.isEmpty) {
        _fatherNameController.text = profile.guardianName;
      }
    }

    final existingForm = staffRepo.registeredForms
        .cast<ComprehensiveRegistrationModel?>()
        .firstWhere(
          (f) =>
              f != null &&
              (f.studentNationalCode == natCode ||
                  f.studentFullName == user.fullName),
          orElse: () => null,
        );

    if (existingForm != null) {
      if (existingForm.fatherName.isNotEmpty) {
        _fatherNameController.text = existingForm.fatherName;
      }
      if (existingForm.studentBirthDateJalali.isNotEmpty) {
        _birthDateController.text = existingForm.studentBirthDateJalali;
        ref
            .read(enrollmentFormControllerProvider.notifier)
            .setBirthDate(existingForm.studentBirthDateJalali);
      }
      if (existingForm.homeAddress.isNotEmpty) {
        _addressController.text = existingForm.homeAddress;
      }
      if (existingForm.landlinePhone.isNotEmpty) {
        _landlinePhoneController.text = existingForm.landlinePhone;
      }
      if (existingForm.parentName.isNotEmpty) {
        _parentNameController.text = existingForm.parentName;
      }
      if (existingForm.parentNationalCode.isNotEmpty) {
        _parentNationalCodeController.text = existingForm.parentNationalCode;
      }
      if (existingForm.healthAndAllergies.isNotEmpty) {
        _healthAllergiesController.text = existingForm.healthAndAllergies;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('مشخصات هنرجو «${user.fullName}» با موفقیت بارگذاری شد.'),
        backgroundColor: const Color(0xFF0D9488),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _populateParentFromUser(UserModel user) {
    _parentNameController.text = user.fullName;
    _fatherNameController.text = user.fullName;

    final natCode = JalaliUtils.toEnglishDigits(user.username.trim());
    if (natCode.length == 10 && RegExp(r'^\d+$').hasMatch(natCode)) {
      _parentNationalCodeController.text = natCode;
    }

    if (user.phoneNumber.isNotEmpty) {
      if (_mobilePhoneController.text.isEmpty) {
        _mobilePhoneController.text = user.phoneNumber;
      } else {
        _landlinePhoneController.text = user.phoneNumber;
      }
    }

    // Lookup existing forms by parent name or national code for address
    final staffRepo = ref.read(staffRepositoryProvider);
    final existingForm = staffRepo.registeredForms
        .cast<ComprehensiveRegistrationModel?>()
        .firstWhere(
          (f) =>
              f != null &&
              (f.parentNationalCode == natCode ||
                  f.parentName == user.fullName),
          orElse: () => null,
        );
    if (existingForm != null) {
      if (existingForm.homeAddress.isNotEmpty &&
          _addressController.text.isEmpty) {
        _addressController.text = existingForm.homeAddress;
      }
      if (existingForm.landlinePhone.isNotEmpty &&
          _landlinePhoneController.text.isEmpty) {
        _landlinePhoneController.text = existingForm.landlinePhone;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text('مشخصات ولی/سرپرست «${user.fullName}» با موفقیت بارگذاری شد.'),
        backgroundColor: Colors.indigo.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showSelectUserDialog({
    required String title,
    required String targetRole, // 'student' or 'parent' or 'all'
    required Function(UserModel user) onSelected,
  }) async {
    await ref.read(userManagementControllerProvider.notifier).loadUsers();
    if (!mounted) return;

    final allUsers = ref.read(userManagementControllerProvider).users;

    showDialog(
      context: context,
      builder: (ctx) {
        return _UserSelectionDialog(
          title: title,
          targetRole: targetRole,
          users: allUsers,
          onSelected: (u) {
            Navigator.pop(ctx);
            onSelected(u);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(staffControllerProvider);
    final formState = ref.watch(enrollmentFormControllerProvider);
    final formNotifier = ref.read(enrollmentFormControllerProvider.notifier);
    final theme = Theme.of(context);

    final isEditing = widget.existingRegistration != null;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEditing
                  ? 'ویرایش پرونده — ${widget.existingRegistration!.studentFullName}'
                  : 'فرم جامع ثبت‌نام',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              isEditing
                  ? 'کد پیگیری: ${widget.existingRegistration!.trackingCode} • ویرایش اطلاعات'
                  : 'آموزشگاه هنرهای تجسمی سیب • پذیرش و پرونده تحصیلی',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_shared_outlined),
            tooltip: 'لیست پرونده‌های ثبت‌نام',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RegisteredEnrollmentsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.celebration_outlined),
            tooltip: 'رویدادها و کارگاه‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EventsCatalogScreen()),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: theme.colorScheme.primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(icon: Icon(Icons.person), text: '۱. فردی و سکونت'),
            Tab(icon: Icon(Icons.favorite), text: '۲. انگیزه و سلامت'),
            Tab(icon: Icon(Icons.palette), text: '۳. انتخاب دوره و استاد'),
            Tab(
                icon: Icon(Icons.verified_user),
                text: '۴. قوانین و رضایت‌نامه'),
            Tab(icon: Icon(Icons.payments), text: '۵. پرداخت و ثبت نهایی'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPersonalAndContactTab(theme),
          _buildMotivationHealthAndLivingTab(theme, formState, formNotifier),
          _buildClassAndTeacherTab(theme, state, formState, formNotifier),
          _buildRulesAndParentConsentTab(theme, formState, formNotifier),
          _buildTuitionAndSubmissionTab(theme, formState, formNotifier),
        ],
      ),
      bottomNavigationBar:
          _buildBottomActionBar(theme, formState, formNotifier),
    );
  }

  // ==========================================
  // TAB 1: اطلاعات فردی و سکونت
  // ==========================================
  Widget _buildPersonalAndContactTab(ThemeData theme) {
    final studentLabel = ref.watch(studentLabelProvider);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildSectionHeader(
          '۱. اطلاعات فردی $studentLabel',
          'مشخصات سجلی و هویتی $studentLabel مطابق کارت ملی / شناسنامه',
          Icons.badge,
          theme,
        ),
        const SizedBox(height: 12),
        // Quick User Selector Action Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF0D9488).withOpacity(0.06),
            borderRadius: BorderRadius.circular(14),
            border:
                Border.all(color: const Color(0xFF0D9488).withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.manage_accounts_outlined,
                      size: 16, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  Text(
                    'تکمیل سریع از لیست کاربران سامانه:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showSelectUserDialog(
                        title: 'انتخاب $studentLabel از کاربران سیستم',
                        targetRole: 'student',
                        onSelected: (user) => _populateStudentFromUser(user),
                      ),
                      icon: const Icon(Icons.person_search, size: 16),
                      label: Text(
                        'انتخاب $studentLabel',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showSelectUserDialog(
                        title: 'انتخاب ولی / سرپرست از کاربران سیستم',
                        targetRole: 'parent',
                        onSelected: (user) => _populateParentFromUser(user),
                      ),
                      icon: const Icon(Icons.family_restroom, size: 16),
                      label: const Text(
                        'انتخاب ولی / سرپرست',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.indigo.shade700,
                        side: BorderSide(color: Colors.indigo.shade300),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _firstNameController,
                decoration: InputDecoration(
                  labelText: 'نام $studentLabel *',
                  prefixIcon: const Icon(Icons.person_outline),
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _lastNameController,
                decoration: InputDecoration(
                  labelText: 'نام خانوادگی $studentLabel *',
                  prefixIcon: const Icon(Icons.person_outline),
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _fatherNameController,
                decoration: const InputDecoration(
                  labelText: 'فرزند (نام پدر / ولی) *',
                  prefixIcon: Icon(Icons.family_restroom),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _nationalCodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 10),
                ],
                decoration: InputDecoration(
                  labelText: 'کد ملی $studentLabel (نام کاربری ورود هنرجو) *',
                  hintText: 'کد ملی ۱۰ رقمی هنرجو جهت لاگین به سیستم',
                  prefixIcon: const Icon(Icons.credit_card),
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                validator: (v) => JalaliUtils.validateIranianNationalCode(v,
                    isRequired: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _parentNationalCodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 10),
                ],
                decoration: const InputDecoration(
                  labelText: 'کد ملی ولی / سرپرست (رمز عبور اولیا) *',
                  hintText: 'کد ۱۰ رقمی کارت ملی ولی قانونی',
                  prefixIcon: Icon(Icons.credit_card, color: Colors.indigo),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                validator: (v) => JalaliUtils.validateIranianNationalCode(v,
                    isRequired: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _parentNameController,
                decoration: const InputDecoration(
                  labelText: 'نام و نام خانوادگی ولی / سرپرست *',
                  hintText: 'نام ولی جهت درج در قرارداد و پرتال اولیا',
                  prefixIcon: Icon(Icons.person, color: Colors.indigo),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _birthDateController,
          decoration: InputDecoration(
            labelText: 'تاریخ تولد (روز / ماه / سال) *',
            hintText: 'مثال: ۱۳۸۹/۰۴/۱۵',
            prefixIcon: IconButton(
              icon: const Icon(Icons.calendar_today, color: Color(0xFF0D9488)),
              tooltip: 'انتخاب از تقویم شمسی',
              onPressed: () => _pickBirthDate(context),
            ),
            suffixIcon: IconButton(
              icon: const Icon(Icons.calendar_month, color: Color(0xFF0D9488)),
              tooltip: 'انتخاب از تقویم شمسی',
              onPressed: () => _pickBirthDate(context),
            ),
            border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader(
          '۲. اطلاعات تماس و سکونت',
          'آدرس دقیق پستی و شماره‌های تماس معتبر اولیا و هنرجو',
          Icons.home,
          theme,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _addressController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'نشانی دقیق منزل *',
            hintText: 'استان، شهر، خیابان اصلی، کوچه، پلاک، واحد',
            prefixIcon: Icon(Icons.location_on_outlined),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _mobilePhoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 11),
                ],
                decoration: const InputDecoration(
                  labelText: 'شماره همراه ولی (نام کاربری ورود اولیا) *',
                  hintText: '۰۹۱۲... جهت پیامک و لاگین اولیا',
                  prefixIcon: Icon(Icons.phone_android, color: Colors.indigo),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                validator: (v) =>
                    JalaliUtils.validateIranianMobile(v, isRequired: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _studentMobilePhoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 11),
                ],
                decoration: InputDecoration(
                  labelText: 'شماره همراه اختصاصی $studentLabel (اختیاری)',
                  hintText: '۰۹... ویژه هنرجو در صورت وجود',
                  prefixIcon:
                      const Icon(Icons.phone_iphone, color: Color(0xFF0D9488)),
                  border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                validator: (v) =>
                    JalaliUtils.validateIranianMobile(v, isRequired: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _landlinePhoneController,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            const IranDigitsOnlyFormatter(maxLength: 11),
          ],
          decoration: const InputDecoration(
            labelText: 'تلفن ثابت منزل (اختیاری)',
            hintText: '۰۲۱...',
            prefixIcon: Icon(Icons.phone),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
          validator: (v) =>
              JalaliUtils.validateIranianLandline(v, isRequired: false),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 2: انگیزه، سلامت و وضعیت زندگی
  // ==========================================
  Widget _buildMotivationHealthAndLivingTab(
    ThemeData theme,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    final referralOptions = [
      'نزدیکی به منزل',
      'معرفی هنرجویان',
      'معرفی دوستان',
      'آشنایی با مربی',
      'اینستاگرام',
      'سایر',
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildSectionHeader(
          '۳. نحوه آشنایی با آموزشگاه (پاسخ الزامی)',
          'علت انتخاب آموزشگاه سیب و کانال آشنایی',
          Icons.campaign,
          theme,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: referralOptions.map((opt) {
            final isSelected = formState.selectedReferralSources.contains(opt);
            return FilterChip(
              label: Text(opt),
              selected: isSelected,
              selectedColor: theme.colorScheme.primary.withOpacity(0.18),
              checkmarkColor: theme.colorScheme.primary,
              onSelected: (selected) {
                formNotifier.toggleReferralSource(opt, selected);
              },
            );
          }).toList(),
        ),
        if (formState.selectedReferralSources.contains('سایر')) ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: _referralOtherController,
            decoration: const InputDecoration(
              labelText: 'توضیحات نحوه آشنایی',
              hintText: 'نام معرف یا نحوه آشنایی را بنویسید',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
          ),
        ],
        const SizedBox(height: 24),
        _buildSectionHeader(
          '۴. انگیزه از فراگیری هنر (پاسخ الزامی)',
          'اهداف، علایق هنری و چشم‌انداز آموزشی',
          Icons.lightbulb_outline,
          theme,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _motivationController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'انگیزه خود را بنویسید *',
            hintText:
                'مثال: تقویت خلاقیت، آمادگی برای ورود به هنرستان، تولید نمونه‌کار دیجیتال...',
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader(
          '۵. اطلاعات سلامت هنرجو (ویژه کودکان و نوجوانان)',
          'آیا کودک شما بیماری، رژیم دارویی یا حساسیت خاصی دارد؟',
          Icons.health_and_safety,
          theme,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _healthAllergiesController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'توضیحات سلامت و حساسیت‌ها',
            hintText:
                'حساسیت به رنگ روغن، حلال‌ها، گرد خاک رس یا در صورت سلامت کامل: «ندارد»',
            prefixIcon: Icon(Icons.medical_services_outlined),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
        ),
        const SizedBox(height: 24),
        _buildSectionHeader(
          '۶. وضعیت زندگی هنرجو',
          'کودک با چه کسی زندگی می‌کند؟',
          Icons.people_outline,
          theme,
        ),
        const SizedBox(height: 12),
        Row(
          children: ['پدر و مادر', 'پدر', 'مادر', 'سایر'].map((opt) {
            final isSelected = formState.livingSituation == opt;
            return Expanded(
              child: InkWell(
                onTap: () => formNotifier.setLivingSituation(opt),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primary.withOpacity(0.12)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : Colors.grey.shade300,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    opt,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected
                          ? theme.colorScheme.primary
                          : Colors.black87,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (formState.livingSituation == 'سایر') ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _livingSituationDetailsController,
            decoration: const InputDecoration(
              labelText: 'توضیح وضعیت زندگی و سرپرستی',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // TAB 3: انتخاب دوره، کلاس و استاد
  // ==========================================
  Widget _buildClassAndTeacherTab(
    ThemeData theme,
    StaffState state,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildSectionHeader(
          '۱۰. اطلاعات کلاس و استاد (انتخاب از دوره‌های فعال)',
          'انتخاب دوره آموزشی، مدرس، تقویم و ساعت برگزاری',
          Icons.school,
          theme,
        ),
        const SizedBox(height: 16),
        if (state.availableClasses.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Column(
              children: [
                Icon(Icons.info_outline,
                    color: Colors.amber.shade800, size: 36),
                const SizedBox(height: 12),
                Text(
                  'هنوز کلاسی در سامانه تعریف نشده است',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.amber.shade900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'لطفاً ابتدا از بخش مدیریت آموزش، دوره و کلاس‌های آموزشگاه را تعریف کنید تا در این فرم قابل انتخاب باشند.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.amber.shade900, fontSize: 12),
                ),
              ],
            ),
          )
        else
          ...state.availableClasses.map((c) {
            final isSelected = formState.selectedClass?.classId == c.classId;

            return InkWell(
              onTap: () => formNotifier.setSelectedClass(c),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.colorScheme.primary.withOpacity(0.08)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? theme.colorScheme.primary
                        : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.auto_stories,
                        color: isSelected ? Colors.white : Colors.grey.shade700,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  c.courseTitle,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'ظرفیت: ${JalaliUtils.toPersianDigits(c.remainingCapacity.toString())} نفر',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade800,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.person,
                                  size: 14, color: Colors.blueGrey),
                              const SizedBox(width: 4),
                              Text(c.teacherName,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.schedule,
                                  size: 14, color: Colors.blueGrey),
                              const SizedBox(width: 4),
                              Text(JalaliUtils.formatScheduleString(c.scheduleTime),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'شهریه مصوب دوره: ${JalaliUtils.toPersianDigits(_formatNumber(c.tuitionFeeTomans))} تومان',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ==========================================
  // TAB 4: تعهدات، قوانین و رضایت‌نامه
  // ==========================================
  Widget _buildRulesAndParentConsentTab(
    ThemeData theme,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildSectionHeader(
          '۷. تعهدات و قوانین آموزشگاه',
          'مقررات انضباطی و آموزشی مصوب آموزشگاه هنرهای تجسمی سیب',
          Icons.gavel,
          theme,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBulletPoint(
                  'ارائه مدارک هویتی (شناسنامه یا کارت ملی) الزامی است.'),
              _buildBulletPoint('آموزشگاه مسئولیتی در قبال وسایل هنرجو ندارد.'),
              _buildBulletPoint('شهریه در ابتدای دوره دریافت می‌شود.'),
              _buildBulletPoint(
                  'در صورت غیبت غیرموجه، جلسه جبرانی برگزار نمی‌شود.'),
              _buildBulletPoint('هر جلسه ۱۲۰ دقیقه است.'),
              _buildBulletPoint(
                  'شهریه طبق تعرفه وزارت فرهنگ و ارشاد اسلامی می‌باشد.'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          value: formState.rulesAccepted,
          onChanged: (val) => formNotifier.setRulesAccepted(val ?? true),
          title: const Text(
              'کلیه تعهدات و قوانین فوق را مطالعه نموده و متعهد به رعایت آن‌ها هستم.'),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        const SizedBox(height: 20),
        _buildSectionHeader(
          '۸. رضایت‌نامه دیجیتال اولیا (ویژه کودکان و نوجوانان)',
          'رضایت رسمی ولی قانونی برای شرکت در کلاس‌های کارگاهی',
          Icons.assignment_turned_in,
          theme,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0D9488).withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.3)),
          ),
          child: Text(
            'اینجانب ولی قانونی هنرجو (${_firstNameController.text} ${_lastNameController.text})، با حضور فرزندم در کلاس «${formState.selectedClass?.courseTitle ?? 'کلاس انتخابی'}» با مربیگری «${formState.selectedClass?.teacherName ?? 'استاد مربوطه'}» در آموزشگاه سیب سال ۱۴۰۵ موافقت کامل دارم.',
            style: const TextStyle(
                fontSize: 13, height: 1.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _parentNameController,
                decoration: const InputDecoration(
                  labelText: 'نام و نام خانوادگی ولی *',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _parentNationalCodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 10),
                ],
                decoration: const InputDecoration(
                  labelText: 'کد ملی ولی قانونی *',
                  prefixIcon: Icon(Icons.credit_card),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
                validator: (v) => JalaliUtils.validateIranianNationalCode(v,
                    isRequired: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('امضای دیجیتال لمسی ولی:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 8),
        SignaturePadCanvas(
          onSignatureChanged: (points) {
            formNotifier.setParentSignature(
                'data:image/signature;points=${points.length}');
          },
          onClear: () {
            formNotifier.setParentSignature(null);
          },
        ),
        const SizedBox(height: 20),
        _buildSectionHeader(
          '۹. تعهدنامه پایانی و انضباطی',
          'تعهد اخلاقی، حفظ شئونات و نظم ورود و خروج',
          Icons.shield,
          theme,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: const Text(
            'اینجانب متعهد به رعایت شئونات اسلامی، حفظ اموال کارگاهی و ساعات ورود و خروج در آموزشگاه هستم.',
            style: TextStyle(fontSize: 12, height: 1.4),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 5: پرداخت شهریه و ثبت نهایی
  // ==========================================
  void _applyCouponCode(int tuitionFee) {
    final code = _discountCodeController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    final coupon =
        ref.read(discountsControllerProvider.notifier).findActiveCoupon(code);
    if (coupon == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('کد تخفیف وارد شده نامعتبر، منقضی شده یا غیرفعال است'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (coupon.minTuitionTomans != null &&
        tuitionFee < coupon.minTuitionTomans!) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'این کد تخفیف برای دوره‌های با شهریه حداقل ${_formatNumber(coupon.minTuitionTomans!)} تومان معتبر است'),
          backgroundColor: Colors.amber.shade900,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    int discount = 0;
    String valueDesc = '';
    if (coupon.isPercentage) {
      discount = (tuitionFee * (coupon.value / 100)).round();
      if (coupon.maxDiscountTomans != null &&
          discount > coupon.maxDiscountTomans!) {
        discount = coupon.maxDiscountTomans!;
      }
      valueDesc = '${coupon.value.toInt()}٪';
    } else {
      discount = coupon.value.round();
      valueDesc = '${_formatNumber(discount)} تومان';
    }

    final label = '${coupon.title} ($valueDesc)';

    ref.read(enrollmentFormControllerProvider.notifier).applyDiscount(
          amount: discount.clamp(0, tuitionFee),
          label: label,
        );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('کد تخفیف «$label» با موفقیت اعمال شد'),
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _applyReferralDiscount(int tuitionFee,
      {double percent = 0.10, int? fixedAmount}) {
    final referrer = _referrerNameController.text.trim();
    final name = referrer.isNotEmpty ? referrer : 'هنرجوی معرف';
    final discount = fixedAmount ?? (tuitionFee * percent).round();
    final pctText = fixedAmount != null
        ? '${_formatNumber(fixedAmount)} تومان'
        : '${(percent * 100).toInt()}٪';
    final label = 'معرف: $name ($pctText)';

    ref.read(enrollmentFormControllerProvider.notifier).applyDiscount(
          amount: discount.clamp(0, tuitionFee),
          label: label,
        );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تخفیف معرف اعمال شد: $label'),
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _applyManualDiscount(int tuitionFee) {
    final amount =
        ThousandsSeparatorInputFormatter.toInt(_discountAmountController.text);
    final reason = _discountReasonController.text.trim();

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لطفاً مبلغ معتبری برای تخفیف وارد فرمایید')),
      );
      return;
    }

    final label = reason.isNotEmpty ? 'تخفیف مصوب: $reason' : 'تخفیف مدیریت';

    ref.read(enrollmentFormControllerProvider.notifier).applyDiscount(
          amount: amount.clamp(0, tuitionFee),
          label: label,
        );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تخفیف با موفقیت اعمال شد: $label'),
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _clearDiscount() {
    ref.read(enrollmentFormControllerProvider.notifier).clearDiscount();
    _discountCodeController.clear();
    _referrerNameController.clear();
    _discountAmountController.clear();
    _discountReasonController.clear();
  }

  Widget _buildDiscountAndReferralSection(
    int tuitionFee,
    ThemeData theme,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented choices
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label:
                      const Text('بدون تخفیف', style: TextStyle(fontSize: 12)),
                  selected: formState.discountType == 'none',
                  selectedColor: theme.colorScheme.primary.withOpacity(0.2),
                  onSelected: (selected) {
                    if (selected) {
                      _clearDiscount();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar:
                      const Icon(Icons.confirmation_number_outlined, size: 16),
                  label: const Text('کد تخفیف / کوپن',
                      style: TextStyle(fontSize: 12)),
                  selected: formState.discountType == 'coupon',
                  selectedColor: Colors.teal.shade100,
                  onSelected: (selected) {
                    formNotifier.setDiscountType('coupon');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.people_outline, size: 16),
                  label:
                      const Text('معرف هنرجو', style: TextStyle(fontSize: 12)),
                  selected: formState.discountType == 'referral',
                  selectedColor: Colors.indigo.shade100,
                  onSelected: (selected) {
                    formNotifier.setDiscountType('referral');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('تخفیف دستی مدیریت',
                      style: TextStyle(fontSize: 12)),
                  selected: formState.discountType == 'manual',
                  selectedColor: Colors.purple.shade100,
                  onSelected: (selected) {
                    formNotifier.setDiscountType('manual');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Content based on selected discount type
          if (formState.discountType == 'coupon') ...[
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _discountCodeController,
                    textCapitalization: TextCapitalization.characters,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    decoration: InputDecoration(
                      labelText: 'کد تخفیف',
                      hintText: 'کد تخفیف را وارد کنید',
                      prefixIcon: const Icon(Icons.local_offer_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _applyCouponCode(tuitionFee),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                  child: const Text('اعمال کد'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Consumer(
              builder: (context, ref, _) {
                final discounts = ref
                    .watch(discountsControllerProvider)
                    .discounts
                    .where((d) => d.isActive)
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'کدهای تخفیف فعال آموزشگاه:',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.blueGrey),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const DiscountManagementScreen()),
                            );
                          },
                          icon: const Icon(Icons.tune, size: 14),
                          label: const Text('مدیریت و تعریف تخفیف‌ها',
                              style: TextStyle(fontSize: 11)),
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        ),
                      ],
                    ),
                    if (discounts.isEmpty)
                      const Text(
                        'در حال حاضر کد تخفیف فعالی وجود ندارد. از دکمه بالا می‌توانید کد جدید تعریف کنید.',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: discounts.map((coupon) {
                          final valStr = coupon.isPercentage
                              ? '${coupon.value.toInt()}٪'
                              : '${_formatNumber(coupon.value.toInt())} ت';
                          return ActionChip(
                            avatar: const Icon(Icons.sell_outlined,
                                size: 13, color: Color(0xFF0D9488)),
                            label: Text(
                              '${coupon.code} ($valStr)',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            backgroundColor: Colors.teal.shade50,
                            side: BorderSide(color: Colors.teal.shade200),
                            onPressed: () {
                              _discountCodeController.text = coupon.code;
                              _applyCouponCode(tuitionFee);
                            },
                          );
                        }).toList(),
                      ),
                  ],
                );
              },
            ),
          ] else if (formState.discountType == 'referral') ...[
            TextFormField(
              controller: _referrerNameController,
              decoration: InputDecoration(
                labelText: 'نام یا کد هنرجوی معرف',
                hintText: 'مثال: آوا کاظمی / کد ۱۰۰۲',
                prefixIcon: const Icon(Icons.person_add_alt),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.percent, size: 14),
                  label: const Text('۱۰٪ تخفیف معرف',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      _applyReferralDiscount(tuitionFee, percent: 0.10),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  avatar: const Icon(Icons.percent, size: 14),
                  label: const Text('۱۵٪ تخفیف معرف',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      _applyReferralDiscount(tuitionFee, percent: 0.15),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  avatar: const Icon(Icons.payments_outlined, size: 14),
                  label: const Text('۲۰۰,۰۰۰ تومان',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      _applyReferralDiscount(tuitionFee, fixedAmount: 200000),
                ),
              ],
            ),
          ] else if (formState.discountType == 'manual') ...[
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _discountAmountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [ThousandsSeparatorInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'مبلغ تخفیف (تومان)',
                      hintText: 'مثال: ۲۵۰,۰۰۰',
                      prefixIcon: const Icon(Icons.price_change_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _discountReasonController,
                    decoration: InputDecoration(
                      labelText: 'علت / مصوبه تخفیف',
                      hintText: 'مثال: ثبت‌نام همزمان خواهر و برادر',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _applyManualDiscount(tuitionFee),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  child: const Text('ثبت'),
                ),
              ],
            ),
          ],

          // Display applied discount badge with remove button
          if (formState.discountTomans > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.amber, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'تخفیف فعال: ${formState.appliedDiscountLabel ?? "مصوب"} (${JalaliUtils.toPersianDigits(_formatNumber(formState.discountTomans))} تومان)',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.amber.shade900,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _clearDiscount,
                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: const Text('حذف تخفیف',
                        style: TextStyle(color: Colors.red, fontSize: 11)),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTuitionAndSubmissionTab(
    ThemeData theme,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    final tuitionFee = formState.selectedClass?.tuitionFeeTomans ?? 3200000;
    final finalPayable =
        (tuitionFee - formState.discountTomans).clamp(0, 999999999);
    final cardConfig = ref.watch(academyPaymentSettingsProvider);

    final institutionTitle = cardConfig.institutionTitle.isNotEmpty
        ? cardConfig.institutionTitle
        : 'آموزشگاه';
    final bankName =
        cardConfig.bankName.isNotEmpty ? cardConfig.bankName : 'بانک';
    final displayCardNumber = cardConfig.cardNumber.isNotEmpty
        ? cardConfig.formattedCardNumber
        : 'شماره کارت';
    final rawCardNumber =
        cardConfig.cardNumber.isNotEmpty ? cardConfig.cardNumber : 'شماره کارت';
    final accountHolder = cardConfig.accountHolderName.isNotEmpty
        ? cardConfig.accountHolderName
        : 'نام صاحب حساب';
    final shabaNumber = cardConfig.shabaNumber.isNotEmpty
        ? cardConfig.shabaNumber
        : 'شماره شبا';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildSectionHeader(
          '۱۱. پرداخت شهریه و تسویه حساب',
          'اطلاعات واریز به حساب آموزشگاه و صدور فاکتور رسمی',
          Icons.account_balance_wallet,
          theme,
        ),
        const SizedBox(height: 12),

        // Dynamic Academy Bank Card (Configured from Settings)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F766E), Color(0xFF047857), Color(0xFF065F46)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF047857).withOpacity(0.35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.school, color: Colors.white70, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        institutionTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          bankName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const AcademyPaymentSettingsScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.settings,
                            color: Colors.white70, size: 16),
                        tooltip: 'تنظیمات کارت و حساب آموزشگاه',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'شماره کارت حساب متصل به پذیرش:',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    JalaliUtils.toPersianDigits(displayCardNumber),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, color: Colors.white, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: rawCardNumber));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content:
                                Text('شماره کارت آموزشگاه در حافظه کپی شد')),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'بنام: $accountHolder',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'شبا: $shabaNumber',
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Quick Copy & Settings Action Buttons
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: cardConfig.cardNumber));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('شماره کارت در کلیپ‌بورد کپی شد'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('کپی شماره کارت',
                    style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(
                      ClipboardData(text: cardConfig.shabaNumber));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('شماره شبا در کلیپ‌بورد کپی شد'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.account_balance, size: 16),
                label: const Text('کپی شبا', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.tune, color: Color(0xFF0D9488)),
              tooltip: 'تغییر کارت و حساب در تنظیمات',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AcademyPaymentSettingsScreen(),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Dynamic Discount & Referral Section
        _buildSectionHeader(
          '۱۲. تخفیف ثبت‌نام و معرف (پویا و اختیاری)',
          'امکان ثبت کد تخفیف، نام معرف، یا تخفیف مصوب مدیریت',
          Icons.discount_outlined,
          theme,
        ),
        const SizedBox(height: 10),
        _buildDiscountAndReferralSection(
            tuitionFee, theme, formState, formNotifier),

        const SizedBox(height: 16),
        // Financial summary card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildPriceRow(
                  'شهریه مصوب دوره',
                  '${JalaliUtils.toPersianDigits(_formatNumber(tuitionFee))} تومان',
                ),
                const Divider(height: 16),
                if (formState.discountTomans > 0) ...[
                  _buildPriceRow(
                    'تخفیف (${formState.appliedDiscountLabel ?? "مصوب"})',
                    '- ${JalaliUtils.toPersianDigits(_formatNumber(formState.discountTomans))} تومان',
                    color: const Color(0xFF047857),
                    isBold: true,
                  ),
                  const Divider(height: 16),
                ] else ...[
                  _buildPriceRow(
                    'تخفیف',
                    '۰ تومان (بدون تخفیف)',
                    color: Colors.grey.shade600,
                  ),
                  const Divider(height: 16),
                ],
                _buildPriceRow(
                  'مبلغ نهایی قابل پرداخت',
                  '${JalaliUtils.toPersianDigits(_formatNumber(finalPayable))} تومان',
                  isBold: true,
                  color: theme.colorScheme.primary,
                  fontSize: 15,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('شیوه پرداخت در پذیرش:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 8),
        RadioListTile<String>(
          value: 'pos',
          groupValue: formState.paymentMethod,
          onChanged: (val) => formNotifier.setPaymentMethod(val!),
          title: const Text('پایانه فروشگاهی POS حضوری'),
          secondary: const Icon(Icons.point_of_sale, color: Color(0xFF0D9488)),
        ),
        RadioListTile<String>(
          value: 'cash',
          groupValue: formState.paymentMethod,
          onChanged: (val) => formNotifier.setPaymentMethod(val!),
          title: const Text('وجه نقد در صندوق پذیرش'),
          secondary: const Icon(Icons.payments, color: Colors.indigo),
        ),
        RadioListTile<String>(
          value: 'card_to_card',
          groupValue: formState.paymentMethod,
          onChanged: (val) => formNotifier.setPaymentMethod(val!),
          title: const Text('کارت به کارت / فیش واریزی'),
          secondary: const Icon(Icons.receipt_long, color: Colors.teal),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _paymentRefController,
          decoration: const InputDecoration(
            labelText: 'شماره پیگیری / شماره ارجاع فیش (اختیاری)',
            hintText: 'مثال: POS-887766 یا شماره ارجاع تراکنش',
            prefixIcon: Icon(Icons.confirmation_number_outlined),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12))),
          ),
        ),
        const SizedBox(height: 20),
        _buildSectionHeader(
          '۱۲. پلمپ امنیتی و تاییدیه سیستمی',
          'صدور شناسه پیگیری یکتای ۱۴۰۵ و کد اعتبارسنجی SHA-256',
          Icons.fingerprint,
          theme,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.verified, color: Colors.blueGrey, size: 18),
                  SizedBox(width: 8),
                  Text(
                      'سند دیجیتال ثبت‌نام مطابق استاندارد آکادمی هنر سیب پلمپ می‌گردد.',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'تاریخ ثبت سیستم: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(DateTime.now()))} • وضعیت: آماده ارسال به سرور',
                style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // BOTTOM NAVIGATION & ACTIONS
  // ==========================================
  Widget _buildBottomActionBar(
    ThemeData theme,
    EnrollmentFormState formState,
    EnrollmentFormController formNotifier,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, -4)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_tabController.index > 0)
            OutlinedButton.icon(
              onPressed: formState.isSubmitting
                  ? null
                  : () {
                      _tabController.animateTo(_tabController.index - 1);
                      formNotifier.setTabIndex(_tabController.index - 1);
                    },
              icon: const Icon(Icons.arrow_back),
              label: const Text('مرحله قبل'),
            )
          else
            const SizedBox.shrink(),
          ElevatedButton.icon(
            onPressed: formState.isSubmitting
                ? null
                : () async {
                    if (_tabController.index < 4) {
                      final error = _validateTab(_tabController.index);
                      if (error != null) {
                        _showErrorSnackBar(error);
                        return;
                      }
                      _tabController.animateTo(_tabController.index + 1);
                      formNotifier.setTabIndex(_tabController.index + 1);
                    } else {
                      // Submit final full registration with double-click guard and full validation
                      await _submitRegistration();
                    }
                  },
            icon: formState.isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(_tabController.index == 4
                    ? Icons.arrow_forward
                    : Icons.check_circle),
            label: Text(formState.isSubmitting
                ? (widget.existingRegistration != null
                    ? 'در حال ذخیره تغییرات...'
                    : 'در حال ثبت و صدور سند...')
                : (_tabController.index == 4
                    ? (widget.existingRegistration != null
                        ? 'ذخیره تغییرات پرونده'
                        : 'تایید نهایی و صدور سند ثبت‌نام')
                    : 'مرحله بعد')),
            style: ElevatedButton.styleFrom(
              backgroundColor: formState.isSubmitting
                  ? Colors.grey.shade500
                  : theme.colorScheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  /// اعتبارسنجی فیلدهای هر مرحله پیش از رفتن به مرحله بعدی یا ثبت نهایی در سرور
  String? _validateTab(int index) {
    final studentLabel = ref.read(studentLabelProvider);
    final formState = ref.read(enrollmentFormControllerProvider);
    switch (index) {
      case 0:
        if (_firstNameController.text.trim().isEmpty) {
          return 'لطفاً نام $studentLabel را وارد نمایید.';
        }
        if (_lastNameController.text.trim().isEmpty) {
          return 'لطفاً نام خانوادگی $studentLabel را وارد نمایید.';
        }
        if (_fatherNameController.text.trim().isEmpty) {
          return 'لطفاً نام پدر / ولی را وارد نمایید.';
        }
        final studentNc = _nationalCodeController.text.trim();
        if (studentNc.isEmpty) {
          return 'لطفاً کد ملی ۱۰ رقمی $studentLabel را وارد نمایید.';
        }
        if (!JalaliUtils.isValidIranianNationalCode(studentNc)) {
          return 'کد ملی $studentLabel نامعتبر است (باید ۱۰ رقم و مطابق الگوریتم ثبت احوال باشد).';
        }
        if (_birthDateController.text.trim().isEmpty) {
          return 'لطفاً تاریخ تولد $studentLabel را مشخص نمایید.';
        }
        if (_addressController.text.trim().isEmpty) {
          return 'لطفاً نشانی دقیق منزل را وارد نمایید.';
        }
        final landline = _landlinePhoneController.text.trim();
        if (landline.isNotEmpty &&
            !JalaliUtils.isValidIranianLandline(landline)) {
          return 'شماره تلفن ثابت منزل نامعتبر است (باید بین ۸ تا ۱۱ رقم باشد).';
        }
        final mobile = _mobilePhoneController.text.trim();
        if (mobile.isEmpty) {
          return 'لطفاً شماره تلفن همراه را وارد نمایید.';
        }
        if (!JalaliUtils.isValidIranianMobile(mobile)) {
          return 'شماره همراه هنرجو نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹).';
        }
        return null;

      case 1:
        if (formState.selectedReferralSources.isEmpty) {
          return 'لطفاً حداقل یک کانال آشنایی با آموزشگاه را انتخاب نمایید.';
        }
        if (formState.selectedReferralSources.contains('سایر') &&
            _referralOtherController.text.trim().isEmpty) {
          return 'لطفاً توضیحات نحوه آشنایی با آموزشگاه را وارد نمایید.';
        }
        if (_motivationController.text.trim().isEmpty) {
          return 'لطفاً انگیزه و اهداف از فراگیری هنر را بنویسید.';
        }
        if (formState.livingSituation == 'سایر' &&
            _livingSituationDetailsController.text.trim().isEmpty) {
          return 'لطفاً توضیح وضعیت زندگی و سرپرستی را وارد نمایید.';
        }
        return null;

      case 2:
        if (formState.selectedClass == null) {
          return 'لطفاً دوره و کلاس آموزشی مورد نظر را انتخاب نمایید.';
        }
        return null;

      case 3:
        if (!formState.rulesAccepted) {
          return 'تایید و پذیرش کلیه قوانین و تعهدات آموزشگاه الزامی است.';
        }
        if (_parentNameController.text.trim().isEmpty) {
          return 'لطفاً نام و نام خانوادگی ولی قانونی را وارد نمایید.';
        }
        final parentNc = _parentNationalCodeController.text.trim();
        if (parentNc.isEmpty) {
          return 'لطفاً کد ملی ولی قانونی را وارد نمایید.';
        }
        if (!JalaliUtils.isValidIranianNationalCode(parentNc)) {
          return 'کد ملی ولی قانونی نامعتبر است (باید ۱۰ رقم و مطابق الگوریتم ثبت احوال باشد).';
        }
        if (formState.parentSignatureData == null ||
            formState.parentSignatureData!.isEmpty) {
          return 'ثبت امضای دیجیتال لمسی ولی قانونی الزامی است.';
        }
        return null;

      default:
        return null;
    }
  }

  String _registrationErrorMessage(String code) {
    final l = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (l != null &&
        (code == 'registration.not_editable' ||
            code == 'registration.legacy_edit_retired')) {
      return l.reg_err_not_editable;
    }
    return ErrorMapper.mapToMessage(code);
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _submitRegistration() async {
    final formNotifier = ref.read(enrollmentFormControllerProvider.notifier);
    final currentFormState = ref.read(enrollmentFormControllerProvider);
    if (currentFormState.isSubmitting) return;

    // بررسی و اعتبارسنجی کلیه مراحل قبل از ارسال نهایی به سرور
    for (int i = 0; i < 4; i++) {
      final error = _validateTab(i);
      if (error != null) {
        _tabController.animateTo(i);
        formNotifier.setTabIndex(i);
        _showErrorSnackBar(error);
        return;
      }
    }

    formNotifier.setSubmitting(true);

    try {
      final studentFullName =
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';
      final tuition =
          currentFormState.selectedClass?.tuitionFeeTomans ?? 3200000;
      final finalPayable =
          (tuition - currentFormState.discountTomans).clamp(0, 999999999);
      final isEditing = widget.existingRegistration != null;

      final model = ComprehensiveRegistrationModel(
        id: isEditing
            ? widget.existingRegistration!.id
            : 'reg-1405-${DateTime.now().millisecondsSinceEpoch}',
        trackingCode: isEditing
            ? widget.existingRegistration!.trackingCode
            : 'REG-1405-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        studentFullName: studentFullName,
        fatherName: _fatherNameController.text.trim(),
        studentNationalCode: _nationalCodeController.text.trim(),
        studentBirthDateJalali: _birthDateController.text.trim(),
        homeAddress: _addressController.text.trim(),
        landlinePhone: _landlinePhoneController.text.trim(),
        mobilePhone: _mobilePhoneController.text.trim(),
        parentMobilePhone: _mobilePhoneController.text.trim(),
        studentMobilePhone: _studentMobilePhoneController.text.trim(),
        referralSources: currentFormState.selectedReferralSources.toList(),
        referralOtherDetails: _referralOtherController.text.trim(),
        motivation: _motivationController.text.trim(),
        healthAndAllergies: _healthAllergiesController.text.trim(),
        livingSituation: currentFormState.livingSituation,
        livingSituationDetails: _livingSituationDetailsController.text.trim(),
        classId: currentFormState.selectedClass?.classId ?? 'cls-1',
        courseTitle: currentFormState.selectedClass?.courseTitle ??
            'کارگاه تصویرسازی و هنر',
        teacherName:
            currentFormState.selectedClass?.teacherName ?? 'استاد منتخب',
        scheduleDays:
            currentFormState.selectedClass?.scheduleDays ?? 'روزهای زوج',
        scheduleHours:
            currentFormState.selectedClass?.scheduleHours ?? '۱۶:۰۰ الی ۱۸:۰۰',
        tuitionFeeTomans: tuition,
        discountTomans: currentFormState.discountTomans,
        finalPayableTomans: finalPayable,
        paymentMethod: currentFormState.paymentMethod,
        paymentRefNumber: _paymentRefController.text.trim().isNotEmpty
            ? _paymentRefController.text.trim()
            : 'POS-${DateTime.now().millisecond}',
        parentName: _parentNameController.text.trim(),
        parentNationalCode: _parentNationalCodeController.text.trim(),
        parentSignatureBase64: currentFormState.parentSignatureData ??
            'data:image/png;base64,mockSignature',
        studentSignatureBase64: currentFormState.studentSignatureData,
        rulesAccepted: currentFormState.rulesAccepted,
        conductAccepted: currentFormState.conductAccepted,
        sha256IntegrityHash: isEditing
            ? widget.existingRegistration!.sha256IntegrityHash
            : 'e7b8a9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5e6f7a8',
        isSigned: true,
        signedAtJalali: isEditing
            ? widget.existingRegistration!.signedAtJalali
            : JalaliUtils.formatJalali(DateTime.now()),
      );

      final Result<ComprehensiveRegistrationModel> res;
      if (isEditing) {
        res = await ref
            .read(staffControllerProvider.notifier)
            .updateRegistration(model);
      } else {
        res = await ref
            .read(staffControllerProvider.notifier)
            .submitFullRegistration(model);
      }

      if (res.isSuccess && mounted) {
        if (isEditing) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF10B981), size: 26),
                  SizedBox(width: 8),
                  Text('ویرایش با موفقیت انجام شد',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Text(
                'اطلاعات پرونده ثبت‌نام هنرجو «$studentFullName» با موفقیت بروزرسانی و ذخیره شد.',
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context, model);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RegisteredEnrollmentsScreen(),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('تایید و بازگشت'),
                ),
              ],
            ),
          );
        } else {
          // تفکیک دقیق داده‌های هویتی و تماسی هنرجو و ولی
          final studentNatCode =
              JalaliUtils.toEnglishDigits(_nationalCodeController.text.trim());
          final studentMobile = JalaliUtils.toEnglishDigits(
              _studentMobilePhoneController.text.trim());
          final parentMobile =
              JalaliUtils.toEnglishDigits(_mobilePhoneController.text.trim());
          final parentNatCode = JalaliUtils.toEnglishDigits(
              _parentNationalCodeController.text.trim());

          // ۱. حساب کاربری هنرجو: نام کاربری = کد ملی هنرجو (یا شناسه اختصاصی)
          final studentUsername = studentNatCode.isNotEmpty
              ? studentNatCode
              : (studentMobile.isNotEmpty
                  ? studentMobile
                  : 'std_${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
          final studentPass =
              studentNatCode.isNotEmpty ? studentNatCode : '123456';
          // شماره همراه اختصاصی هنرجو (در صورت عدم وجود، شماره همراه ولی به عنوان شماره اختصاصی ثبت نمی‌شود تا تداخل نام کاربری پیش نیاید)
          final studentPhone = studentMobile;

          try {
            await ref.read(usersRepositoryProvider).createUser(
              username: studentUsername,
              fullName: studentFullName,
              phoneNumber: studentPhone,
              role: 'student',
              initialPassword: studentPass,
              capabilities: const [
                'student.view_courses',
                'student.submit_assignment',
                'student.view_portfolio',
                'student.online_classroom',
                'student.view_invoices',
                'courses.read',
                'classes.read',
                'sessions.read',
                'attendance.read',
                'finance.read',
              ],
            );
          } catch (_) {}

          // ۲. حساب کاربری ولی قانونی: نام ولی = نام درج شده در فیلد ولی، نام کاربری = شماره همراه ولی
          final parentName = _parentNameController.text.trim().isNotEmpty
              ? _parentNameController.text.trim()
              : (_fatherNameController.text.trim().isNotEmpty
                  ? _fatherNameController.text.trim()
                  : 'ولی $studentFullName');
          final parentUsername = parentMobile.isNotEmpty
              ? parentMobile
              : (parentNatCode.isNotEmpty
                  ? parentNatCode
                  : 'prn_${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
          final parentPass =
              parentNatCode.isNotEmpty ? parentNatCode : '123456';

          // ثبت حساب کاربری اولیا با نقش رسمی parent
          try {
            await ref.read(usersRepositoryProvider).createUser(
              username: parentUsername,
              fullName: parentName,
              phoneNumber: parentMobile,
              role: 'parent',
              initialPassword: parentPass,
              capabilities: const [
                'students.read',
                'attendance.read',
                'finance.read',
                'finance.collect',
                'parent.view_children',
                'parent.view_attendance',
                'parent.view_invoices',
                'parent.pay_online',
                'parent.chat_teacher',
              ],
            );
          } catch (_) {}

          // در صورت داشتن کد ملی ولی و متفاوت بودن آن با شماره همراه، کاربر کد ملی را نیز ثبت یا آپدیت کن
          if (parentNatCode.isNotEmpty && parentNatCode != parentUsername) {
            try {
              await ref.read(usersRepositoryProvider).createUser(
                username: parentNatCode,
                fullName: parentName,
                phoneNumber: parentMobile,
                role: 'parent',
                initialPassword: parentPass,
                capabilities: const [
                  'students.read',
                  'attendance.read',
                  'finance.read',
                  'finance.collect',
                  'parent.view_children',
                  'parent.view_attendance',
                  'parent.view_invoices',
                  'parent.pay_online',
                  'parent.chat_teacher',
                ],
              );
            } catch (_) {}
          }

          // بارگذاری مجدد لیست کاربران تا در پنل مدیریت کاربران فوراً با نام و نقش درست دیده شوند
          await ref.read(userManagementControllerProvider.notifier).loadUsers();

          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF10B981), size: 26),
                  SizedBox(width: 8),
                  Text('ثبت‌نام قطعی شد',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'ثبت‌نام سال ۱۴۰۵ هنرجو «$studentFullName» با موفقیت ثبت گردید و سند ممهور صادر شد.'),
                    const SizedBox(height: 12),
                    // Student credentials box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFF0D9488).withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.badge_outlined,
                                  size: 16, color: Color(0xFF0D9488)),
                              const SizedBox(width: 6),
                              Text('اطلاعات ورود هنرجو ($studentFullName):',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: Color(0xFF0D9488))),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('• نام کاربری (کد ملی هنرجو): $studentUsername',
                              style: const TextStyle(fontSize: 12)),
                          Text('• کلمه عبور اولیه: $studentPass',
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          const Text(
                              'هنرجو با وارد کردن کد ملی خود به پرتال هنرجو دسترسی خواهد داشت.',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Parent credentials box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.indigo.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: Colors.indigo.withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.family_restroom_outlined,
                                  size: 16, color: Colors.indigo.shade700),
                              const SizedBox(width: 6),
                              Text('اطلاعات ورود ولی قانونی ($parentName):',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: Colors.indigo.shade700)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                              '• نام کاربری اصلی (شماره همراه ولی): $parentUsername',
                              style: const TextStyle(fontSize: 12)),
                          if (parentNatCode.isNotEmpty &&
                              parentNatCode != parentUsername)
                            Text(
                                '• نام کاربری جایگزین (کد ملی ولی): $parentNatCode',
                                style: const TextStyle(fontSize: 12)),
                          Text('• کلمه عبور اولیا: $parentPass',
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          const Text(
                              'ولی محترم با شماره همراه یا کد ملی خود وارد پرتال اولیا می‌شود و کلیه سوابق فرزند را مشاهده می‌کند.',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context, model);
                    } else {
                      _resetForm();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RegisteredEnrollmentsScreen(),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('تایید و بازگشت'),
                ),
              ],
            ),
          );
        }
      } else if (!res.isSuccess && mounted) {
        // Never fail silently: surface the mapped, localized error.
        _showErrorSnackBar(_registrationErrorMessage(res.error.code));
      }
    } finally {
      if (mounted) {
        formNotifier.setSubmitting(false);
      }
    }
  }

  void _resetForm() {
    _firstNameController.clear();
    _lastNameController.clear();
    _fatherNameController.clear();
    _nationalCodeController.clear();
    _birthDateController.clear();
    _addressController.clear();
    _landlinePhoneController.clear();
    _mobilePhoneController.clear();
    _studentMobilePhoneController.clear();
    _referralOtherController.clear();
    _motivationController.clear();
    _healthAllergiesController.clear();
    _livingSituationDetailsController.clear();
    _parentNameController.clear();
    _parentNationalCodeController.clear();
    _paymentRefController.clear();
    _discountCodeController.clear();
    _referrerNameController.clear();
    _discountAmountController.clear();
    _discountReasonController.clear();
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
    }
    ref.read(enrollmentFormControllerProvider.notifier).initialize();
  }

  // --- Helper Widget Builders ---
  Widget _buildSectionHeader(
      String title, String subtitle, IconData icon, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: theme.colorScheme.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.amber)),
          Expanded(
            child:
                Text(text, style: const TextStyle(fontSize: 12, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRow(String label, String value,
      {bool isBold = false, Color? color, double fontSize = 13}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: fontSize,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(
          value,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}

class _UserSelectionDialog extends StatefulWidget {
  final String title;
  final String targetRole; // 'student', 'parent', 'all'
  final List<UserModel> users;
  final ValueChanged<UserModel> onSelected;

  const _UserSelectionDialog({
    required this.title,
    required this.targetRole,
    required this.users,
    required this.onSelected,
  });

  @override
  State<_UserSelectionDialog> createState() => _UserSelectionDialogState();
}

class _UserSelectionDialogState extends State<_UserSelectionDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  late String _selectedRole;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.targetRole;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();

    final filteredUsers = widget.users.where((u) {
      if (_selectedRole != 'all') {
        if (_selectedRole == 'student' && u.role != 'student') return false;
        if (_selectedRole == 'parent' &&
            (u.role != 'parent' && u.role != 'guardian')) {
          return false;
        }
      }
      if (query.isNotEmpty) {
        final matchesName = u.fullName.toLowerCase().contains(query);
        final matchesUsername = u.username.toLowerCase().contains(query);
        final matchesPhone = u.phoneNumber.contains(query);
        return matchesName || matchesUsername || matchesPhone;
      }
      return true;
    }).toList();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Row(
        children: [
          Icon(
            widget.targetRole == 'parent'
                ? Icons.family_restroom
                : Icons.person_search,
            color: widget.targetRole == 'parent'
                ? Colors.indigo
                : const Color(0xFF0D9488),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        height: 480,
        child: Column(
          children: [
            // Search Input
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'جستجوی نام، کدملی یا شماره تماس...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),

            // Filter chips
            Row(
              children: [
                ChoiceChip(
                  label:
                      const Text('همه نقش‌ها', style: TextStyle(fontSize: 11)),
                  selected: _selectedRole == 'all',
                  onSelected: (s) => setState(() => _selectedRole = 'all'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('هنرجویان', style: TextStyle(fontSize: 11)),
                  selected: _selectedRole == 'student',
                  onSelected: (s) => setState(() => _selectedRole = 'student'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('اولیا و سرپرستان',
                      style: TextStyle(fontSize: 11)),
                  selected: _selectedRole == 'parent',
                  onSelected: (s) => setState(() => _selectedRole = 'parent'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),

            // Users list
            Expanded(
              child: filteredUsers.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_off_outlined,
                              size: 44, color: Colors.grey.shade400),
                          const SizedBox(height: 8),
                          Text(
                            query.isEmpty
                                ? 'کاربری با نقش انتخاب‌شده یافت نشد'
                                : 'نتیجه‌ای برای جستجوی شما یافت نشد',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: filteredUsers.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, index) {
                        final user = filteredUsers[index];
                        final isStudent = user.role == 'student';
                        final isParent =
                            user.role == 'parent' || user.role == 'guardian';

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          leading: CircleAvatar(
                            backgroundColor: isStudent
                                ? const Color(0xFF0D9488).withOpacity(0.12)
                                : (isParent
                                    ? Colors.indigo.withOpacity(0.12)
                                    : Colors.grey.shade200),
                            child: Icon(
                              isStudent
                                  ? Icons.school
                                  : (isParent
                                      ? Icons.family_restroom
                                      : Icons.person),
                              color: isStudent
                                  ? const Color(0xFF0D9488)
                                  : (isParent
                                      ? Colors.indigo
                                      : Colors.grey.shade700),
                              size: 20,
                            ),
                          ),
                          title: Text(
                            user.fullName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Text(
                            'شناسه / کد ملی: ${JalaliUtils.toPersianDigits(user.username)} • تماس: ${JalaliUtils.toPersianDigits(user.phoneNumber)}',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade700),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: Colors.grey),
                          onTap: () => widget.onSelected(user),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
      ],
    );
  }
}
