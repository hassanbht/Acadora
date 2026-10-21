import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../../core/jalali_utils.dart';
import '../../../core/result.dart';
import '../../../l10n/app_localizations.dart';
import '../application/registration_wizard_controller.dart';
import '../data/registration_repository.dart';
import '../../academic/data/academic_repository.dart';
import '../../forms/data/forms_repository.dart';
import '../../forms/presentation/registration_form_settings_screen.dart';
import '../../people/presentation/person_directory_screen.dart';
import '../../staff/presentation/screens/registered_enrollments_screen.dart';
import 'online_checkout_sheet.dart';
import 'registration_detail_screen.dart';

/// Phase 3 — the registration wizard for reception/admin, students and guardians (same server rules for all).
/// Modern Tab-View interface with separated, card-based sections:
/// 1. Student → 2. Course/Offering → 3. Class → 4. Details → 5. Price/Discount → 6. Payment plan → 7. Review.
/// Every amount on screen comes from the server quote/registration; business rules are never evaluated here.
class RegistrationWizardScreen extends ConsumerStatefulWidget {
  const RegistrationWizardScreen({super.key, this.mode = RegistrationMode.staff});

  final RegistrationMode mode;

  @override
  ConsumerState<RegistrationWizardScreen> createState() => _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState extends ConsumerState<RegistrationWizardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _search = TextEditingController();
  final _coupon = TextEditingController();
  final _referral = TextEditingController();
  final _manualAmount = TextEditingController();
  final _manualReason = TextEditingController();
  final _studentFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: RegistrationStep.values.length, vsync: this);
    Future.microtask(() {
      ref.read(registrationWizardControllerProvider.notifier).start(widget.mode);
      ref.read(formsRepositoryProvider).getRegistrationFieldConfigsAsync();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _search.dispose();
    _coupon.dispose();
    _referral.dispose();
    _manualAmount.dispose();
    _manualReason.dispose();
    super.dispose();
  }

  RegistrationWizardController get _c => ref.read(registrationWizardControllerProvider.notifier);

  void _showWarningSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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

  bool _validateCurrentStep(BuildContext context, RegistrationWizardState s) {
    final l10n = AppLocalizations.of(context);
    final formRepo = ref.read(formsRepositoryProvider);
    final fieldConfigs = formRepo.getRegistrationFieldConfigs();

    if (s.step == RegistrationStep.student) {
      if (s.mode == RegistrationMode.staff) {
        if (s.useNewStudent) {
          if (_studentFormKey.currentState?.validate() == false) {
            _showWarningSnackBar(context, 'لطفاً خطاهای فرم ثبت‌نام هنرجو را اصلاح فرمایید.');
            return false;
          }

          final isFirstNameRequired = fieldConfigs.isFieldRequired('student.first_name', defaultValue: true);
          if (isFirstNameRequired && s.newFirstName.trim().isEmpty) {
            _showWarningSnackBar(context, 'لطفاً نام هنرجو را وارد نمایید.');
            return false;
          }

          final isLastNameRequired = fieldConfigs.isFieldRequired('student.last_name', defaultValue: true);
          if (isLastNameRequired && s.newLastName.trim().isEmpty) {
            _showWarningSnackBar(context, 'لطفاً نام خانوادگی هنرجو را وارد نمایید.');
            return false;
          }

          // تاریخ تولد هنرجو
          final isBirthDateRequired = fieldConfigs.isFieldRequired('student.birth_date', defaultValue: false);
          if (isBirthDateRequired && s.newBirthDateUtc == null) {
            _showWarningSnackBar(context, 'لطفاً تاریخ تولد هنرجو را مشخص فرمایید.');
            return false;
          }

          // اعتبارسنجی کد ملی هنرجو
          final isNationalIdRequired = fieldConfigs.isFieldRequired('student.national_id', defaultValue: false);
          final nationalCode = s.newNationalCode.trim();
          if (isNationalIdRequired && nationalCode.isEmpty) {
            _showWarningSnackBar(context, 'کد ملی هنرجو الزامی است.');
            return false;
          }
          if (nationalCode.isNotEmpty) {
            final nationalCodeError = JalaliUtils.validateIranianNationalCode(nationalCode, isRequired: isNationalIdRequired);
            if (nationalCodeError != null) {
              _showWarningSnackBar(context, 'کد ملی هنرجو: $nationalCodeError');
              return false;
            }
          }

          // اعتبارسنجی شماره همراه هنرجو
          final isMobileRequired = fieldConfigs.isFieldRequired('student.mobile', defaultValue: false);
          final mobile = s.newMobile.trim();
          if (isMobileRequired && mobile.isEmpty) {
            _showWarningSnackBar(context, 'شماره همراه هنرجو الزامی است.');
            return false;
          }
          if (mobile.isNotEmpty) {
            final mobileError = JalaliUtils.validateIranianMobile(mobile, isRequired: isMobileRequired);
            if (mobileError != null) {
              _showWarningSnackBar(context, 'شماره همراه هنرجو: $mobileError');
              return false;
            }
          }

          // اعتبارسنجی شماره همراه ولی
          final isGuardianMobileRequired = fieldConfigs.isFieldRequired('guardian.mobile', defaultValue: true);
          final guardianMobile = s.guardianMobile.trim();
          if (isGuardianMobileRequired && guardianMobile.isEmpty &&
              (s.guardianFirstName.trim().isNotEmpty || s.guardianLastName.trim().isNotEmpty)) {
            _showWarningSnackBar(context, 'لطفاً شماره همراه ولی/سرپرست را وارد فرمایید.');
            return false;
          }
          if (guardianMobile.isNotEmpty) {
            final guardianMobileError = JalaliUtils.validateIranianMobile(guardianMobile, isRequired: isGuardianMobileRequired);
            if (guardianMobileError != null) {
              _showWarningSnackBar(context, 'شماره همراه ولی/سرپرست: $guardianMobileError');
              return false;
            }
          }

          final isGuardianNationalIdRequired = fieldConfigs.isFieldRequired('guardian.national_id', defaultValue: false);
          final guardianNationalCode = s.guardianNationalCode.trim();
          if (isGuardianNationalIdRequired && guardianNationalCode.isEmpty &&
              (s.guardianFirstName.trim().isNotEmpty || s.guardianLastName.trim().isNotEmpty)) {
            _showWarningSnackBar(context, 'کد ملی ولی/سرپرست الزامی است.');
            return false;
          }
          if (guardianNationalCode.isNotEmpty) {
            final error = JalaliUtils.validateIranianNationalCode(guardianNationalCode, isRequired: isGuardianNationalIdRequired);
            if (error != null) {
              _showWarningSnackBar(context, '${l10n.reg_guardian_national_code_optional}: $error');
              return false;
            }
          }

          // اگر مشخصات ولی وارد شده اما موبایل خالی است
          if ((s.guardianFirstName.trim().isNotEmpty || s.guardianLastName.trim().isNotEmpty) &&
              guardianMobile.isEmpty) {
            _showWarningSnackBar(context, 'لطفاً شماره همراه ولی/سرپرست را وارد فرمایید.');
            return false;
          }
        } else {
          if (s.selectedStudent == null) {
            _showWarningSnackBar(context, 'لطفاً یک هنرجو را جستجو و انتخاب نمایید، یا گزینه «هنرجوی جدید» را فعال فرمایید.');
            return false;
          }
        }
      } else if (s.mode == RegistrationMode.guardian) {
        if (s.selectedStudent == null) {
          _showWarningSnackBar(context, 'لطفاً یکی از فرزندان خود را جهت ثبت‌نام انتخاب فرمایید.');
          return false;
        }
      }
    } else if (s.step == RegistrationStep.course) {
      if (s.selectedCourseId == null) {
        _showWarningSnackBar(context, 'لطفاً دوره آموزشی مورد نظر را انتخاب نمایید.');
        return false;
      }
    } else if (s.step == RegistrationStep.classSelection) {
      if (s.selectedClassId == null) {
        _showWarningSnackBar(context, 'لطفاً کلاس آموزشی مورد نظر را انتخاب نمایید.');
        return false;
      }
    } else if (s.step == RegistrationStep.details) {
      final isNotesRequired = fieldConfigs.isFieldRequired('custom.notes', defaultValue: false);
      if (isNotesRequired && s.notes.trim().isEmpty) {
        _showWarningSnackBar(context, 'تکمیل بخش توضیحات و یادداشت ثبت‌نام برای این آموزشگاه الزامی است.');
        return false;
      }
    }
    return true;
  }

  Future<void> _handleContinue() async {
    final s = ref.read(registrationWizardControllerProvider);
    final steps = RegistrationStep.values;

    if (s.step == RegistrationStep.review) {
      await _c.submit();
      return;
    }

    if (!_validateCurrentStep(context, s)) {
      return;
    }

    final nextIndex = s.step.index + 1;
    if (nextIndex < steps.length) {
      final next = steps[nextIndex];
      if (next == RegistrationStep.pricing || next == RegistrationStep.review) {
        await _c.requestQuote();
      }
      _c.goTo(next);
      _tabController.animateTo(nextIndex);
    }
  }

  String _toman(AppLocalizations l, int rials) => l.reg_amount_toman(JalaliUtils.formatNumber(rials ~/ 10));

  String _date(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    return d == null ? '' : JalaliUtils.formatJalali(d.toLocal());
  }

  String _stepTitle(AppLocalizations l, RegistrationStep step) => switch (step) {
        RegistrationStep.student => l.reg_step_student,
        RegistrationStep.course => l.reg_step_course,
        RegistrationStep.classSelection => l.reg_step_class,
        RegistrationStep.details => l.reg_step_details,
        RegistrationStep.pricing => l.reg_step_pricing,
        RegistrationStep.paymentPlan => l.reg_step_plan,
        RegistrationStep.review => l.reg_step_review,
      };

  IconData _stepIcon(RegistrationStep step) => switch (step) {
        RegistrationStep.student => Icons.person_rounded,
        RegistrationStep.course => Icons.school_rounded,
        RegistrationStep.classSelection => Icons.meeting_room_rounded,
        RegistrationStep.details => Icons.description_rounded,
        RegistrationStep.pricing => Icons.calculate_rounded,
        RegistrationStep.paymentPlan => Icons.payments_rounded,
        RegistrationStep.review => Icons.fact_check_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = ref.watch(registrationWizardControllerProvider);
    final steps = RegistrationStep.values;

    // Listen to external controller step changes to keep TabController in sync
    ref.listen<RegistrationWizardState>(
      registrationWizardControllerProvider,
      (prev, next) {
        if (prev?.step != next.step && _tabController.index != next.step.index) {
          _tabController.animateTo(next.step.index);
        }
      },
    );

    if (s.status == RegistrationUiStatus.success && s.result != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.reg_title)),
        body: _ResultView(
          detail: s.result!,
          mode: s.mode,
          toman: (r) => _toman(l, r),
          date: _date,
        ),
      );
    }

    final currentIndex = s.step.index;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.reg_title),
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            tooltip: 'تنظیمات فیلدهای فرم ثبت‌نام آموزشگاه',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RegistrationFormSettingsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'مشاهده و ویرایش ثبت‌نام‌ها',
            icon: const Icon(Icons.folder_shared_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RegisteredEnrollmentsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'بانک اشخاص (Person)',
            icon: const Icon(Icons.people_alt_outlined),
            onPressed: () => PersonDirectoryScreen.open(context),
          ),
        ],
      ),
      body: Column(
        children: [
          if (s.status == RegistrationUiStatus.loading || s.status == RegistrationUiStatus.submitting)
            const LinearProgressIndicator(minHeight: 3),
          if (s.error != null)
            _ErrorBanner(
              error: s.error!,
              status: s.status,
              onRetry: s.status == RegistrationUiStatus.businessError ? null : () => _c.goTo(s.step),
            ),

          // Modern Step Progress & Header
          _buildProgressHeader(context, l, s, steps),

          // Scrollable Step Tabs
          _buildStepTabBar(context, l, s, steps),

          // Step Content Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(), // Disallow swiping to enforce field validation
              children: [
                _buildTabWrapper(_studentStep(l, s)),
                _buildTabWrapper(_courseStep(l, s)),
                _buildTabWrapper(_classStep(l, s)),
                _buildTabWrapper(_detailsStep(l, s)),
                _buildTabWrapper(_pricingStep(l, s)),
                _buildTabWrapper(_planStep(l, s)),
                _buildTabWrapper(_reviewStep(l, s)),
              ],
            ),
          ),
        ],
      ),

      // Fixed Modern Bottom Action Bar
      bottomNavigationBar: _buildBottomActionBar(context, l, s, steps, currentIndex),
    );
  }

  Widget _buildTabWrapper(Widget content) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: content,
    );
  }

  Widget _buildProgressHeader(
    BuildContext context,
    AppLocalizations l,
    RegistrationWizardState s,
    List<RegistrationStep> steps,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final progress = (s.step.index + 1) / steps.length;
    final percent = ((s.step.index + 1) * 100 ~/ steps.length);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2)),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'گام ${JalaliUtils.toPersianDigits('${s.step.index + 1}')} از ${JalaliUtils.toPersianDigits('${steps.length}')}',
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _stepTitle(l, s.step),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Text(
                '${JalaliUtils.toPersianDigits('$percent')}٪ تکمیل شده',
                style: TextStyle(
                  color: primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepTabBar(
    BuildContext context,
    AppLocalizations l,
    RegistrationWizardState s,
    List<RegistrationStep> steps,
  ) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        indicatorColor: Colors.transparent,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: (targetIndex) async {
          final currentIndex = s.step.index;
          if (targetIndex > currentIndex) {
            if (!_validateCurrentStep(context, s)) {
              _tabController.index = currentIndex;
              return;
            }
            // Sequential validation check when jumping ahead
            for (var i = currentIndex; i < targetIndex; i++) {
              final stepAtI = steps[i];
              final simulatedState = s.copyWith(step: stepAtI);
              if (!_validateCurrentStep(context, simulatedState)) {
                _tabController.index = currentIndex;
                return;
              }
            }
          }

          final targetStep = steps[targetIndex];
          if (targetStep == RegistrationStep.pricing || targetStep == RegistrationStep.review) {
            await _c.requestQuote();
          }
          _c.goTo(targetStep);
        },
        tabs: [
          for (var i = 0; i < steps.length; i++)
            _buildTabPill(
              context: context,
              index: i,
              label: _stepTitle(l, steps[i]),
              icon: _stepIcon(steps[i]),
              isCurrent: i == s.step.index,
              isCompleted: i < s.step.index,
            ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required BuildContext context,
    required int index,
    required String label,
    required IconData icon,
    required bool isCurrent,
    required bool isCompleted,
  }) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    final bgColor = isCurrent
        ? primary.withValues(alpha: 0.12)
        : (isCompleted ? Colors.teal.withValues(alpha: 0.08) : Colors.transparent);
    final borderColor = isCurrent
        ? primary
        : (isCompleted ? Colors.teal.shade300 : theme.colorScheme.outlineVariant.withValues(alpha: 0.5));
    final textColor = isCurrent
        ? primary
        : (isCompleted ? Colors.teal.shade800 : theme.colorScheme.onSurfaceVariant);

    return Tab(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: isCurrent ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCurrent
                    ? primary
                    : (isCompleted ? Colors.teal : theme.colorScheme.outlineVariant.withValues(alpha: 0.8)),
              ),
              child: isCompleted
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : Text(
                      JalaliUtils.toPersianDigits('${index + 1}'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isCurrent ? Colors.white : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Icon(icon, size: 16, color: textColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    AppLocalizations l,
    RegistrationWizardState s,
    List<RegistrationStep> steps,
    int currentIndex,
  ) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (currentIndex > 0) ...[
              OutlinedButton.icon(
                onPressed: () {
                  final prev = steps[currentIndex - 1];
                  _c.goTo(prev);
                  _tabController.animateTo(prev.index);
                },
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(l.reg_back),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton(
                key: const Key('reg-wizard-continue'),
                onPressed: s.status == RegistrationUiStatus.submitting ? null : _handleContinue,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: s.status == RegistrationUiStatus.submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            s.step == RegistrationStep.review ? l.reg_submit : l.reg_next,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            s.step == RegistrationStep.review
                                ? Icons.check_circle_rounded
                                : Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 1: هنرجو (Student) ───────────────────────────────────────────────────────────────
  Widget _studentStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final formRepo = ref.read(formsRepositoryProvider);
    final configs = formRepo.getRegistrationFieldConfigs();

    if (s.mode == RegistrationMode.student) {
      return Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                child: Icon(Icons.person_rounded, size: 36, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 12),
              Text(
                l.reg_self_student,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'اطلاعات هویتی شما به عنوان هنرجو در سیستم ثبت و اعمال خواهد شد.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    if (s.mode == RegistrationMode.guardian) {
      if (s.studentResults.isEmpty) {
        return Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                s.status == RegistrationUiStatus.loading ? l.reg_loading : l.reg_empty,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(Icons.family_restroom_rounded, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  l.reg_select_child,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          for (final child in s.studentResults)
            Card(
              elevation: s.selectedStudent?.personId == child.personId ? 2 : 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: s.selectedStudent?.personId == child.personId
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  width: s.selectedStudent?.personId == child.personId ? 1.5 : 1,
                ),
              ),
              margin: const EdgeInsets.only(bottom: 8),
              child: RadioListTile<String>(
                value: child.personId,
                groupValue: s.selectedStudent?.personId,
                title: Text(child.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                secondary: CircleAvatar(
                  backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                  child: Icon(Icons.school_rounded, color: theme.colorScheme.primary, size: 20),
                ),
                onChanged: (_) => _c.selectStudent(child),
              ),
            ),
        ],
      );
    }

    // Staff Mode
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(l.reg_existing_student),
                icon: const Icon(Icons.search),
              ),
              ButtonSegment(
                value: true,
                label: Text(l.reg_new_student),
                icon: const Icon(Icons.person_add),
              ),
            ],
            selected: {s.useNewStudent},
            onSelectionChanged: (v) => _c.useNewStudent(v.first),
          ),
        ),
        const SizedBox(height: 16),
        if (!s.useNewStudent) ...[
          // Search existing student
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      labelText: l.reg_search_student_hint,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _search.clear();
                                _c.searchStudents('');
                              },
                            )
                          : null,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onSubmitted: _c.searchStudents,
                    onChanged: (v) {
                      if (v.trim().length >= 2) _c.searchStudents(v);
                    },
                  ),
                  if (s.status == RegistrationUiStatus.empty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(child: Text(l.reg_empty, style: theme.textTheme.bodyMedium)),
                    ),
                  if (s.studentResults.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('نتایج جستجو:', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    for (final st in s.studentResults)
                      Card(
                        elevation: 0,
                        color: s.selectedStudent?.personId == st.personId
                            ? theme.colorScheme.primary.withValues(alpha: 0.08)
                            : theme.colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: s.selectedStudent?.personId == st.personId
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        margin: const EdgeInsets.only(bottom: 6),
                        child: RadioListTile<String>(
                          value: st.personId,
                          groupValue: s.selectedStudent?.personId,
                          title: Text(st.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            [
                              if (st.nationalCodeLast4 != null) 'کد ملی: ••••${st.nationalCodeLast4}',
                              if (st.mobileLast4 != null) 'موبایل: •••${st.mobileLast4}',
                            ].join('   |   '),
                          ),
                          onChanged: (_) => _c.selectStudent(st),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (s.selectedStudent != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade400),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.green, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'هنرجوی انتخاب‌شده: ${s.selectedStudent!.fullName}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          'شناسه: ${s.selectedStudent!.personId}',
                          style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ] else ...[
          // New student registration form
          Form(
            key: _studentFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card 1: Student Information
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person_outline_rounded, color: theme.colorScheme.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'مشخصات فردی هنرجو',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          initialValue: s.newFirstName,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          decoration: InputDecoration(
                            labelText: '${configs.fieldLabel('student.first_name', l.reg_first_name)}${configs.isFieldRequired('student.first_name', defaultValue: true) ? ' *' : ''}',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (v) => configs.isFieldRequired('student.first_name', defaultValue: true) && (v == null || v.trim().isEmpty) ? 'لطفاً نام هنرجو را وارد نمایید' : null,
                          onChanged: (v) => _c.updateNewStudent(firstName: v),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: s.newLastName,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          decoration: InputDecoration(
                            labelText: '${configs.fieldLabel('student.last_name', l.reg_last_name)}${configs.isFieldRequired('student.last_name', defaultValue: true) ? ' *' : ''}',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (v) => configs.isFieldRequired('student.last_name', defaultValue: true) && (v == null || v.trim().isEmpty) ? 'لطفاً نام خانوادگی هنرجو را وارد نمایید' : null,
                          onChanged: (v) => _c.updateNewStudent(lastName: v),
                        ),
                        if (configs.isFieldEnabled('student.mobile', defaultValue: true)) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: s.newMobile,
                            keyboardType: TextInputType.phone,
                            autovalidateMode: AutovalidateMode.onUserInteraction,
                            inputFormatters: [
                              const IranDigitsOnlyFormatter(maxLength: 11),
                            ],
                            decoration: InputDecoration(
                              labelText: '${configs.fieldLabel('student.mobile', 'شماره همراه هنرجو')}${configs.isFieldRequired('student.mobile', defaultValue: false) ? ' *' : ' (اختیاری)'}',
                              hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                              prefixIcon: const Icon(Icons.phone_android),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) {
                              if (configs.isFieldRequired('student.mobile', defaultValue: false) && (v == null || v.trim().isEmpty)) {
                                return 'شماره همراه هنرجو الزامی است';
                              }
                              if (v == null || v.trim().isEmpty) return null;
                              return JalaliUtils.validateIranianMobile(v, isRequired: configs.isFieldRequired('student.mobile', defaultValue: false));
                            },
                            onChanged: (v) => _c.updateNewStudent(mobile: v),
                          ),
                        ],
                        if (configs.isFieldEnabled('student.birth_date', defaultValue: true)) ...[
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: () async {
                              final picked = await JalaliUtils.showJalaliDatePicker(
                                context,
                                minYear: 1320,
                                maxYear: Jalali.now().year,
                              );
                              if (picked == null) return;
                              final parts = JalaliUtils.toEnglishDigits(picked).split('/').map(int.tryParse).toList();
                              if (parts.length == 3 && parts.every((p) => p != null)) {
                                final g = Jalali(parts[0]!, parts[1]!, parts[2]!).toDateTime();
                                _c.updateNewStudent(birthDateUtc: DateTime.utc(g.year, g.month, g.day));
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                border: Border.all(color: theme.colorScheme.outlineVariant),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_month, color: Colors.grey),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${configs.fieldLabel('student.birth_date', 'تاریخ تولد هنرجو')}${configs.isFieldRequired('student.birth_date', defaultValue: false) ? ' *' : ' (اختیاری)'}',
                                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          s.newBirthDateUtc == null ? 'انتخاب تاریخ تولد' : JalaliUtils.formatJalali(s.newBirthDateUtc!),
                                          style: TextStyle(
                                            fontWeight: s.newBirthDateUtc != null ? FontWeight.bold : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_left, color: Colors.grey),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (configs.isFieldEnabled('student.national_id', defaultValue: true)) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: s.newNationalCode,
                            keyboardType: TextInputType.number,
                            autovalidateMode: AutovalidateMode.onUserInteraction,
                            inputFormatters: [
                              const IranDigitsOnlyFormatter(maxLength: 10),
                            ],
                            decoration: InputDecoration(
                              labelText: '${configs.fieldLabel('student.national_id', 'کد ملی هنرجو')}${configs.isFieldRequired('student.national_id', defaultValue: false) ? ' *' : ' (اختیاری)'}',
                              hintText: 'کد ۱۰ رقمی کارت ملی',
                              prefixIcon: const Icon(Icons.credit_card),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) {
                              if (configs.isFieldRequired('student.national_id', defaultValue: false) && (v == null || v.trim().isEmpty)) {
                                return 'کد ملی هنرجو الزامی است';
                              }
                              if (v == null || v.trim().isEmpty) return null;
                              return JalaliUtils.validateIranianNationalCode(v, isRequired: configs.isFieldRequired('student.national_id', defaultValue: false));
                            },
                            onChanged: (v) => _c.updateNewStudent(nationalCode: v),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 2: Guardian Information
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.family_restroom_rounded, color: theme.colorScheme.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              l.reg_guardian_section,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.reg_guardian_hint,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          initialValue: s.guardianFirstName,
                          decoration: InputDecoration(
                            labelText: l.reg_first_name,
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onChanged: (v) => _c.updateGuardian(firstName: v),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: s.guardianLastName,
                          decoration: InputDecoration(
                            labelText: l.reg_last_name,
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onChanged: (v) => _c.updateGuardian(lastName: v),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: s.guardianMobile,
                          keyboardType: TextInputType.phone,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          inputFormatters: [
                            const IranDigitsOnlyFormatter(maxLength: 11),
                          ],
                          decoration: InputDecoration(
                            labelText: '${configs.fieldLabel('guardian.mobile', l.reg_guardian_mobile)}${configs.isFieldRequired('guardian.mobile', defaultValue: true) ? ' *' : ' (اختیاری)'}',
                            hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                            prefixIcon: const Icon(Icons.phone_android),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (v) {
                            if (configs.isFieldRequired('guardian.mobile', defaultValue: true) && (v == null || v.trim().isEmpty)) {
                              return 'شماره همراه سرپرست الزامی است';
                            }
                            if (v == null || v.trim().isEmpty) return null;
                            return JalaliUtils.validateIranianMobile(v, isRequired: configs.isFieldRequired('guardian.mobile', defaultValue: true));
                          },
                          onChanged: (v) => _c.updateGuardian(mobile: v),
                        ),
                        if (configs.isFieldEnabled('guardian.national_id', defaultValue: true)) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('reg-guardian-national-code'),
                            initialValue: s.guardianNationalCode,
                            keyboardType: TextInputType.number,
                            autovalidateMode: AutovalidateMode.onUserInteraction,
                            inputFormatters: [
                              const IranDigitsOnlyFormatter(maxLength: 10),
                            ],
                            decoration: InputDecoration(
                              labelText: '${configs.fieldLabel('guardian.national_id', l.reg_guardian_national_code_optional)}${configs.isFieldRequired('guardian.national_id', defaultValue: false) ? ' *' : ' (اختیاری)'}',
                              prefixIcon: const Icon(Icons.credit_card),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) {
                              if (configs.isFieldRequired('guardian.national_id', defaultValue: false) && (v == null || v.trim().isEmpty)) {
                                return 'کد ملی سرپرست الزامی است';
                              }
                              if (v == null || v.trim().isEmpty) return null;
                              return JalaliUtils.validateIranianNationalCode(v, isRequired: configs.isFieldRequired('guardian.national_id', defaultValue: false));
                            },
                            onChanged: (v) => _c.updateGuardian(nationalCode: v),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: theme.colorScheme.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l.reg_family_login_hint,
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ── Step 2: دوره و سطح (Course & Offering) ────────────────────────────────────────────────
  Widget _courseStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final course = s.selectedCourse;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Branch Selector Card
        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, color: theme.colorScheme.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      l.reg_branch,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  value: s.selectedBranchId ?? (s.branches.length == 1 ? s.branches.first.id : null),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  items: [
                    if (s.branches.length > 1)
                      DropdownMenuItem<String?>(value: null, child: Text(l.reg_all_branches)),
                    for (final b in s.branches) DropdownMenuItem<String?>(value: b.id, child: Text(b.name)),
                  ],
                  onChanged: _c.selectBranch,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Courses List Section
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              Icon(Icons.school_outlined, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'انتخاب دوره آموزشی',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        if (s.courses.isEmpty && s.status != RegistrationUiStatus.loading)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.sentiment_dissatisfied_outlined, size: 36, color: Colors.grey),
                    const SizedBox(height: 8),
                    Text(l.reg_empty, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _c.selectBranch(s.selectedBranchId),
                      icon: const Icon(Icons.refresh),
                      label: Text(l.reg_retry),
                    ),
                  ],
                ),
              ),
            ),
          ),

        for (final c in s.courses)
          Builder(builder: (context) {
            final academicRepo = ref.read(academicRepositoryProvider);
            final tInfo = academicRepo.getTeachersFormattedForCourse(c.id);
            final sInfo = academicRepo.getScheduleFormattedForCourse(c.id);
            final isSelected = s.selectedCourseId == c.id;
            final tuitionRials = c.basePriceRials > 0
                ? c.basePriceRials
                : (academicRepo.getTuitionFeeByCourseId(c.id) * 10);

            return Card(
              elevation: isSelected ? 2 : 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  width: isSelected ? 1.8 : 1,
                ),
              ),
              color: isSelected
                  ? theme.colorScheme.primary.withValues(alpha: 0.05)
                  : theme.colorScheme.surface,
              margin: const EdgeInsets.only(bottom: 10),
              child: RadioListTile<String>(
                value: c.id,
                groupValue: s.selectedCourseId,
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.title,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (tuitionRials > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.colorScheme.primary.withValues(alpha: 0.12)
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _toman(l, tuitionRials),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (c.departmentName != null && c.departmentName!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            c.departmentName!,
                            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSecondaryContainer),
                          ),
                        ),
                      if (tInfo.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('استاد: $tInfo', style: const TextStyle(fontSize: 11)),
                        ),
                      if (sInfo.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('زمان: $sInfo', style: const TextStyle(fontSize: 11)),
                        ),
                    ],
                  ),
                ),
                onChanged: (_) => _c.selectCourse(c.id),
              ),
            );
          }),

        if (course != null && course.levels.length > 1) ...[
          const SizedBox(height: 12),
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.layers_outlined, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Text(l.reg_level, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    value: s.selectedLevelId,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(l.reg_any)),
                      for (final lv in course.levels)
                        DropdownMenuItem<String?>(
                          value: lv.id,
                          child: Text(lv.tuitionRials > 0 ? '${lv.name} (${_toman(l, lv.tuitionRials)})' : lv.name),
                        ),
                    ],
                    onChanged: (v) => _c.selectCourse(course.id, levelId: v, offeringId: s.selectedOfferingId),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (course != null && course.offerings.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.event_note_outlined, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Text(l.reg_offering, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    value: s.selectedOfferingId,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(l.reg_any)),
                      for (final o in course.offerings)
                        DropdownMenuItem<String?>(
                          value: o.id,
                          child: Text('${_date(o.startDateUtc)} — ${_toman(l, o.totalPriceRials)}'),
                        ),
                    ],
                    onChanged: (v) => _c.selectCourse(course.id, levelId: s.selectedLevelId, offeringId: v),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── Step 3: کلاس آموزشی (Class Selection) ──────────────────────────────────────────────────
  Widget _classStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);

    if (s.selectedCourseId == null) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.info_outline, size: 40, color: theme.colorScheme.primary),
                const SizedBox(height: 12),
                Text(l.reg_err_class_required, style: theme.textTheme.titleSmall, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    _c.goTo(RegistrationStep.course);
                    _tabController.animateTo(1);
                  },
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('انتقال به انتخاب دوره'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (s.classes.isEmpty) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              s.status == RegistrationUiStatus.loading ? l.reg_loading : l.reg_empty,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'کلاس‌های فعال دوره:',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        for (final cls in s.classes)
          Builder(builder: (context) {
            final isSelected = s.selectedClassId == cls.id;
            return Card(
              elevation: isSelected ? 2 : 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  width: isSelected ? 1.8 : 1,
                ),
              ),
              color: isSelected
                  ? theme.colorScheme.primary.withValues(alpha: 0.04)
                  : theme.colorScheme.surface,
              margin: const EdgeInsets.only(bottom: 12),
              child: RadioListTile<String>(
                value: cls.id,
                groupValue: s.selectedClassId,
                onChanged: (_) => _c.selectClass(cls.id),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${cls.title} — ${cls.levelTitle}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (cls.isFull)
                      Chip(
                        label: Text(l.reg_class_full, style: const TextStyle(fontSize: 10, color: Colors.white)),
                        backgroundColor: Colors.red.shade700,
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 15, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(cls.branchName, style: const TextStyle(fontSize: 12)),
                          if (cls.roomName != null) ...[
                            const SizedBox(width: 8),
                            const Text('•'),
                            const SizedBox(width: 8),
                            Text(l.reg_room(cls.roomName!), style: const TextStyle(fontSize: 12)),
                          ],
                        ],
                      ),
                      if (cls.teacherName != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_pin_outlined, size: 15, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(l.reg_teacher(cls.teacherName!), style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ],
                      if (cls.schedule.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.access_time_rounded, size: 15, color: Colors.grey),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                cls.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، '),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_outlined, size: 15, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            '${_date(cls.startDateUtc)}${cls.endDateUtc != null ? ' تا ${_date(cls.endDateUtc)}' : ''}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: cls.availableSeats > 0
                                  ? Colors.green.withValues(alpha: 0.1)
                                  : Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l.reg_seats(cls.capacity, cls.availableSeats),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: cls.availableSeats > 0 ? Colors.green.shade800 : Colors.red.shade800,
                              ),
                            ),
                          ),
                          Builder(builder: (context) {
                            final effectiveClassPrice = cls.priceRials > 0
                                ? cls.priceRials
                                : ((s.selectedCourse?.basePriceRials ?? 0) > 0
                                    ? s.selectedCourse!.basePriceRials
                                    : (ref.read(academicRepositoryProvider).getTuitionFeeByCourseId(s.selectedCourseId ?? '') * 10));
                            return Text(
                              _toman(l, effectiveClassPrice),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: theme.colorScheme.primary,
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        if (s.selectedClass?.isFull == true || s.status == RegistrationUiStatus.classFull)
          Card(
            color: Colors.amber.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.amber.shade400),
            ),
            child: CheckboxListTile(
              value: s.joinWaitlistIfFull,
              onChanged: (v) => _c.setJoinWaitlist(v ?? false),
              title: Text(l.reg_join_waitlist, style: TextStyle(color: Colors.amber.shade900, fontWeight: FontWeight.bold)),
              secondary: Icon(Icons.hourglass_top_rounded, color: Colors.amber.shade800),
            ),
          ),
      ],
    );
  }

  // ── Step 4: جزئیات و یادداشت (Details & Notes) ─────────────────────────────────────────────
  void _appendDetailToNotes(String label, String value, String currentNotes) {
    if (value.trim().isEmpty) return;
    final line = '$label: $value';
    if (!currentNotes.contains(label)) {
      _c.setNotes(currentNotes.isEmpty ? line : '$currentNotes\n$line');
    }
  }

  Widget _buildConfiguredSectionCard({
    required ThemeData theme,
    required String title,
    required IconData icon,
    required List<RegistrationFieldConfigModel> fields,
    required String notes,
    required void Function(String label, String value) onValueSaved,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final f in fields) ...[
              if (f.type == FormFieldType.checkbox)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${f.label}${f.isRequired ? ' *' : ''}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: notes.contains('${f.label}: بله'),
                  activeColor: theme.colorScheme.primary,
                  onChanged: (val) {
                    onValueSaved(f.label, val ? 'بله' : 'خیر');
                  },
                )
              else if (f.type == FormFieldType.dropdown && f.options != null && f.options!.isNotEmpty)
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: '${f.label}${f.isRequired ? ' *' : ''}',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  items: f.options!.map((opt) {
                    return DropdownMenuItem<String>(
                      value: opt,
                      child: Text(opt),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) onValueSaved(f.label, val);
                  },
                )
              else
                TextFormField(
                  keyboardType: f.type == FormFieldType.number ? TextInputType.number : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: '${f.label}${f.isRequired ? ' *' : ''}',
                    hintText: f.placeholder,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (val) {
                    onValueSaved(f.label, val);
                  },
                ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailsStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final formRepo = ref.read(formsRepositoryProvider);
    final configs = formRepo.getRegistrationFieldConfigs();

    final eduFields = configs.where((f) => f.isEnabled && f.sectionKey == 'educational').toList();
    final equipFields = configs.where((f) => f.isEnabled && f.sectionKey == 'equipment').toList();
    final medFields = configs.where((f) => f.isEnabled && f.sectionKey == 'medical').toList();
    final customFields = configs.where((f) => f.isEnabled && f.sectionKey == 'custom' && f.fieldId != 'custom.notes').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (s.selectedCourse?.requireApproval == true) ...[
          Card(
            color: Colors.blue.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.blue.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.verified_user_rounded, color: Colors.blue.shade700, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l.reg_approval_hint,
                      style: TextStyle(color: Colors.blue.shade900, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // بخش سوابق آموزشی و مدرسه (در صورت فعال بودن فیلدها)
        if (eduFields.isNotEmpty) ...[
          _buildConfiguredSectionCard(
            theme: theme,
            title: 'سوابق آموزشی و مدرسه',
            icon: Icons.school_outlined,
            fields: eduFields,
            notes: s.notes,
            onValueSaved: (label, val) => _appendDetailToNotes(label, val, s.notes),
          ),
          const SizedBox(height: 16),
        ],

        // بخش تجهیزات و ابزار کار (در صورت فعال بودن فیلدها)
        if (equipFields.isNotEmpty) ...[
          _buildConfiguredSectionCard(
            theme: theme,
            title: 'تجهیزات و ابزار کار هنرجو',
            icon: Icons.handyman_outlined,
            fields: equipFields,
            notes: s.notes,
            onValueSaved: (label, val) => _appendDetailToNotes(label, val, s.notes),
          ),
          const SizedBox(height: 16),
        ],

        // بخش پزشکی و سلامت (در صورت فعال بودن فیلدها)
        if (medFields.isNotEmpty) ...[
          _buildConfiguredSectionCard(
            theme: theme,
            title: 'اطلاعات پزشکی، سلامت و حساسیت‌ها',
            icon: Icons.medical_services_outlined,
            fields: medFields,
            notes: s.notes,
            onValueSaved: (label, val) => _appendDetailToNotes(label, val, s.notes),
          ),
          const SizedBox(height: 16),
        ],

        // بخش فیلدهای سفارشی آموزشگاه (در صورت تعریف فیلد)
        if (customFields.isNotEmpty) ...[
          _buildConfiguredSectionCard(
            theme: theme,
            title: 'اطلاعات اختصاصی آموزشگاه',
            icon: Icons.tune_rounded,
            fields: customFields,
            notes: s.notes,
            onValueSaved: (label, val) => _appendDetailToNotes(label, val, s.notes),
          ),
          const SizedBox(height: 16),
        ],

        // یادداشت و توضیحات
        if (configs.isFieldEnabled('custom.notes', defaultValue: true))
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.description_outlined, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${configs.fieldLabel('custom.notes', l.reg_notes)}${configs.isFieldRequired('custom.notes', defaultValue: false) ? ' *' : ''}',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'در صورت وجود توضیحات خاص یا شرایط ویژه، در این بخش یادداشت فرمایید:',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: s.notes,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: configs.fieldPlaceholder('custom.notes') ?? 'توضیحات مربوط به ثبت‌نام هنرجو...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: _c.setNotes,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Step 5: شهریه و تخفیف (Pricing & Quote) ────────────────────────────────────────────────
  Widget _pricingStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final academicRepo = ref.read(academicRepositoryProvider);
    final fallbackCourseRials = (s.selectedCourse?.basePriceRials ?? 0) > 0
        ? s.selectedCourse!.basePriceRials
        : (s.selectedCourseId != null ? (academicRepo.getTuitionFeeByCourseId(s.selectedCourseId!) * 10) : 0);
    final effectiveTuitionRials = (s.selectedClass?.priceRials ?? 0) > 0
        ? s.selectedClass!.priceRials
        : fallbackCourseRials;
    final isLoadingQuote = s.status == RegistrationUiStatus.loading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // کارت نمایش شهریه مصوب دوره و کلاس
        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.25)),
          ),
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.2),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.payments_rounded, color: theme.colorScheme.primary, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.selectedClass != null
                            ? '${s.selectedClass!.courseTitle} — ${s.selectedClass!.title}'
                            : (s.selectedCourse?.title ?? 'شهریه مصوب دوره'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s.selectedClass != null ? 'سطح: ${s.selectedClass!.levelTitle}' : 'شهریه پایه و مصوب',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Text(
                  _toman(l, effectiveTuitionRials),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (s.selectedCourse?.allowDiscount != false) ...[
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.discount_outlined, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('تخفیف و معرف', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _coupon,
                    decoration: InputDecoration(
                      labelText: l.reg_coupon_code,
                      prefixIcon: const Icon(Icons.confirmation_number_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: _c.setCoupon,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('reg-referral'),
                    controller: _referral,
                    decoration: InputDecoration(
                      labelText: l.reg_referral_code,
                      prefixIcon: const Icon(Icons.people_outline),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: _c.setReferral,
                  ),
                  if (s.mode == RegistrationMode.staff) ...[
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text(
                      'تخفیف دستی پرسنل (اختیاری)',
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _manualAmount,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: '${l.reg_manual_discount} (ریال)',
                        prefixIcon: const Icon(Icons.money_off_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onChanged: (v) => _c.setManualDiscount(
                        int.tryParse(JalaliUtils.toEnglishDigits(v.trim())),
                        _manualReason.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _manualReason,
                      decoration: InputDecoration(
                        labelText: l.reg_manual_discount_reason,
                        prefixIcon: const Icon(Icons.edit_note_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onChanged: (v) => _c.setManualDiscount(
                        int.tryParse(JalaliUtils.toEnglishDigits(_manualAmount.text.trim())),
                        v,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: isLoadingQuote ? null : _c.requestQuote,
            icon: isLoadingQuote
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.calculate_rounded),
            label: Text(
              isLoadingQuote ? 'در حال استعلام از سرور...' : l.reg_get_quote,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),

        if (s.quote != null) ...[
          const SizedBox(height: 16),
          _QuoteView(
            quote: s.quote!,
            toman: (r) => _toman(l, r),
            date: _date,
            fallbackBasePriceRials: effectiveTuitionRials,
          ),
        ] else ...[
          const SizedBox(height: 16),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt_long_rounded, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'پیش‌نمایش شهریه',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(child: Text(l.reg_base_price, style: const TextStyle(fontSize: 13))),
                      Text(
                        _toman(l, effectiveTuitionRials),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(child: Text(l.reg_final_amount, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                      Text(
                        _toman(l, effectiveTuitionRials),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── Step 6: شیوه پرداخت (Payment Plan) ─────────────────────────────────────────────────────
  Widget _planStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final allowInstallment = s.selectedCourse?.allowInstallment != false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'شیوه پرداخت شهریه:',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // Full Payment Card
        Card(
          elevation: s.paymentPlan == 'Full' ? 2 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: s.paymentPlan == 'Full'
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              width: s.paymentPlan == 'Full' ? 1.8 : 1,
            ),
          ),
          color: s.paymentPlan == 'Full'
              ? theme.colorScheme.primary.withValues(alpha: 0.04)
              : theme.colorScheme.surface,
          margin: const EdgeInsets.only(bottom: 10),
          child: RadioListTile<String>(
            value: 'Full',
            groupValue: s.paymentPlan,
            title: Text(l.reg_plan_full, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('تسویه کامل و یکجای کل مبلغ شهریه'),
            secondary: Icon(Icons.payment_rounded, color: theme.colorScheme.primary),
            onChanged: (v) => _c.setPaymentPlan(v!),
          ),
        ),

        // Installments Card
        if (allowInstallment) ...[
          Card(
            elevation: s.paymentPlan == 'Installments' ? 2 : 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: s.paymentPlan == 'Installments'
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: s.paymentPlan == 'Installments' ? 1.8 : 1,
              ),
            ),
            color: s.paymentPlan == 'Installments'
                ? theme.colorScheme.primary.withValues(alpha: 0.04)
                : theme.colorScheme.surface,
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                RadioListTile<String>(
                  value: 'Installments',
                  groupValue: s.paymentPlan,
                  title: Text(l.reg_plan_installments, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('پرداخت بخشی به عنوان پیش‌پرداخت و مابقی در اقساط ماهانه'),
                  secondary: Icon(Icons.calendar_month_rounded, color: theme.colorScheme.primary),
                  onChanged: (v) => _c.setPaymentPlan(v!),
                ),
                if (s.paymentPlan == 'Installments')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: DropdownButtonFormField<int>(
                      value: s.installmentCount,
                      decoration: InputDecoration(
                        labelText: l.reg_installment_count,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      items: [
                        for (var i = 2; i <= 12; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('${JalaliUtils.toPersianDigits('$i')} قسط'),
                          )
                      ],
                      onChanged: (v) => _c.setPaymentPlan('Installments', installments: v),
                    ),
                  ),
              ],
            ),
          ),
        ],

        // Pay Later Card (Staff Only)
        if (s.mode == RegistrationMode.staff)
          Card(
            elevation: s.paymentPlan == 'PayLater' ? 2 : 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: s.paymentPlan == 'PayLater'
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: s.paymentPlan == 'PayLater' ? 1.8 : 1,
              ),
            ),
            color: s.paymentPlan == 'PayLater'
                ? theme.colorScheme.primary.withValues(alpha: 0.04)
                : theme.colorScheme.surface,
            margin: const EdgeInsets.only(bottom: 10),
            child: RadioListTile<String>(
              value: 'PayLater',
              groupValue: s.paymentPlan,
              title: Text(l.reg_plan_pay_later, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('ثبت درخواست ثبت‌نام و تسویه حساب مالی در آینده'),
              secondary: const Icon(Icons.schedule_rounded, color: Colors.orange),
              onChanged: (v) => _c.setPaymentPlan(v!),
            ),
          ),
      ],
    );
  }

  // ── Step 7: بازبینی نهایی (Review & Submit) ────────────────────────────────────────────────
  Widget _reviewStep(AppLocalizations l, RegistrationWizardState s) {
    final theme = Theme.of(context);
    final cls = s.selectedClass;
    final academicRepo = ref.read(academicRepositoryProvider);
    final fallbackCourseRials = (s.selectedCourse?.basePriceRials ?? 0) > 0
        ? s.selectedCourse!.basePriceRials
        : (s.selectedCourseId != null ? (academicRepo.getTuitionFeeByCourseId(s.selectedCourseId!) * 10) : 0);
    final effectiveTuitionRials = (cls?.priceRials ?? 0) > 0
        ? cls!.priceRials
        : fallbackCourseRials;
    final studentName = s.mode == RegistrationMode.student
        ? l.reg_self_student
        : s.useNewStudent
            ? '${s.newFirstName} ${s.newLastName}'
            : (s.selectedStudent?.fullName ?? '—');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary: Student
        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                  child: Icon(Icons.person, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.reg_summary_student, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      Text(studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Summary: Course & Class
        if (cls != null)
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.school_outlined, color: theme.colorScheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('اطلاعات دوره و کلاس', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _reviewRow(l.reg_course, '${cls.courseTitle} — ${cls.levelTitle}'),
                  const SizedBox(height: 8),
                  _reviewRow(
                    l.reg_step_class,
                    '${cls.title} (${cls.branchName})${cls.teacherName != null ? '\n${l.reg_teacher(cls.teacherName!)}' : ''}',
                  ),
                  if (cls.schedule.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _reviewRow(
                      l.reg_summary_schedule,
                      cls.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، '),
                    ),
                  ],
                  if (effectiveTuitionRials > 0) ...[
                    const SizedBox(height: 8),
                    _reviewRow('شهریه مصوب دوره', _toman(l, effectiveTuitionRials)),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),

        // Summary: Financial Quote
        if (s.quote != null)
          _QuoteView(
            quote: s.quote!,
            toman: (r) => _toman(l, r),
            date: _date,
            fallbackBasePriceRials: effectiveTuitionRials,
          )
        else
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: TextButton.icon(
                  onPressed: _c.requestQuote,
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(l.reg_get_quote),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _reviewRow(String label, String value) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(label, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ),
      ],
    );
  }
}

class _QuoteView extends StatelessWidget {
  const _QuoteView({
    required this.quote,
    required this.toman,
    required this.date,
    this.fallbackBasePriceRials,
  });

  final RegistrationQuote quote;
  final String Function(int) toman;
  final String Function(String?) date;
  final int? fallbackBasePriceRials;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final effectiveBase = quote.basePriceRials > 0
        ? quote.basePriceRials
        : (fallbackBasePriceRials != null && fallbackBasePriceRials! > 0 ? fallbackBasePriceRials! : 0);
    final effectiveFinal = quote.finalAmountRials > 0
        ? quote.finalAmountRials
        : (effectiveBase > 0 ? (effectiveBase - quote.discountRials).clamp(0, 999999999999) : 0);

    Widget row(String label, int rials, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                    fontSize: bold ? 14 : 13,
                    color: color,
                  ),
                ),
              ),
              Text(
                toman(rials),
                style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                  fontSize: bold ? 15 : 13,
                  color: color ?? (bold ? theme.colorScheme.primary : null),
                ),
              ),
            ],
          ),
        );

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.receipt_long_rounded, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'صورت‌حساب و پیش‌نمایش شهریه',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l.reg_price_from_server,
                        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            row(l.reg_base_price, effectiveBase),
            if (quote.registrationFeeRials > 0) row(l.reg_registration_fee, quote.registrationFeeRials),
            if (quote.materialFeeRials > 0) row(l.reg_material_fee, quote.materialFeeRials),
            if (quote.discountRials > 0) row(l.reg_discount, quote.discountRials, color: Colors.green.shade700),
            const Divider(height: 20),
            row(l.reg_final_amount, effectiveFinal, bold: true),
            if (quote.installments.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('برنامه پرداخت اقساطی:', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    row(l.reg_due_now, quote.amountDueNowRials),
                    row(l.reg_remaining, quote.remainingAfterFirstPaymentRials),
                    const Divider(height: 12),
                    for (final i in quote.installments)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          l.reg_installment_line(i.number, toman(i.amountRials), date(i.dueDateUtc)),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultView extends ConsumerWidget {
  const _ResultView({required this.detail, required this.mode, required this.toman, required this.date});

  final RegistrationDetail detail;
  final RegistrationMode mode;
  final String Function(int) toman;
  final String Function(String?) date;

  String _status(AppLocalizations l) => switch (detail.status) {
        'PendingPayment' => l.reg_status_PendingPayment,
        'PendingApproval' => l.reg_status_PendingApproval,
        'Waitlisted' => l.reg_status_Waitlisted,
        'Approved' => l.reg_status_Approved,
        'Cancelled' => l.reg_status_Cancelled,
        'Rejected' => l.reg_status_Rejected,
        _ => l.reg_status_Draft,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: detail.isApproved ? Colors.green.shade50 : Colors.orange.shade50,
                  child: Icon(
                    detail.isApproved ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                    size: 48,
                    color: detail.isApproved ? Colors.green : Colors.orange,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l.reg_success_title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  l.reg_number(detail.registrationNumber),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Chip(
                  label: Text(_status(l), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  backgroundColor: detail.isApproved ? Colors.green.shade100 : Colors.orange.shade100,
                  side: BorderSide.none,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(detail.studentName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${detail.courseTitle} — ${detail.classTitle}\n${detail.branchName}'),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.reg_final_amount),
                  trailing: Text(
                    toman(detail.finalAmountRials),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: theme.colorScheme.primary),
                  ),
                ),
                if (detail.invoiceNumber != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.reg_invoice_number(detail.invoiceNumber!)),
                    trailing: Text(toman(detail.invoiceRemainingRials), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                for (final i in detail.installments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(l.reg_installment_line(i.number, toman(i.amountRials), date(i.dueDateUtc))),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (detail.isPendingPayment)
          Card(
            color: Colors.amber.shade50,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.amber.shade300)),
            child: ListTile(
              leading: Icon(Icons.payments, color: Colors.amber.shade800),
              title: Text(l.reg_payment_pending_hint, style: TextStyle(color: Colors.amber.shade900)),
            ),
          ),
        if (detail.isWaitlisted)
          Card(
            color: Colors.blue.shade50,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.blue.shade300)),
            child: ListTile(
              leading: Icon(Icons.schedule, color: Colors.blue.shade800),
              title: Text(l.reg_waitlist_hint, style: TextStyle(color: Colors.blue.shade900)),
            ),
          ),
        if (detail.status == 'PendingApproval')
          Card(
            color: Colors.purple.shade50,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.purple.shade300)),
            child: ListTile(
              leading: Icon(Icons.verified_user, color: Colors.purple.shade800),
              title: Text(l.reg_approval_hint, style: TextStyle(color: Colors.purple.shade900)),
            ),
          ),

        if (mode == RegistrationMode.staff && detail.familyLogins.isNotEmpty) ...[
          const SizedBox(height: 8),
          FamilyLoginsCard(logins: detail.familyLogins),
        ],

        const SizedBox(height: 16),
        if (detail.isPendingPayment && detail.invoiceId != null && mode != RegistrationMode.staff && detail.contractStatus != 'PendingSignature')
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FilledButton.icon(
              key: const Key('reg-result-pay'),
              onPressed: () => OnlineCheckoutSheet.show(
                context,
                invoiceId: detail.invoiceId!,
                onFinished: () => ref.read(registrationWizardControllerProvider.notifier).refreshResult(),
              ).then((_) => ref.read(registrationWizardControllerProvider.notifier).refreshResult()),
              icon: const Icon(Icons.payment),
              label: Text(l.reg_action_pay),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        OutlinedButton.icon(
          key: const Key('reg-result-details'),
          onPressed: () => RegistrationDetailScreen.open(context, detail.id),
          icon: const Icon(Icons.receipt_long),
          label: Text(l.reg_open_details),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.tonal(
          onPressed: () => ref.invalidate(registrationWizardControllerProvider),
          child: Text(l.reg_new_registration),
        ),
      ],
    );
  }
}

/// What reception tells the family: which app username each of them signs in with, and the initial password
/// (shown only right after the account was created; the app asks them to change it at first sign-in).
class FamilyLoginsCard extends StatelessWidget {
  const FamilyLoginsCard({super.key, required this.logins});

  final List<FamilyLogin> logins;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const Key('reg-family-logins'),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.key_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(l.reg_family_logins_title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold))),
              ],
            ),
            const Divider(height: 16),
            for (final login in logins)
              Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                    child: Icon(login.isGuardian ? Icons.family_restroom : Icons.school, color: theme.colorScheme.primary),
                  ),
                  title: Text(
                    '${login.isGuardian ? l.reg_family_login_guardian : l.reg_family_login_student} — ${login.fullName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      SelectableText(l.reg_family_login_username(JalaliUtils.toPersianDigits(login.username))),
                      if (login.initialPassword != null)
                        SelectableText(
                          l.reg_family_login_password(JalaliUtils.toPersianDigits(login.initialPassword!)),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        )
                      else
                        Text(l.reg_family_login_existing),
                    ],
                  ),
                ),
              ),
            Text(l.reg_family_login_change_hint, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error, required this.status, this.onRetry});

  final AppError error;
  final RegistrationUiStatus status;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final icon = switch (status) {
      RegistrationUiStatus.forbidden => Icons.lock,
      RegistrationUiStatus.notFound => Icons.search_off,
      RegistrationUiStatus.classFull => Icons.event_busy,
      RegistrationUiStatus.validationError => Icons.edit_note,
      _ => Icons.error_outline,
    };
    return MaterialBanner(
      leading: Icon(icon),
      content: Text(registrationErrorText(l, error)),
      actions: [
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: Text(l.reg_retry))
        else
          const SizedBox.shrink(),
      ],
    );
  }
}

