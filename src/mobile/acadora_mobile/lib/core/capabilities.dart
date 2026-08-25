enum Capability {
  attendanceMark('attendance.mark'),
  attendanceFinalize('attendance.finalize'),
  financeView('finance.view'),
  financeCollect('finance.collect'),
  studentManage('student.manage'),
  teacherManage('teacher.manage'),
  courseManage('course.manage'),
  kioskCheckin('kiosk.checkin');

  final String value;
  const Capability(this.value);

  static Capability? fromString(String cap) {
    for (final c in Capability.values) {
      if (c.value == cap) return c;
    }
    return null;
  }
}

enum UserExperience {
  student,
  parent,
  teacher,
  staff,
  kiosk,
}
