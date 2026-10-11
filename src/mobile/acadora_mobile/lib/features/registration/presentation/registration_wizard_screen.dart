import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../../core/jalali_utils.dart';
import '../../../core/result.dart';
import '../../../l10n/app_localizations.dart';
import '../application/registration_wizard_controller.dart';
import '../data/registration_repository.dart';
import '../../academic/data/academic_repository.dart';
import 'online_checkout_sheet.dart';
import 'registration_detail_screen.dart';

/// Phase 3 — the registration wizard for reception/admin, students and guardians (same server rules for all).
/// Logical steps: Student → Course/Offering → Class → Details → Price/Discount → Payment plan → Review.
/// Every amount on screen comes from the server quote/registration; business rules are never evaluated here.
class RegistrationWizardScreen extends ConsumerStatefulWidget {
  const RegistrationWizardScreen({super.key, this.mode = RegistrationMode.staff});

  final RegistrationMode mode;

  @override
  ConsumerState<RegistrationWizardScreen> createState() => _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState extends ConsumerState<RegistrationWizardScreen> {
  final _search = TextEditingController();
  final _coupon = TextEditingController();
  final _referral = TextEditingController();
  final _manualAmount = TextEditingController();
  final _manualReason = TextEditingController();
  final _studentFormKey = GlobalKey<FormState>();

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  bool _validateCurrentStep(BuildContext context, RegistrationWizardState s) {
    final l10n = AppLocalizations.of(context);
    if (s.step == RegistrationStep.student) {
      if (s.mode == RegistrationMode.staff) {
        if (s.useNewStudent) {
          if (_studentFormKey.currentState?.validate() == false) {
            _showWarningSnackBar(context, 'لطفاً خطاهای فرم ثبت‌نام هنرجو را اصلاح فرمایید.');
            return false;
          }

          if (s.newFirstName.trim().isEmpty) {
            _showWarningSnackBar(context, 'لطفاً نام هنرجو را وارد نمایید.');
            return false;
          }

          if (s.newLastName.trim().isEmpty) {
            _showWarningSnackBar(context, 'لطفاً نام خانوادگی هنرجو را وارد نمایید.');
            return false;
          }

          // اعتبارسنجی کد ملی هنرجو
          final nationalCode = s.newNationalCode.trim();
          if (nationalCode.isNotEmpty) {
            final nationalCodeError = JalaliUtils.validateIranianNationalCode(nationalCode, isRequired: false);
            if (nationalCodeError != null) {
              _showWarningSnackBar(context, 'کد ملی هنرجو: $nationalCodeError');
              return false;
            }
          }

          // اعتبارسنجی شماره همراه هنرجو
          final mobile = s.newMobile.trim();
          if (mobile.isNotEmpty) {
            final mobileError = JalaliUtils.validateIranianMobile(mobile, isRequired: false);
            if (mobileError != null) {
              _showWarningSnackBar(context, 'شماره همراه هنرجو: $mobileError');
              return false;
            }
          }

          // اعتبارسنجی شماره همراه ولی
          final guardianMobile = s.guardianMobile.trim();
          if (guardianMobile.isNotEmpty) {
            final guardianMobileError = JalaliUtils.validateIranianMobile(guardianMobile, isRequired: false);
            if (guardianMobileError != null) {
              _showWarningSnackBar(context, 'شماره همراه ولی/سرپرست: $guardianMobileError');
              return false;
            }
          }

          final guardianNationalCode = s.guardianNationalCode.trim();
          if (guardianNationalCode.isNotEmpty) {
            final error = JalaliUtils.validateIranianNationalCode(guardianNationalCode, isRequired: false);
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
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(registrationWizardControllerProvider.notifier).start(widget.mode));
  }

  @override
  void dispose() {
    _search.dispose();
    _coupon.dispose();
    _referral.dispose();
    _manualAmount.dispose();
    _manualReason.dispose();
    super.dispose();
  }

  RegistrationWizardController get _c => ref.read(registrationWizardControllerProvider.notifier);

  String _toman(AppLocalizations l, int rials) => l.reg_amount_toman(JalaliUtils.formatNumber(rials ~/ 10));

  String _date(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    return d == null ? '' : JalaliUtils.formatJalali(d.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(registrationWizardControllerProvider);

    if (s.status == RegistrationUiStatus.success && s.result != null) {
      return Scaffold(appBar: AppBar(title: Text(l.reg_title)), body: _ResultView(detail: s.result!, mode: s.mode, toman: (r) => _toman(l, r), date: _date));
    }

    final steps = RegistrationStep.values;
    return Scaffold(
      appBar: AppBar(title: Text(l.reg_title)),
      body: Column(
        children: [
          if (s.status == RegistrationUiStatus.loading || s.status == RegistrationUiStatus.submitting) const LinearProgressIndicator(),
          if (s.error != null) _ErrorBanner(error: s.error!, status: s.status, onRetry: s.status == RegistrationUiStatus.businessError ? null : () => _c.goTo(s.step)),
          Expanded(
            child: Stepper(
              currentStep: s.step.index,
              onStepTapped: (i) {
                if (i > s.step.index) {
                  if (!_validateCurrentStep(context, s)) return;
                }
                _c.goTo(steps[i]);
              },
              onStepContinue: () async {
                if (s.step == RegistrationStep.review) {
                  await _c.submit();
                  return;
                }

                if (!_validateCurrentStep(context, s)) {
                  return;
                }

                final next = steps[s.step.index + 1];
                if (next == RegistrationStep.pricing || next == RegistrationStep.review) await _c.requestQuote();
                _c.goTo(next);
              },
              onStepCancel: s.step.index == 0 ? null : () => _c.goTo(steps[s.step.index - 1]),
              controlsBuilder: (context, details) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(children: [
                  FilledButton(
                    key: const Key('reg-wizard-continue'),
                    onPressed: s.status == RegistrationUiStatus.submitting ? null : details.onStepContinue,
                    child: Text(s.step == RegistrationStep.review ? l.reg_submit : l.reg_next),
                  ),
                  const SizedBox(width: 8),
                  if (details.onStepCancel != null) TextButton(onPressed: details.onStepCancel, child: Text(l.reg_back)),
                ]),
              ),
              steps: [
                Step(title: Text(l.reg_step_student), isActive: s.step.index >= 0, content: _studentStep(l, s)),
                Step(title: Text(l.reg_step_course), isActive: s.step.index >= 1, content: _courseStep(l, s)),
                Step(title: Text(l.reg_step_class), isActive: s.step.index >= 2, content: _classStep(l, s)),
                Step(title: Text(l.reg_step_details), isActive: s.step.index >= 3, content: _detailsStep(l, s)),
                Step(title: Text(l.reg_step_pricing), isActive: s.step.index >= 4, content: _pricingStep(l, s)),
                Step(title: Text(l.reg_step_plan), isActive: s.step.index >= 5, content: _planStep(l, s)),
                Step(title: Text(l.reg_step_review), isActive: s.step.index >= 6, content: _reviewStep(l, s)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 1 ──────────────────────────────────────────────────────────────────────────────────
  Widget _studentStep(AppLocalizations l, RegistrationWizardState s) {
    if (s.mode == RegistrationMode.student) return ListTile(leading: const Icon(Icons.person), title: Text(l.reg_self_student));
    if (s.mode == RegistrationMode.guardian) {
      if (s.studentResults.isEmpty) return Text(s.status == RegistrationUiStatus.loading ? l.reg_loading : l.reg_empty);
      return Column(children: [
        Align(alignment: AlignmentDirectional.centerStart, child: Text(l.reg_select_child)),
        for (final child in s.studentResults)
          RadioListTile<String>(
            value: child.personId,
            groupValue: s.selectedStudent?.personId,
            title: Text(child.fullName),
            onChanged: (_) => _c.selectStudent(child),
          ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, label: Text(l.reg_existing_student), icon: const Icon(Icons.search)),
          ButtonSegment(value: true, label: Text(l.reg_new_student), icon: const Icon(Icons.person_add)),
        ],
        selected: {s.useNewStudent},
        onSelectionChanged: (v) => _c.useNewStudent(v.first),
      ),
      const SizedBox(height: 12),
      if (!s.useNewStudent) ...[
        TextField(
          controller: _search,
          decoration: InputDecoration(labelText: l.reg_search_student_hint, prefixIcon: const Icon(Icons.search)),
          onSubmitted: _c.searchStudents,
        ),
        if (s.status == RegistrationUiStatus.empty) Padding(padding: const EdgeInsets.all(8), child: Text(l.reg_empty)),
        for (final st in s.studentResults)
          RadioListTile<String>(
            value: st.personId,
            groupValue: s.selectedStudent?.personId,
            title: Text(st.fullName),
            subtitle: Text([if (st.nationalCodeLast4 != null) '••••${st.nationalCodeLast4}', if (st.mobileLast4 != null) '•••${st.mobileLast4}'].join('  ')),
            onChanged: (_) => _c.selectStudent(st),
          ),
      ] else ...[
        Form(
          key: _studentFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: s.newFirstName,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: InputDecoration(
                  labelText: '${l.reg_first_name} *',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'لطفاً نام هنرجو را وارد نمایید' : null,
                onChanged: (v) => _c.updateNewStudent(firstName: v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.newLastName,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: InputDecoration(
                  labelText: '${l.reg_last_name} *',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'لطفاً نام خانوادگی هنرجو را وارد نمایید' : null,
                onChanged: (v) => _c.updateNewStudent(lastName: v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.newMobile,
                keyboardType: TextInputType.phone,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 11),
                ],
                decoration: InputDecoration(
                  labelText: l.reg_mobile_optional,
                  hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                  prefixIcon: const Icon(Icons.phone_android),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  return JalaliUtils.validateIranianMobile(v, isRequired: false);
                },
                onChanged: (v) => _c.updateNewStudent(mobile: v),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.reg_birth_date_optional),
                subtitle: Text(s.newBirthDateUtc == null ? '—' : JalaliUtils.formatJalali(s.newBirthDateUtc!)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final picked = await JalaliUtils.showJalaliDatePicker(context, minYear: 1320, maxYear: Jalali.now().year);
                  if (picked == null) return;
                  final parts = JalaliUtils.toEnglishDigits(picked).split('/').map(int.tryParse).toList();
                  if (parts.length == 3 && parts.every((p) => p != null)) {
                    final g = Jalali(parts[0]!, parts[1]!, parts[2]!).toDateTime();
                    _c.updateNewStudent(birthDateUtc: DateTime.utc(g.year, g.month, g.day));
                  }
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.newNationalCode,
                keyboardType: TextInputType.number,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 10),
                ],
                decoration: InputDecoration(
                  labelText: l.reg_national_code_optional,
                  hintText: 'کد ۱۰ رقمی کارت ملی',
                  prefixIcon: const Icon(Icons.credit_card),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  return JalaliUtils.validateIranianNationalCode(v, isRequired: false);
                },
                onChanged: (v) => _c.updateNewStudent(nationalCode: v),
              ),
              const SizedBox(height: 16),
              Text(l.reg_guardian_section, style: Theme.of(context).textTheme.titleSmall),
              Text(l.reg_guardian_hint, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.guardianFirstName,
                decoration: InputDecoration(
                  labelText: l.reg_first_name,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                onChanged: (v) => _c.updateGuardian(firstName: v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.guardianLastName,
                decoration: InputDecoration(
                  labelText: l.reg_last_name,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                onChanged: (v) => _c.updateGuardian(lastName: v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.guardianMobile,
                keyboardType: TextInputType.phone,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 11),
                ],
                decoration: InputDecoration(
                  labelText: l.reg_guardian_mobile,
                  hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                  prefixIcon: const Icon(Icons.phone_android),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  return JalaliUtils.validateIranianMobile(v, isRequired: false);
                },
                onChanged: (v) => _c.updateGuardian(mobile: v),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('reg-guardian-national-code'),
                initialValue: s.guardianNationalCode,
                keyboardType: TextInputType.number,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                inputFormatters: [
                  const IranDigitsOnlyFormatter(maxLength: 10),
                ],
                decoration: InputDecoration(
                  labelText: l.reg_guardian_national_code_optional,
                  prefixIcon: const Icon(Icons.credit_card),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  return JalaliUtils.validateIranianNationalCode(v, isRequired: false);
                },
                onChanged: (v) => _c.updateGuardian(nationalCode: v),
              ),
              const SizedBox(height: 8),
              Text(l.reg_family_login_hint, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    ]);
  }

  // ── Step 2 ──────────────────────────────────────────────────────────────────────────────────
  Widget _courseStep(AppLocalizations l, RegistrationWizardState s) {
    final course = s.selectedCourse;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DropdownButtonFormField<String?>(
        value: s.selectedBranchId ?? (s.branches.length == 1 ? s.branches.first.id : null),
        decoration: InputDecoration(labelText: l.reg_branch),
        items: [
          if (s.branches.length > 1)
            DropdownMenuItem<String?>(value: null, child: Text(l.reg_all_branches)),
          for (final b in s.branches) DropdownMenuItem<String?>(value: b.id, child: Text(b.name)),
        ],
        onChanged: _c.selectBranch,
      ),
      if (s.courses.isEmpty && s.status != RegistrationUiStatus.loading)
        Padding(padding: const EdgeInsets.all(8), child: TextButton(onPressed: () => _c.selectBranch(s.selectedBranchId), child: Text(l.reg_retry))),
      for (final c in s.courses)
        Builder(builder: (context) {
          final academicRepo = ref.read(academicRepositoryProvider);
          final tInfo = academicRepo.getTeachersFormattedForCourse(c.id);
          final sInfo = academicRepo.getScheduleFormattedForCourse(c.id);
          final detailsList = [
            if (c.departmentName != null && c.departmentName!.isNotEmpty) c.departmentName!,
            if (tInfo.isNotEmpty) 'استاد: $tInfo',
            if (sInfo.isNotEmpty) 'ساعت: $sInfo',
          ];
          return RadioListTile<String>(
            value: c.id,
            groupValue: s.selectedCourseId,
            title: Text(c.title),
            subtitle: detailsList.isEmpty ? null : Text(detailsList.join(' • ')),
            onChanged: (_) => _c.selectCourse(c.id),
          );
        }),
      if (course != null && course.levels.length > 1)
        DropdownButtonFormField<String?>(
          value: s.selectedLevelId,
          decoration: InputDecoration(labelText: l.reg_level),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(l.reg_any)),
            for (final lv in course.levels) DropdownMenuItem<String?>(value: lv.id, child: Text(lv.name)),
          ],
          onChanged: (v) => _c.selectCourse(course.id, levelId: v, offeringId: s.selectedOfferingId),
        ),
      if (course != null && course.offerings.isNotEmpty)
        DropdownButtonFormField<String?>(
          value: s.selectedOfferingId,
          decoration: InputDecoration(labelText: l.reg_offering),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(l.reg_any)),
            for (final o in course.offerings)
              DropdownMenuItem<String?>(value: o.id, child: Text('${_date(o.startDateUtc)} — ${_toman(l, o.totalPriceRials)}')),
          ],
          onChanged: (v) => _c.selectCourse(course.id, levelId: s.selectedLevelId, offeringId: v),
        ),
    ]);
  }

  // ── Step 3 ──────────────────────────────────────────────────────────────────────────────────
  Widget _classStep(AppLocalizations l, RegistrationWizardState s) {
    if (s.selectedCourseId == null) return Text(l.reg_err_class_required);
    if (s.classes.isEmpty) return Text(s.status == RegistrationUiStatus.loading ? l.reg_loading : l.reg_empty);
    return Column(children: [
      for (final cls in s.classes)
        Card(
          child: RadioListTile<String>(
            value: cls.id,
            groupValue: s.selectedClassId,
            onChanged: (_) => _c.selectClass(cls.id),
            title: Text('${cls.title} — ${cls.levelTitle}'),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cls.branchName),
              if (cls.teacherName != null) Text(l.reg_teacher(cls.teacherName!)),
              if (cls.roomName != null) Text(l.reg_room(cls.roomName!)),
              if (cls.schedule.isNotEmpty)
                Text(cls.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، ')),
              Text('${_date(cls.startDateUtc)}${cls.endDateUtc != null ? ' – ${_date(cls.endDateUtc)}' : ''}'),
              Text(l.reg_seats(cls.capacity, cls.availableSeats)),
              Text(_toman(l, cls.priceRials), style: const TextStyle(fontWeight: FontWeight.bold)),
              if (cls.isFull) Chip(label: Text(l.reg_class_full)),
            ]),
          ),
        ),
      if (s.selectedClass?.isFull == true || s.status == RegistrationUiStatus.classFull)
        CheckboxListTile(value: s.joinWaitlistIfFull, onChanged: (v) => _c.setJoinWaitlist(v ?? false), title: Text(l.reg_join_waitlist)),
    ]);
  }

  // ── Step 4 ──────────────────────────────────────────────────────────────────────────────────
  Widget _detailsStep(AppLocalizations l, RegistrationWizardState s) => Column(children: [
        if (s.selectedCourse?.requireApproval == true) ListTile(leading: const Icon(Icons.verified_user), title: Text(l.reg_approval_hint)),
        TextFormField(initialValue: s.notes, maxLines: 2, decoration: InputDecoration(labelText: l.reg_notes), onChanged: _c.setNotes),
      ]);

  // ── Step 5 ──────────────────────────────────────────────────────────────────────────────────
  Widget _pricingStep(AppLocalizations l, RegistrationWizardState s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (s.selectedCourse?.allowDiscount != false) ...[
          TextField(controller: _coupon, decoration: InputDecoration(labelText: l.reg_coupon_code), onChanged: _c.setCoupon),
          TextField(key: const Key('reg-referral'), controller: _referral, decoration: InputDecoration(labelText: l.reg_referral_code), onChanged: _c.setReferral),
          if (s.mode == RegistrationMode.staff) ...[
            TextField(
              controller: _manualAmount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l.reg_manual_discount),
              onChanged: (v) => _c.setManualDiscount(int.tryParse(JalaliUtils.toEnglishDigits(v.trim())), _manualReason.text),
            ),
            TextField(
              controller: _manualReason,
              decoration: InputDecoration(labelText: l.reg_manual_discount_reason),
              onChanged: (v) => _c.setManualDiscount(int.tryParse(JalaliUtils.toEnglishDigits(_manualAmount.text.trim())), v),
            ),
          ],
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _c.requestQuote, icon: const Icon(Icons.calculate), label: Text(l.reg_get_quote)),
        if (s.quote != null) _QuoteView(quote: s.quote!, toman: (r) => _toman(l, r), date: _date),
      ]);

  // ── Step 6 ──────────────────────────────────────────────────────────────────────────────────
  Widget _planStep(AppLocalizations l, RegistrationWizardState s) {
    final allowInstallment = s.selectedCourse?.allowInstallment != false;
    return Column(children: [
      RadioListTile<String>(value: 'Full', groupValue: s.paymentPlan, title: Text(l.reg_plan_full), onChanged: (v) => _c.setPaymentPlan(v!)),
      if (allowInstallment)
        RadioListTile<String>(value: 'Installments', groupValue: s.paymentPlan, title: Text(l.reg_plan_installments), onChanged: (v) => _c.setPaymentPlan(v!)),
      if (s.paymentPlan == 'Installments')
        DropdownButtonFormField<int>(
          value: s.installmentCount,
          decoration: InputDecoration(labelText: l.reg_installment_count),
          items: [for (var i = 2; i <= 12; i++) DropdownMenuItem(value: i, child: Text(JalaliUtils.toPersianDigits('$i')))],
          onChanged: (v) => _c.setPaymentPlan('Installments', installments: v),
        ),
      if (s.mode == RegistrationMode.staff)
        RadioListTile<String>(value: 'PayLater', groupValue: s.paymentPlan, title: Text(l.reg_plan_pay_later), onChanged: (v) => _c.setPaymentPlan(v!)),
    ]);
  }

  // ── Step 7 ──────────────────────────────────────────────────────────────────────────────────
  Widget _reviewStep(AppLocalizations l, RegistrationWizardState s) {
    final cls = s.selectedClass;
    final studentName = s.mode == RegistrationMode.student
        ? l.reg_self_student
        : s.useNewStudent ? '${s.newFirstName} ${s.newLastName}' : (s.selectedStudent?.fullName ?? '—');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(title: Text(l.reg_summary_student), subtitle: Text(studentName)),
      if (cls != null) ...[
        ListTile(title: Text(l.reg_course), subtitle: Text('${cls.courseTitle} — ${cls.levelTitle}')),
        ListTile(title: Text(l.reg_step_class), subtitle: Text('${cls.title} — ${cls.branchName}${cls.teacherName != null ? '\n${l.reg_teacher(cls.teacherName!)}' : ''}')),
        if (cls.schedule.isNotEmpty)
          ListTile(
            title: Text(l.reg_summary_schedule),
            subtitle: Text(cls.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، ')),
          ),
      ],
      if (s.quote != null) _QuoteView(quote: s.quote!, toman: (r) => _toman(l, r), date: _date) else Text(l.reg_get_quote),
    ]);
  }
}

class _QuoteView extends StatelessWidget {
  const _QuoteView({required this.quote, required this.toman, required this.date});

  final RegistrationQuote quote;
  final String Function(int) toman;
  final String Function(String?) date;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget row(String label, int rials, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(label)),
            Text(toman(rials), style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.reg_price_from_server, style: Theme.of(context).textTheme.bodySmall),
          row(l.reg_base_price, quote.basePriceRials),
          if (quote.registrationFeeRials > 0) row(l.reg_registration_fee, quote.registrationFeeRials),
          if (quote.materialFeeRials > 0) row(l.reg_material_fee, quote.materialFeeRials),
          if (quote.discountRials > 0) row(l.reg_discount, quote.discountRials),
          const Divider(),
          row(l.reg_final_amount, quote.finalAmountRials, bold: true),
          if (quote.installments.isNotEmpty) ...[
            row(l.reg_due_now, quote.amountDueNowRials),
            row(l.reg_remaining, quote.remainingAfterFirstPaymentRials),
            for (final i in quote.installments) Text(l.reg_installment_line(i.number, toman(i.amountRials), date(i.dueDateUtc))),
          ],
        ]),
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
    return ListView(padding: const EdgeInsets.all(16), children: [
      Icon(detail.isApproved ? Icons.check_circle : Icons.hourglass_top, size: 56, color: detail.isApproved ? Colors.green : Colors.orange),
      Text(l.reg_success_title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
      Text(l.reg_number(detail.registrationNumber), textAlign: TextAlign.center),
      Chip(label: Text(_status(l))),
      ListTile(title: Text(detail.studentName), subtitle: Text('${detail.courseTitle} — ${detail.classTitle}\n${detail.branchName}')),
      ListTile(title: Text(l.reg_final_amount), trailing: Text(toman(detail.finalAmountRials))),
      if (detail.invoiceNumber != null) ListTile(title: Text(l.reg_invoice_number(detail.invoiceNumber!)), trailing: Text(toman(detail.invoiceRemainingRials))),
      for (final i in detail.installments) Text(l.reg_installment_line(i.number, toman(i.amountRials), date(i.dueDateUtc))),
      if (detail.isPendingPayment) Card(child: ListTile(leading: const Icon(Icons.payments), title: Text(l.reg_payment_pending_hint))),
      if (detail.isWaitlisted) Card(child: ListTile(leading: const Icon(Icons.schedule), title: Text(l.reg_waitlist_hint))),
      if (detail.status == 'PendingApproval') Card(child: ListTile(leading: const Icon(Icons.verified_user), title: Text(l.reg_approval_hint))),
      if (mode == RegistrationMode.staff && detail.familyLogins.isNotEmpty) FamilyLoginsCard(logins: detail.familyLogins),
      const SizedBox(height: 12),
      // Phase 4 (P1): the family can pay online right away (amount, gateway and result are the server's). A contract
      // that still needs a signature is handled on the detail screen (the server refuses payment before signing).
      if (detail.isPendingPayment && detail.invoiceId != null && mode != RegistrationMode.staff && detail.contractStatus != 'PendingSignature')
        FilledButton.icon(
          key: const Key('reg-result-pay'),
          onPressed: () => OnlineCheckoutSheet.show(context, invoiceId: detail.invoiceId!, onFinished: () => ref.read(registrationWizardControllerProvider.notifier).refreshResult())
              .then((_) => ref.read(registrationWizardControllerProvider.notifier).refreshResult()),
          icon: const Icon(Icons.payment),
          label: Text(l.reg_action_pay),
        ),
      OutlinedButton.icon(
        key: const Key('reg-result-details'),
        onPressed: () => RegistrationDetailScreen.open(context, detail.id),
        icon: const Icon(Icons.receipt_long),
        label: Text(l.reg_open_details),
      ),
      const SizedBox(height: 8),
      FilledButton(onPressed: () => ref.invalidate(registrationWizardControllerProvider), child: Text(l.reg_new_registration)),
    ]);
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
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.key),
            const SizedBox(width: 8),
            Expanded(child: Text(l.reg_family_logins_title, style: theme.textTheme.titleSmall)),
          ]),
          const SizedBox(height: 8),
          for (final login in logins)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(login.isGuardian ? Icons.family_restroom : Icons.school),
              title: Text('${login.isGuardian ? l.reg_family_login_guardian : l.reg_family_login_student} — ${login.fullName}'),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SelectableText(l.reg_family_login_username(JalaliUtils.toPersianDigits(login.username))),
                if (login.initialPassword != null)
                  SelectableText(l.reg_family_login_password(JalaliUtils.toPersianDigits(login.initialPassword!)))
                else
                  Text(l.reg_family_login_existing),
              ]),
            ),
          Text(l.reg_family_login_change_hint, style: theme.textTheme.bodySmall),
        ]),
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
      actions: [if (onRetry != null) TextButton(onPressed: onRetry, child: Text(l.reg_retry)) else const SizedBox.shrink()],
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