/// Server business error → localized text. Unknown codes fall back to the server's own message (never a generic
/// "something went wrong" when the server said something useful).
String registrationErrorText(AppLocalizations l, AppError e) {
  final code = e.code;
  return switch (code) {
    'auth.forbidden' || 'registration.forbidden' => l.reg_err_forbidden,
    'http.not_found' || 'registration.student_not_found' || 'registration.class_not_found' || 'registration.not_found' => l.reg_err_not_found,
    'registration.class_full' => l.reg_err_class_full,
    'registration.period_closed' => l.reg_err_period_closed,
    'registration.age_not_eligible' => l.reg_err_age,
    'registration.birth_date_required' => l.reg_err_birth_date_required,
    'registration.placement_required' => l.reg_err_placement_required,
    'registration.placement_level_mismatch' => l.reg_err_placement_mismatch,
    'registration.prerequisite_missing' => l.reg_err_prerequisite,
    'registration.already_enrolled' => l.reg_err_already_enrolled,
    'registration.already_submitted' => l.reg_err_already_submitted,
    'registration.idempotency_key_conflict' => l.reg_err_idempotency,
    'registration.guardian_required' => l.reg_err_guardian_required,
    'registration.course_inactive' || 'registration.offering_inactive' || 'registration.class_inactive' || 'registration.branch_inactive' => l.reg_err_inactive,
    'registration.online_not_allowed' => l.reg_err_online_not_allowed,
    'registration.discount_not_allowed' || 'registration.coupon_invalid' || 'registration.manual_discount_forbidden' || 'registration.discount_exceeds_total' || 'registration.single_discount_only' => l.reg_err_discount,
    'registration.discount_reason_required' => l.reg_err_discount_reason,
    'registration.installments_not_allowed' || 'registration.installment_count_invalid' => l.reg_err_installments,
    'registration.pay_later_forbidden' => l.reg_err_pay_later,
    'registration.student_choice_required' || 'registration.student_name_required' => l.reg_err_student_required,
    'registration.class_required' => l.reg_err_class_required,
    'registration.student_exists' || 'registration.possible_duplicate_student' => l.reg_err_student_exists,
    'registration.cancel_has_payment' => l.reg_err_cancel_has_payment,
    'registration.referral_invalid' => l.reg_err_referral_invalid,
    'registration.referral_already_used' => l.reg_err_referral_used,
    'registration.referral_self' => l.reg_err_referral_self,
    'registration.referral_not_new_student' => l.reg_err_referral_not_new,
    'registration.not_editable' || 'registration.legacy_edit_retired' => l.reg_err_not_editable,
    'contract.signature_required' => l.reg_err_contract_required,
    'registration.unauthorized_payer' => l.reg_err_unauthorized_payer,
    'registration.waitlist_offer_expired' => l.reg_err_waitlist_expired,
    'registration.invalid_transition' || 'contract.not_signable' => l.reg_err_invalid_transition,
    'payment.already_paid_or_not_payable' || 'payment.already_processed' => l.pay_already_paid,
    'payment.failed' => l.pay_failed,
    _ => e.message.isNotEmpty && e.message != code ? e.message : l.reg_err_not_eligible,
  };
}
