-- Demo tenant seed. Run AFTER schema.sql. Uses fixed UUIDs for reproducibility.
-- NOTE: RLS is FORCE-enabled; run this as a role that sets app.tenant_id, e.g.:
--   SET app.tenant_id = '00000000-0000-0000-0000-0000000000t1';
-- or temporarily as the table owner with RLS bypass during initial seeding.

INSERT INTO tenant (id, name, slug) VALUES
  ('11111111-1111-1111-1111-111111111111', 'آموزشگاه زبان نمونه', 'demo');

SET app.tenant_id = '11111111-1111-1111-1111-111111111111';

INSERT INTO branch (id, tenant_id, name, address, phone) VALUES
  ('22222222-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'شعبه مرکزی', 'تهران، ونک', '02188000000');

INSERT INTO role (id, tenant_id, key, name, is_system, capabilities) VALUES
  ('33333333-0000-0000-0000-000000000001','11111111-1111-1111-1111-111111111111','Owner','مدیر ارشد',true,
    ARRAY['*']),
  ('33333333-0000-0000-0000-000000000002','11111111-1111-1111-1111-111111111111','Reception','منشی',true,
    ARRAY['student.view','student.edit','finance.view','finance.collect','attendance.view','attendance.correct','enrollment.manage']),
  ('33333333-0000-0000-0000-000000000003','11111111-1111-1111-1111-111111111111','Teacher','مدرس',true,
    ARRAY['attendance.view','attendance.finalize','schedule.view.own','journal.write']),
  ('33333333-0000-0000-0000-000000000004','11111111-1111-1111-1111-111111111111','Guardian','والد',true,
    ARRAY['schedule.view.child','attendance.view.child','finance.view.child','finance.pay']);

INSERT INTO course (id, tenant_id, name, code) VALUES
  ('44444444-0000-0000-0000-000000000001','11111111-1111-1111-1111-111111111111','زبان آلمانی','GER');
INSERT INTO course_level (id, tenant_id, course_id, name, sort_order, session_count, session_minutes) VALUES
  ('55555555-0000-0000-0000-000000000001','11111111-1111-1111-1111-111111111111','44444444-0000-0000-0000-000000000001','A1.1',1,20,90),
  ('55555555-0000-0000-0000-000000000002','11111111-1111-1111-1111-111111111111','44444444-0000-0000-0000-000000000001','B1.1',5,20,90);

INSERT INTO room (id, tenant_id, branch_id, name, capacity) VALUES
  ('66666666-0000-0000-0000-000000000001','11111111-1111-1111-1111-111111111111','22222222-0000-0000-0000-000000000001','کلاس ۲۰۴',18);

-- Seed Registration Form Field Definitions for Demo Tenant
INSERT INTO registration_field_definition (id, tenant_id, field_key, section_key, field_type, label_fa, is_standard, is_enabled, is_required, sort_order) VALUES
  ('77777777-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'student.first_name', 'student_basic', 'text', 'نام هنرجو', true, true, true, 1),
  ('77777777-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'student.last_name', 'student_basic', 'text', 'نام خانوادگی هنرجو', true, true, true, 2),
  ('77777777-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'student.national_id', 'student_basic', 'text', 'کد ملی هنرجو', true, true, false, 3),
  ('77777777-0000-0000-0000-000000000004', '11111111-1111-1111-1111-111111111111', 'student.birth_date', 'student_basic', 'jalali_date', 'تاریخ تولد', true, true, false, 4),
  ('77777777-0000-0000-0000-000000000005', '11111111-1111-1111-1111-111111111111', 'guardian.full_name', 'guardian_info', 'text', 'نام و نام خانوادگی والد/سرپرست', true, true, true, 1),
  ('77777777-0000-0000-0000-000000000006', '11111111-1111-1111-1111-111111111111', 'guardian.mobile', 'guardian_info', 'text', 'شماره همراه سرپرست (جهت پیامک)', true, true, true, 2),
  ('77777777-0000-0000-0000-000000000007', '11111111-1111-1111-1111-111111111111', 'custom.school_name', 'educational', 'text', 'نام مدرسه یا موسسه آموزشی قبلی', false, true, false, 1),
  ('77777777-0000-0000-0000-000000000008', '11111111-1111-1111-1111-111111111111', 'custom.equipment_model', 'equipment', 'text', 'مدل ابزار / دوربین / ساز شخصی', false, true, true, 1),
  ('77777777-0000-0000-0000-000000000009', '11111111-1111-1111-1111-111111111111', 'custom.referral_source', 'custom', 'select', 'نحوه آشنایی با آموزشگاه', false, true, false, 1);

-- TODO for the seeding script (see BUILD-CHECKLIST P1-075):
--   * 3 teachers, 120 students, 250 guardians (multi-guardian cases included)
--   * 12 class_groups across the current Jalali term
--   * sessions generated from recurrence, skipping holidays
--   * 8 weeks of attendance history with realistic absence/late distribution
--   * invoices with a mix of Paid / PartiallyPaid / Overdue
--   * one student with 3 consecutive absences + overdue debt (to demo churn risk)
