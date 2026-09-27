import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/forms/data/forms_repository.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  // AcademicRepository.notifyListeners consults WidgetsBinding.instance.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Registration Form Configurator & Weekly Schedule Tests', () {
    late FormsRepository formsRepo;
    late AcademicRepository academicRepo;

    setUp(() {
      formsRepo = FormsRepository(ApiClient());
      academicRepo = AcademicRepository.instance;
    });

    test(
        'Loads initial registration field configurations with standard and custom fields',
        () {
      final fields = formsRepo.getRegistrationFieldConfigs();
      expect(fields.isNotEmpty, isTrue);

      final firstNameField =
          fields.firstWhere((f) => f.fieldId == 'student.first_name');
      expect(firstNameField.isStandard, isTrue);
      expect(firstNameField.isRequired, isTrue);
      expect(firstNameField.isEnabled, isTrue);

      final nationalIdField =
          fields.firstWhere((f) => f.fieldId == 'student.national_id');
      expect(nationalIdField.isRequired, isFalse);
    });

    test('Allows toggling required and enabled states of registration fields',
        () async {
      final res = await formsRepo.updateRegistrationFieldConfig(
        fieldId: 'student.national_id',
        isEnabled: true,
        isRequired: true,
      );

      expect(res.isSuccess, isTrue);
      final fields = formsRepo.getRegistrationFieldConfigs();
      final nationalIdField =
          fields.firstWhere((f) => f.fieldId == 'student.national_id');
      expect(nationalIdField.isRequired, isTrue);
    });

    test('Allows adding custom dynamic registration fields and removing them',
        () async {
      final addRes = await formsRepo.addCustomRegistrationField(
        label: 'مدل لپ‌تاپ یا سیستم شخصی',
        type: FormFieldType.text,
        sectionKey: 'equipment',
        isRequired: true,
        placeholder: 'مدل دقیق لپ‌تاپ...',
      );

      expect(addRes.isSuccess, isTrue);
      final newField = addRes.value;
      expect(newField.label, 'مدل لپ‌تاپ یا سیستم شخصی');
      expect(newField.isRequired, isTrue);
      expect(newField.isStandard, isFalse);

      final removeRes =
          await formsRepo.removeCustomRegistrationField(newField.fieldId);
      expect(removeRes.isSuccess, isTrue);
    });

    test(
        'Creates and updates weekly schedule with StartDate, EndDate, Teacher, Assistant and Room',
        () {
      final newClass = academicRepo.addClassGroup(
        courseId: 'crs-01',
        teacherId: 'tch-01',
        teacherName: 'استاد علیرضا کاظمی',
        assistantTeacherName: 'مهندس احمدی',
        title: 'کلاس انیمیشن سه‌بعدی - گروه پاییز ۱۴۰۵',
        code: 'CLS-ANIM-301',
        capacity: 15,
        startDateJalali: '۱۴۰۵/۰۷/۰۱',
        endDateJalali: '۱۴۰۵/۰۹/۳۰',
        durationHours: 40,
        roomName: 'اتاق دیجیتال ۲',
        syllabus: 'مبانی مدلسازی سه‌بعدی، تکسچر، ریگ و انیمیشن کاراکتر',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'pat-test-1',
            dayOfWeek: 0,
            dayName: 'شنبه',
            startTime: '۱۶:۳۰',
            endTime: '۱۸:۰۰',
            roomName: 'اتاق دیجیتال ۲',
          ),
          ClassSchedulePatternModel(
            id: 'pat-test-2',
            dayOfWeek: 3,
            dayName: 'سه‌شنبه',
            startTime: '۱۶:۳۰',
            endTime: '۱۸:۰۰',
            roomName: 'اتاق دیجیتال ۲',
          ),
        ],
      );

      expect(newClass.title, 'کلاس انیمیشن سه‌بعدی - گروه پاییز ۱۴۰۵');
      expect(newClass.startDateJalali, '۱۴۰۵/۰۷/۰۱');
      expect(newClass.endDateJalali, '۱۴۰۵/۰۹/۳۰');
      expect(newClass.assistantTeacherName, 'مهندس احمدی');
      expect(newClass.schedulePatterns.length, 2);
      expect(newClass.scheduleDaysFormatted, 'شنبه و سه‌شنبه');
    });
  });
}
