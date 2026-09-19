-- =====================================================================
-- Acadora High-Performance PostgreSQL Indexes
-- Optimized for high-frequency queries, mobile app responsiveness & reporting
-- =====================================================================

-- 1. Digital Enrollment Contracts & Registration Forms
CREATE INDEX IF NOT EXISTS idx_contracts_tenant_created 
  ON digital_enrollment_contract(tenant_id, created_at_utc DESC);

CREATE INDEX IF NOT EXISTS idx_contracts_tenant_student 
  ON digital_enrollment_contract(tenant_id, student_id);

CREATE INDEX IF NOT EXISTS idx_contracts_tracking 
  ON digital_enrollment_contract(tenant_id, contract_tracking_code);

-- 2. Class Groups, Schedules & Offerings
CREATE INDEX IF NOT EXISTS idx_class_group_branch_level 
  ON class_group(tenant_id, branch_id, course_level_id);

CREATE INDEX IF NOT EXISTS idx_class_group_teacher_status 
  ON class_group(tenant_id, teacher_person_id, status);

CREATE INDEX IF NOT EXISTS idx_course_offering_term_branch 
  ON course_offering(tenant_id, academic_term_id, branch_id, is_active);

CREATE INDEX IF NOT EXISTS idx_course_offering_course 
  ON course_offering(tenant_id, course_id, is_active);

-- 3. People (Students, Teachers, Guardians) & Profiles
CREATE INDEX IF NOT EXISTS idx_person_type_lookup 
  ON person(tenant_id, person_type);

CREATE INDEX IF NOT EXISTS idx_person_mobile 
  ON person(tenant_id, mobile_phone);

CREATE INDEX IF NOT EXISTS idx_student_profile_active 
  ON student_profile(tenant_id, deleted_at_utc) 
  WHERE deleted_at_utc IS NULL;

CREATE INDEX IF NOT EXISTS idx_teacher_profile_active 
  ON teacher_profile(tenant_id, deleted_at_utc) 
  WHERE deleted_at_utc IS NULL;

-- 4. Certificates & Achievements
CREATE INDEX IF NOT EXISTS idx_certificate_student 
  ON certificate(tenant_id, student_person_id, issue_date_utc DESC);

CREATE INDEX IF NOT EXISTS idx_certificate_code 
  ON certificate(tenant_id, verification_code);

-- 5. Homework Assignments & Submissions
CREATE INDEX IF NOT EXISTS idx_homework_class 
  ON homework_assignment(tenant_id, class_group_id, due_date_utc DESC);

CREATE INDEX IF NOT EXISTS idx_homework_submission_student 
  ON homework_submission(tenant_id, homework_assignment_id, student_person_id);

-- 6. Attendance & Sessions
CREATE INDEX IF NOT EXISTS idx_attendance_session_student 
  ON attendance_record(tenant_id, class_session_id, student_person_id);

-- 7. Finance, Invoices & Payments
CREATE INDEX IF NOT EXISTS idx_invoice_tenant_student_status 
  ON invoice(tenant_id, student_person_id, status);

CREATE INDEX IF NOT EXISTS idx_payment_invoice 
  ON payment(tenant_id, invoice_id, status);

-- 8. Branches & Rooms
CREATE INDEX IF NOT EXISTS idx_branch_active 
  ON branch(tenant_id, is_active);

CREATE INDEX IF NOT EXISTS idx_room_branch_active 
  ON room(tenant_id, branch_id, is_active);
