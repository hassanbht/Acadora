-- =====================================================================
-- Academy OS — Core Schema (PostgreSQL 16+) — v2, locked to ICP: kids art/computer/animation
-- See docs/02-DOMAIN-MODEL.md and docs/13-ICP-KIDS-CREATIVE.md
-- Conventions:
--   * snake_case, plural-less table names
--   * uuid v7 PKs (generated app-side), tenant_id on EVERY tenant table
--   * money = numeric(18,0) in RIAL
--   * all timestamps = timestamptz (UTC)
--   * soft delete via deleted_at; NEVER hard delete
-- =====================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pg_trgm;      -- fuzzy person search
CREATE EXTENSION IF NOT EXISTS btree_gist;   -- exclusion constraints for scheduling

-- ---------- PLATFORM ------------------------------------------------
CREATE TABLE tenant (
  id uuid PRIMARY KEY,
  name text NOT NULL,
  slug citext UNIQUE NOT NULL,
  status text NOT NULL DEFAULT 'Active',        -- Active|Suspended|Trial
  timezone text NOT NULL DEFAULT 'Asia/Tehran',
  locale text NOT NULL DEFAULT 'fa-IR',
  currency text NOT NULL DEFAULT 'IRR',
  settings jsonb NOT NULL DEFAULT '{}'::jsonb,
  feature_flags jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);

CREATE TABLE branch (
  id uuid PRIMARY KEY,
  tenant_id uuid NOT NULL REFERENCES tenant(id),
  name text NOT NULL,
  address text, phone text, lat double precision, lng double precision,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz
);
CREATE INDEX ON branch(tenant_id);

CREATE TABLE app_user (
  id uuid PRIMARY KEY,
  tenant_id uuid NOT NULL REFERENCES tenant(id),
  phone text NOT NULL,                      -- E.164, identity anchor
  phone_verified_at timestamptz,
  email citext,
  display_name text NOT NULL,
  password_hash text,                       -- optional; OTP is primary
  status text NOT NULL DEFAULT 'Active',
  last_login_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz,
  UNIQUE (tenant_id, phone)
);

CREATE TABLE role (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenant(id),
  key text NOT NULL, name text NOT NULL, is_system boolean NOT NULL DEFAULT false,
  capabilities text[] NOT NULL DEFAULT '{}',
  UNIQUE (tenant_id, key)
);
CREATE TABLE user_role (
  user_id uuid NOT NULL REFERENCES app_user(id),
  role_id uuid NOT NULL REFERENCES role(id),
  branch_id uuid REFERENCES branch(id),     -- NULL = all branches
  tenant_id uuid NOT NULL,
  id uuid PRIMARY KEY
);
CREATE UNIQUE INDEX user_role_unique ON user_role
  (user_id, role_id, COALESCE(branch_id, '00000000-0000-0000-0000-000000000000'::uuid));

CREATE TABLE audit_log (
  id bigserial PRIMARY KEY,
  tenant_id uuid NOT NULL, actor_user_id uuid,
  entity text NOT NULL, entity_id uuid NOT NULL, action text NOT NULL,
  before jsonb, after jsonb, ip inet, user_agent text,
  at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON audit_log(tenant_id, entity, entity_id, at DESC);

CREATE TABLE outbox_message (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  type text NOT NULL, payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  processed_at timestamptz, attempts int NOT NULL DEFAULT 0, last_error text
);
CREATE INDEX ON outbox_message(processed_at) WHERE processed_at IS NULL;

CREATE TABLE holiday (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  date date NOT NULL, title text NOT NULL, is_official boolean NOT NULL DEFAULT true,
  branch_id uuid REFERENCES branch(id),
  UNIQUE NULLS NOT DISTINCT (tenant_id, date, branch_id)
);

-- ---------- PEOPLE --------------------------------------------------
CREATE TABLE family (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenant(id),
  name text NOT NULL,                          -- usually "خانواده احمدی"
  primary_contact_person_id uuid,              -- FK added after person exists
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz
);
CREATE INDEX ON family(tenant_id);

CREATE TABLE person (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenant(id),
  family_id uuid REFERENCES family(id),
  first_name text NOT NULL, last_name text NOT NULL,
  search_name text NOT NULL,                -- normalized (ی/ک, no ZWNJ, latin digits)
  national_id text, birth_date date, gender text,
  phone text, emergency_phone text, address text,
  photo_file_id uuid,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz
);
CREATE INDEX ON person USING gin (search_name gin_trgm_ops);
CREATE INDEX ON person(tenant_id, national_id);

-- one login can drive several people (mother + 2 children)
CREATE TABLE user_person_link (
  user_id uuid NOT NULL REFERENCES app_user(id),
  person_id uuid NOT NULL REFERENCES person(id),
  tenant_id uuid NOT NULL,
  relation text NOT NULL,                   -- Self|Mother|Father|Guardian|Driver|Other
  capabilities text[] NOT NULL DEFAULT '{}',-- view_schedule, view_attendance, pay, pickup...
  is_primary boolean NOT NULL DEFAULT false,
  PRIMARY KEY (user_id, person_id)
);

ALTER TABLE family ADD CONSTRAINT family_primary_contact_fk
  FOREIGN KEY (primary_contact_person_id) REFERENCES person(id);

CREATE TABLE student (
  person_id uuid PRIMARY KEY REFERENCES person(id),
  tenant_id uuid NOT NULL, student_code text NOT NULL,  -- Phase 4: EF student_profile."StudentNumber" (S-000123), server-generated from tenant_sequence, never changed
  status text NOT NULL DEFAULT 'Active',    -- Lead|Trial|Active|Suspended|Withdrawn|Alumni
  joined_at date, default_branch_id uuid REFERENCES branch(id),
  -- ICP: kids / teens
  school_name text, school_grade text,
  media_consent_scope text NOT NULL DEFAULT 'None',  -- None|InternalOnly|AcademyChannels|Public
  media_consent_at timestamptz, media_consent_by_person_id uuid REFERENCES person(id),
  custom_fields jsonb NOT NULL DEFAULT '{}'::jsonb, -- dynamic custom fields for this student
  UNIQUE (tenant_id, student_code)
);

CREATE TABLE medical_info (                 -- sensitive: encrypt at rest
  student_person_id uuid PRIMARY KEY REFERENCES student(person_id),
  tenant_id uuid NOT NULL,
  allergies text, chronic_conditions text, medications text,
  blood_type text, doctor_phone text, notes text,
  updated_by uuid, updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE pickup_authorization (         -- who may collect this child
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  authorized_person_id uuid NOT NULL REFERENCES person(id),
  relation text NOT NULL,                   -- Mother|Father|Grandparent|Sibling|Driver|Other
  photo_file_id uuid, national_id text,
  valid_from date, valid_until date,
  allowed_weekdays int[],                   -- 0=Sat .. 6=Fri ; NULL = any
  is_active boolean NOT NULL DEFAULT true,
  granted_by_person_id uuid NOT NULL REFERENCES person(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (student_person_id, authorized_person_id)
);
CREATE TABLE teacher (
  person_id uuid PRIMARY KEY REFERENCES person(id),
  tenant_id uuid NOT NULL, employee_code text,
  payout_model text NOT NULL DEFAULT 'PerSession', -- PerSession|PerHour|PerStudentPerSession|Percentage|FixedMonthly
  payout_rate numeric(18,0) NOT NULL DEFAULT 0,
  iban text, is_active boolean NOT NULL DEFAULT true
);
CREATE TABLE staff (
  person_id uuid PRIMARY KEY REFERENCES person(id),
  tenant_id uuid NOT NULL, job_title text, branch_id uuid REFERENCES branch(id)
);

-- ---------- ACADEMIC ------------------------------------------------
CREATE TABLE course (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  name text NOT NULL, code text, description text,
  department text, is_active boolean NOT NULL DEFAULT true,
  capacity int NOT NULL DEFAULT 12              -- standard seats per class for this course
);
CREATE TABLE course_level (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  course_id uuid NOT NULL REFERENCES course(id),
  name text NOT NULL, sort_order int NOT NULL DEFAULT 0,
  session_count int NOT NULL DEFAULT 12, session_minutes int NOT NULL DEFAULT 90,
  min_age int, max_age int,                  -- ICP: age-based placement, not linear levels
  requires_workstation boolean NOT NULL DEFAULT false,
  prerequisite_level_id uuid
);
CREATE TABLE term (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  name text NOT NULL, starts_on date NOT NULL, ends_on date NOT NULL,
  is_active boolean NOT NULL DEFAULT true
);
CREATE TABLE room (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  branch_id uuid NOT NULL REFERENCES branch(id),
  name text NOT NULL, capacity int NOT NULL DEFAULT 0,
  features text[] NOT NULL DEFAULT '{}', is_active boolean NOT NULL DEFAULT true
);

CREATE TABLE workstation (            -- PCs / tablets in computer & animation rooms
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  room_id uuid NOT NULL REFERENCES room(id),
  code text NOT NULL,                        -- "PC-04"
  specs jsonb NOT NULL DEFAULT '{}'::jsonb,  -- {cpu, ram, gpu, software:[...]}
  status text NOT NULL DEFAULT 'Usable',     -- Usable|Maintenance|Broken|Retired
  note text,
  UNIQUE (room_id, code)
);
COMMENT ON TABLE workstation IS
  'Effective class capacity = LEAST(room.capacity, count of Usable workstations) when level.requires_workstation';

CREATE TABLE class_group (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  branch_id uuid NOT NULL REFERENCES branch(id),
  course_level_id uuid NOT NULL REFERENCES course_level(id),
  term_id uuid REFERENCES term(id),
  teacher_person_id uuid REFERENCES teacher(person_id),
  room_id uuid REFERENCES room(id),
  name text NOT NULL, capacity int NOT NULL DEFAULT 15,
  recurrence jsonb NOT NULL DEFAULT '{}'::jsonb,  -- {days:[6,1],start:"18:00",end:"19:30"}
  starts_on date, ends_on date,
  price_plan jsonb NOT NULL DEFAULT '{}'::jsonb,  -- {type:"SessionPackage",sessions:20,amount:...}
  attendance_policy jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'Planned',   -- Planned|Open|Running|Finished|Cancelled
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz
);
CREATE INDEX ON class_group(tenant_id, branch_id, status);
CREATE INDEX ON class_group(tenant_id, teacher_person_id);

CREATE TABLE session (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  class_group_id uuid NOT NULL REFERENCES class_group(id),
  branch_id uuid NOT NULL, room_id uuid REFERENCES room(id),
  teacher_person_id uuid REFERENCES teacher(person_id),
  seq int NOT NULL,                          -- 1..N within class
  starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'Scheduled',
  -- Scheduled|Started|AttendanceOpen|AttendanceFinalized|Closed
  -- |CancelledByTeacher|CancelledByAcademy|Rescheduled
  cancel_reason text, rescheduled_to_session_id uuid,
  finalized_at timestamptz, finalized_by uuid,
  journal jsonb,                             -- {taught, homework, note}
  version int NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON session(tenant_id, starts_at);
CREATE INDEX ON session(class_group_id, seq);
CREATE INDEX ON session(tenant_id, class_group_id, starts_at);
CREATE INDEX ON session(tenant_id, status);
-- prevent double-booking a room (only for live statuses)
ALTER TABLE session ADD CONSTRAINT session_room_no_overlap
  EXCLUDE USING gist (
    room_id WITH =,
    tstzrange(starts_at, ends_at) WITH &&
  ) WHERE (room_id IS NOT NULL AND status IN ('Scheduled','Started','AttendanceOpen'));
-- same idea for teacher
ALTER TABLE session ADD CONSTRAINT session_teacher_no_overlap
  EXCLUDE USING gist (
    teacher_person_id WITH =,
    tstzrange(starts_at, ends_at) WITH &&
  ) WHERE (teacher_person_id IS NOT NULL AND status IN ('Scheduled','Started','AttendanceOpen'));

CREATE TABLE enrollment (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  class_group_id uuid NOT NULL REFERENCES class_group(id),
  status text NOT NULL DEFAULT 'Confirmed',
  -- Lead|TrialRequested|TrialScheduled|TrialAttended|TrialDeclined
  -- |Waitlisted|Reserved|Confirmed|Active|Completed|Withdrawn|Suspended
  trial_session_id uuid,
  enrolled_at timestamptz NOT NULL DEFAULT now(),
  price_plan jsonb NOT NULL DEFAULT '{}'::jsonb,
  waitlist_position int,
  withdrawn_at timestamptz, withdraw_reason text,
  registration_id uuid,                       -- Phase 3: the approved registration this enrollment came from
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ON enrollment(registration_id) WHERE registration_id IS NOT NULL;

-- Phase 3: Registration ≠ Enrollment (docs/registration-domain-decision.md). A registration is the commercial request
-- for one class; the enrollment exists only once the registration is Approved. Price is a server snapshot.
CREATE TABLE registration (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  number text NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  guardian_person_id uuid,
  channel text NOT NULL,                      -- Staff|Student|Guardian
  initiated_by_user_id uuid NOT NULL,
  branch_id uuid NOT NULL,                    -- revenue attribution (snapshot of the class branch)
  course_id uuid NOT NULL, course_level_id uuid NOT NULL, course_offering_id uuid,
  class_group_id uuid NOT NULL REFERENCES class_group(id),
  base_price numeric(18,0) NOT NULL, registration_fee numeric(18,0) NOT NULL, material_fee numeric(18,0) NOT NULL,
  discount numeric(18,0) NOT NULL DEFAULT 0, final_amount numeric(18,0) NOT NULL,
  discount_kind text NOT NULL DEFAULT 'None', coupon_id uuid, discount_reason text, discount_authorized_by uuid,  -- None|Coupon|Manual|Sibling|Referral
  discount_percent numeric(5,2), discount_source text,   -- Phase 4 snapshot: rule value + source (sibling ids, referral code id, coupon id)
  payer_person_id uuid,                        -- Phase 4 family billing: guardian paying (null = the student pays); invoice → payer's billing_account
  contract_id uuid,                            -- Phase 4: registration contract (versioned template snapshot)
  payment_plan text NOT NULL DEFAULT 'Full', installment_count int NOT NULL DEFAULT 1,
  status text NOT NULL DEFAULT 'Draft',       -- Draft|PendingApproval|PendingPayment|Approved|Rejected|Cancelled|Waitlisted
  invoice_id uuid, enrollment_id uuid, waitlist_entry_id uuid, placement_test_id uuid,
  idempotency_key text NOT NULL, request_hash text NOT NULL,
  history jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz,
  UNIQUE (tenant_id, number), UNIQUE (tenant_id, idempotency_key)
);
CREATE UNIQUE INDEX registration_open_unique ON registration(tenant_id, student_person_id, class_group_id)
  WHERE status IN ('Draft','PendingApproval','PendingPayment','Waitlisted') AND deleted_at IS NULL;
CREATE INDEX ON registration(tenant_id, class_group_id, status);
-- Phase 4: a student redeems a referral discount at most once (live registrations).
CREATE UNIQUE INDEX registration_referral_once ON registration(tenant_id, student_person_id)
  WHERE discount_kind = 'Referral' AND status NOT IN ('Rejected','Cancelled') AND deleted_at IS NULL;

-- Phase 4: generic per-tenant counters (student_number); incremented with INSERT … ON CONFLICT DO UPDATE … RETURNING.
CREATE TABLE tenant_sequence (
  tenant_id uuid NOT NULL, name text NOT NULL, current_value bigint NOT NULL,
  PRIMARY KEY (tenant_id, name)
);

CREATE TABLE seat_assignment (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  class_group_id uuid NOT NULL REFERENCES class_group(id),
  enrollment_id uuid NOT NULL REFERENCES enrollment(id),
  workstation_id uuid NOT NULL REFERENCES workstation(id),
  assigned_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (class_group_id, workstation_id)
);

CREATE UNIQUE INDEX enrollment_active_unique
  ON enrollment(student_person_id, class_group_id)
  WHERE status IN ('Confirmed','Active','Reserved');
CREATE INDEX ON enrollment(tenant_id, status);
CREATE INDEX ON enrollment(tenant_id, student_person_id);

-- ---------- ATTENDANCE ----------------------------------------------
CREATE TABLE attendance_record (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  session_id uuid NOT NULL REFERENCES session(id),
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  enrollment_id uuid REFERENCES enrollment(id),
  status text NOT NULL DEFAULT 'Pending',    -- Pending|Present|Late|Absent|Excused|LeftEarly|Cancelled
  minutes_late int,
  check_in_at timestamptz, check_out_at timestamptz,
  method text NOT NULL DEFAULT 'Manual',     -- Manual|QR|NFC|Device|Auto
  is_makeup_guest boolean NOT NULL DEFAULT false,
  note text,
  recorded_by uuid, recorded_at timestamptz,
  device_id text, client_created_at timestamptz,
  version int NOT NULL DEFAULT 1,
  UNIQUE (session_id, student_person_id)
);
CREATE INDEX ON attendance_record(tenant_id, student_person_id, status);

CREATE TABLE attendance_correction (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  attendance_record_id uuid NOT NULL REFERENCES attendance_record(id),
  old_status text NOT NULL, new_status text NOT NULL,
  reason text NOT NULL, corrected_by uuid NOT NULL,
  corrected_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE teacher_session_confirmation (   -- gate for payroll; see docs/04
  session_id uuid PRIMARY KEY REFERENCES session(id),
  tenant_id uuid NOT NULL,
  teacher_person_id uuid NOT NULL REFERENCES teacher(person_id),
  confirmed boolean NOT NULL DEFAULT false,
  student_count int, note text,
  confirmed_at timestamptz,
  manually_confirmed_by uuid, manual_confirm_reason text, manually_confirmed_at timestamptz
);
COMMENT ON TABLE teacher_session_confirmation IS
  'PayoutCalculator must skip any finalized session with no row here (confirmed=true or manually_confirmed_by set). See I-16.';

CREATE TABLE access_event (               -- building check-in/out, NOT class attendance
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  person_id uuid NOT NULL REFERENCES person(id),
  branch_id uuid NOT NULL REFERENCES branch(id),
  direction text NOT NULL,                 -- In|Out
  method text NOT NULL,                    -- QRKiosk|NFC|Device|Manual
  device_id text, at timestamptz NOT NULL DEFAULT now(),
  pickup_by_person_id uuid REFERENCES person(id),  -- child pickup
  raw jsonb
);
CREATE INDEX ON access_event(tenant_id, person_id, at DESC);

CREATE TABLE makeup_credit (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  enrollment_id uuid NOT NULL REFERENCES enrollment(id),
  source_session_id uuid REFERENCES session(id),
  status text NOT NULL DEFAULT 'Available', -- Available|Reserved|Consumed|Expired|Rejected
  reserved_session_id uuid REFERENCES session(id),
  expires_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE safety_alert (            -- ICP: child safety, MVP-critical
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  type text NOT NULL,
  -- AbsentWithoutNotice | InBuildingNotInClass | UnauthorizedPickup | NotPickedUpOnTime
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  session_id uuid REFERENCES session(id), branch_id uuid REFERENCES branch(id),
  severity text NOT NULL DEFAULT 'High',
  status text NOT NULL DEFAULT 'Open',       -- Open|Acknowledged|Resolved|FalsePositive
  detail jsonb, raised_at timestamptz NOT NULL DEFAULT now(),
  acknowledged_by uuid, acknowledged_at timestamptz,
  resolved_by uuid, resolved_at timestamptz, resolution_note text
);
CREATE INDEX ON safety_alert(tenant_id, status, raised_at DESC);

-- ---------- PORTFOLIO (the parent-facing "wow") ----------------------
CREATE TABLE session_journal (
  session_id uuid PRIMARY KEY REFERENCES session(id),
  tenant_id uuid NOT NULL,
  taught text, homework text, materials_used text, teacher_note text,
  written_by uuid, written_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE student_work (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  class_group_id uuid REFERENCES class_group(id),
  session_id uuid REFERENCES session(id),
  title text, type text NOT NULL,            -- Drawing|Painting|DigitalArt|Animation|Project|Photo
  teacher_note text, teacher_rating int,     -- 1..5, optional, never shown as a "grade" to kids
  status text NOT NULL DEFAULT 'Draft',
  -- Draft|ReadyForReview|Approved|SharedWithGuardian|PublishedToChannels|Hidden
  shared_at timestamptz, published_at timestamptz, published_by uuid,
  created_by uuid NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);
CREATE INDEX ON student_work(tenant_id, student_person_id, created_at DESC);
COMMENT ON TABLE student_work IS
  'INVARIANT I-9: never transition to PublishedToChannels/Public unless student.media_consent_scope allows it.';

CREATE TABLE work_file (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_work_id uuid NOT NULL REFERENCES student_work(id),
  file_id uuid NOT NULL REFERENCES stored_file(id),
  kind text NOT NULL DEFAULT 'Image',        -- Image|Video|Source|Thumbnail
  sort_order int NOT NULL DEFAULT 0
);

-- ---------- FINANCE -------------------------------------------------
CREATE TABLE billing_account (          -- payer: a Family (kids), a Student (adults), or an Org (P3)
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  owner_type text NOT NULL,                   -- Family|Student|Organization
  owner_id uuid NOT NULL,
  balance numeric(18,0) NOT NULL DEFAULT 0,   -- materialized from account_ledger
  wallet_balance numeric(18,0) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, owner_type, owner_id)
);

CREATE TABLE product (                  -- art kits, books, materials sold with tuition
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  name text NOT NULL, sku text, type text NOT NULL DEFAULT 'Material',  -- Material|Kit|Book|Fee
  price numeric(18,0) NOT NULL, is_active boolean NOT NULL DEFAULT true,
  UNIQUE (tenant_id, sku)
);

CREATE TABLE invoice (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  billing_account_id uuid NOT NULL REFERENCES billing_account(id),
  student_person_id uuid,                     -- nullable: a family invoice may cover 2 children
  number text NOT NULL, issued_at timestamptz, due_at timestamptz,
  subtotal numeric(18,0) NOT NULL DEFAULT 0,
  discount numeric(18,0) NOT NULL DEFAULT 0,
  total numeric(18,0) NOT NULL DEFAULT 0,
  paid numeric(18,0) NOT NULL DEFAULT 0,        -- Phase 4: NET paid = captured − refunded
  refunded numeric(18,0) NOT NULL DEFAULT 0,    -- Phase 4: cumulative refunds (each one is a refund_record + ledger debit)
  status text NOT NULL DEFAULT 'Draft',         -- Draft|Issued|PartiallyPaid|Paid|Overdue|Cancelled|Refunded
  registration_id uuid,                       -- Phase 3: Invoice → Registration → Class → Branch (attribution)
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz,
  UNIQUE (tenant_id, number)
);
CREATE UNIQUE INDEX ON invoice(registration_id) WHERE registration_id IS NOT NULL;
CREATE INDEX ON invoice(tenant_id, student_person_id);
CREATE INDEX ON invoice(tenant_id, status);
CREATE INDEX ON invoice(tenant_id, due_at);
CREATE INDEX ON invoice(tenant_id, created_at DESC);
CREATE TABLE invoice_item (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  invoice_id uuid NOT NULL REFERENCES invoice(id),
  item_type text NOT NULL DEFAULT 'Tuition', -- Tuition|Material|Fee|Adjustment
  enrollment_id uuid REFERENCES enrollment(id),
  product_id uuid REFERENCES product(id),
  student_person_id uuid REFERENCES student(person_id),  -- which child this line is for
  description text NOT NULL, quantity numeric(10,2) NOT NULL DEFAULT 1,
  unit_price numeric(18,0) NOT NULL, discount numeric(18,0) NOT NULL DEFAULT 0,
  total numeric(18,0) NOT NULL
);
CREATE TABLE installment (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  invoice_id uuid NOT NULL REFERENCES invoice(id),
  seq int NOT NULL, due_at timestamptz NOT NULL,
  amount numeric(18,0) NOT NULL, paid numeric(18,0) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'Pending'    -- Pending|Paid|Overdue|Cancelled
);
CREATE TABLE payment (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  billing_account_id uuid NOT NULL REFERENCES billing_account(id),
  invoice_id uuid REFERENCES invoice(id),
  amount numeric(18,0) NOT NULL,
  method text NOT NULL,                     -- Gateway|Cash|CardToCard|Cheque|Wallet|Credit
  gateway text, gateway_ref text, authority text, client_ref_id text,
  reconcile_status text NOT NULL DEFAULT 'None',  -- None|NeedsCheck|Checked|Unresolved
  reconciled_at timestamptz,
  status text NOT NULL DEFAULT 'Pending',   -- Pending|Succeeded|Failed|Refunded
  receipt_file_id uuid, verified_by uuid,
  idempotency_key text,
  failure_reason text, gateway_callback_at timestamptz,   -- Phase 4 (EF payment_transaction)
  paid_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, idempotency_key)
);
CREATE INDEX ON payment(tenant_id, invoice_id);
CREATE INDEX ON payment(authority);            -- Phase 4: gateway return lookup (token/payment code)

-- Phase 4: refunds are append-only events (never a negative payment, never a deleted payment).
CREATE TABLE refund_record (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  invoice_id uuid NOT NULL REFERENCES invoice(id),
  billing_account_id uuid NOT NULL REFERENCES billing_account(id),
  payment_id uuid REFERENCES payment(id),      -- optional: refund capped by that captured payment
  amount numeric(18,0) NOT NULL CHECK (amount > 0),
  reason text NOT NULL, approved_by_person_id uuid NOT NULL, created_by_user_id uuid,
  idempotency_key text, request_hash text,
  status text NOT NULL DEFAULT 'Completed',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, idempotency_key)
);
CREATE INDEX ON payment(tenant_id, status);
CREATE INDEX ON payment(tenant_id, created_at DESC);

-- append-only money ledger for the student account
CREATE TABLE account_ledger (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  billing_account_id uuid NOT NULL REFERENCES billing_account(id),
  delta numeric(18,0) NOT NULL, reason text NOT NULL,
  invoice_id uuid, payment_id uuid,
  balance_after numeric(18,0) NOT NULL,
  created_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);

-- append-only SESSION credit ledger (the important one)
CREATE TABLE session_credit_ledger (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  enrollment_id uuid NOT NULL REFERENCES enrollment(id),
  delta int NOT NULL, reason text NOT NULL,
  -- PackagePurchased|SessionFinalized|SessionCancelledByAcademy|MakeupConsumed|Correction|Expired
  session_id uuid REFERENCES session(id),
  balance_after int NOT NULL,
  created_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON session_credit_ledger(enrollment_id, id DESC);

CREATE TABLE teacher_payout_period (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  teacher_person_id uuid NOT NULL REFERENCES teacher(person_id),
  period_start date NOT NULL, period_end date NOT NULL,
  gross numeric(18,0) NOT NULL DEFAULT 0, deductions numeric(18,0) NOT NULL DEFAULT 0,
  net numeric(18,0) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'Draft',     -- Draft|Approved|Paid
  UNIQUE (tenant_id, teacher_person_id, period_start)
);
CREATE TABLE teacher_payout_line (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  period_id uuid NOT NULL REFERENCES teacher_payout_period(id),
  session_id uuid REFERENCES session(id),
  minutes int, students int, rate numeric(18,0), amount numeric(18,0) NOT NULL,
  note text
);

-- ---------- PAYMENT CONFIG (BYOG: each tenant owns its own gateway) ---
CREATE TABLE tenant_payment_config (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenant(id),
  provider text NOT NULL,                     -- PayPing|Zarinpal|Manual
  credential_encrypted bytea NOT NULL,        -- AES-GCM; key from KMS/protected file
  credential_hint text,                       -- masked tail for display only, e.g. '****3f9a'
  merchant_display_name text,
  is_active boolean NOT NULL DEFAULT false,
  is_sandbox boolean NOT NULL DEFAULT true,
  connected_at timestamptz, last_verified_at timestamptz, last_error text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, provider)
);
COMMENT ON TABLE tenant_payment_config IS
  'The gateway token belongs to the academy, not to us. NEVER log, return via API, or include in exports.';

CREATE TABLE payment_callback_log (     -- idempotent callback / webhook handling
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  payment_id uuid NOT NULL REFERENCES payment(id),
  provider text NOT NULL, raw jsonb NOT NULL,
  outcome text NOT NULL,                      -- verified|duplicate|mismatch|failed|unknown
  received_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON payment_callback_log(payment_id, received_at DESC);

-- ---------- EXPENSE (P2, lightweight — not full accounting) --------
CREATE TABLE expense_category (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  name text NOT NULL, kind text NOT NULL,      -- Fixed|Variable
  UNIQUE (tenant_id, name)
);
CREATE TABLE expense (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  branch_id uuid REFERENCES branch(id),
  category_id uuid NOT NULL REFERENCES expense_category(id),
  course_id uuid REFERENCES course(id),        -- optional direct attribution for profit-by-course
  amount numeric(18,0) NOT NULL, occurred_on date NOT NULL,
  receipt_file_id uuid REFERENCES stored_file(id),
  note text, created_by uuid, created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);
CREATE INDEX ON expense(tenant_id, occurred_on);

-- ---------- CRM (lead capture; full pipeline is P3) -------------------
CREATE TABLE lead (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  full_name text NOT NULL, phone text, source text,   -- Instagram|Referral|WalkIn|Website|Other
  interested_course_id uuid REFERENCES course(id),
  status text NOT NULL DEFAULT 'New',
  -- New|Contacted|Interested|TrialScheduled|Registered|LostPriceOther|LostTiming|LostCapacity|LostNoResponse
  converted_student_person_id uuid REFERENCES student(person_id),
  referred_by_family_id uuid REFERENCES family(id),
  assigned_to uuid, created_at timestamptz NOT NULL DEFAULT now(),
  last_contacted_at timestamptz
);
CREATE INDEX ON lead(tenant_id, status);

CREATE TABLE lead_activity (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  lead_id uuid NOT NULL REFERENCES lead(id),
  type text NOT NULL,                          -- Call|Message|Note|StatusChange|FollowUpSent
  note text, created_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);

-- ---------- REFERRAL & LOYALTY (P2/P3) --------------------------------
CREATE TABLE referral_code (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  family_id uuid NOT NULL REFERENCES family(id),
  code text NOT NULL, uses_count int NOT NULL DEFAULT 0, max_uses int,
  reward_referrer_amount numeric(18,0) NOT NULL DEFAULT 0,
  reward_referee_amount numeric(18,0) NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  UNIQUE (tenant_id, code)
);
-- referral rewards are posted as normal account_ledger entries (reason='ReferralReward'), never a separate counter

CREATE TABLE loyalty_point_ledger (           -- append-only, keep simple in P3
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  family_id uuid NOT NULL REFERENCES family(id),
  delta int NOT NULL, reason text NOT NULL,   -- Renewal|Referral|Attendance|EventAttendance|Redeemed
  balance_after int NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
);

-- ---------- EVENTS / WORKSHOPS (P2) -----------------------------------
CREATE TABLE academy_event (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  branch_id uuid REFERENCES branch(id),
  title text NOT NULL, type text NOT NULL,     -- Workshop|Exhibition|Competition|Seminar
  starts_at timestamptz NOT NULL, ends_at timestamptz,
  capacity int, price numeric(18,0) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'Open',         -- Draft|Open|Full|Closed|Cancelled
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE event_registration (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  event_id uuid NOT NULL REFERENCES academy_event(id),
  student_person_id uuid REFERENCES student(person_id),
  billing_account_id uuid REFERENCES billing_account(id),
  status text NOT NULL DEFAULT 'Registered',   -- Registered|Waitlisted|Attended|NoShow|Cancelled
  invoice_item_id uuid REFERENCES invoice_item(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (event_id, student_person_id)
);

-- ---------- CERTIFICATE (P2) ------------------------------------------
CREATE TABLE certificate (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  enrollment_id uuid REFERENCES enrollment(id),
  course_id uuid REFERENCES course(id),
  verify_code text NOT NULL,                   -- public URL: /verify/{verify_code}
  issued_at timestamptz NOT NULL DEFAULT now(),
  file_id uuid REFERENCES stored_file(id),
  status text NOT NULL DEFAULT 'Issued',       -- Issued|Revoked
  UNIQUE (tenant_id, verify_code)
);

-- ---------- FEEDBACK / NPS (P2, private & managerial only) -----------
CREATE TABLE course_feedback (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  student_person_id uuid NOT NULL REFERENCES student(person_id),
  class_group_id uuid NOT NULL REFERENCES class_group(id),
  teacher_rating int, quality_rating int, environment_rating int, support_rating int,
  comment text, is_visible_to_teacher boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE nps_response (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  family_id uuid REFERENCES family(id), score int NOT NULL CHECK (score BETWEEN 0 AND 10),
  comment text, created_at timestamptz NOT NULL DEFAULT now()
);

-- ---------- NOTIFICATION SEGMENTS (P2) --------------------------------
CREATE TABLE notification_segment (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  name text NOT NULL,
  filter jsonb NOT NULL DEFAULT '{}'::jsonb,   -- {course_id, has_debt, branch_id, role:'Guardian', ...}
  created_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);

-- ---------- COMMS ---------------------------------------------------
CREATE TABLE notification_template (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  key text NOT NULL, channel text NOT NULL,   -- Push|Sms|InApp|Email
  body_fa text NOT NULL, body_en text, sms_pattern_code text,
  is_active boolean NOT NULL DEFAULT true,
  UNIQUE (tenant_id, key, channel)
);
CREATE TABLE message (
  id bigserial PRIMARY KEY, tenant_id uuid NOT NULL,
  to_user_id uuid, to_phone text, channel text NOT NULL,
  template_key text, body text NOT NULL, payload jsonb,
  status text NOT NULL DEFAULT 'Queued',      -- Queued|Sent|Delivered|Failed
  provider text, provider_ref text, cost numeric(18,0) DEFAULT 0,
  error text, created_at timestamptz NOT NULL DEFAULT now(), sent_at timestamptz
);
CREATE INDEX ON message(tenant_id, created_at DESC);

CREATE TABLE automation_rule (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  key text NOT NULL, event_type text NOT NULL,
  condition jsonb NOT NULL DEFAULT '{}'::jsonb,
  actions jsonb NOT NULL DEFAULT '[]'::jsonb,
  is_enabled boolean NOT NULL DEFAULT false,
  UNIQUE (tenant_id, key)
);

-- ---------- FILES / DOCS --------------------------------------------
CREATE TABLE stored_file (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  storage_key text NOT NULL, original_name text, content_type text,
  size_bytes bigint, sha256 text,
  uploaded_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE document (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL,
  owner_person_id uuid NOT NULL REFERENCES person(id),
  type text NOT NULL, file_id uuid NOT NULL REFERENCES stored_file(id),
  version int NOT NULL DEFAULT 1,
  issued_at date, expires_at date,
  status text NOT NULL DEFAULT 'Pending',   -- Pending|Verified|Rejected|Expired
  verified_by uuid, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON document(tenant_id, expires_at) WHERE expires_at IS NOT NULL;

-- ---------- SYNC ----------------------------------------------------
CREATE TABLE sync_command_log (
  command_id uuid PRIMARY KEY,              -- idempotency
  tenant_id uuid NOT NULL, user_id uuid NOT NULL, device_id text,
  type text NOT NULL, payload jsonb NOT NULL,
  result text NOT NULL,                     -- applied|duplicate|rejected|conflict
  error text, client_created_at timestamptz,
  received_at timestamptz NOT NULL DEFAULT now()
);

-- ---------- REGISTRATION FORM CONFIGURATION & APPLICATIONS (⭐) ------
CREATE TABLE registration_field_definition (
  id uuid PRIMARY KEY,
  tenant_id uuid NOT NULL REFERENCES tenant(id),
  field_key text NOT NULL,                    -- e.g. 'student.national_id', 'custom.camera_brand'
  section_key text NOT NULL DEFAULT 'student_basic', -- student_basic|guardian_info|educational|equipment|medical|custom|documents|consent
  field_type text NOT NULL DEFAULT 'text',    -- text|textarea|number|select|multiselect|checkbox|jalali_date|file|signature
  label_fa text NOT NULL,
  label_en text,
  placeholder_fa text,
  is_standard boolean NOT NULL DEFAULT false, -- true for built-in, false for tenant custom
  is_enabled boolean NOT NULL DEFAULT true,   -- whether field is shown in registration form
  is_required boolean NOT NULL DEFAULT false, -- mandatory validation rule
  sort_order int NOT NULL DEFAULT 0,
  options jsonb NOT NULL DEFAULT '[]'::jsonb, -- for select / multiselect choices
  validation_rules jsonb NOT NULL DEFAULT '{}'::jsonb, -- min_len, max_len, min_val, max_val, regex, etc.
  visibility_condition jsonb NOT NULL DEFAULT '{}'::jsonb, -- e.g. {"course_id": "xxx"}
  created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz,
  UNIQUE (tenant_id, field_key)
);
CREATE INDEX ON registration_field_definition(tenant_id, is_enabled, sort_order);

CREATE TABLE registration_application (
  id uuid PRIMARY KEY,
  tenant_id uuid NOT NULL REFERENCES tenant(id),
  application_number text NOT NULL,
  student_person_id uuid REFERENCES person(id),
  branch_id uuid REFERENCES branch(id),
  course_id uuid REFERENCES course(id),
  class_group_id uuid REFERENCES class_group(id),
  status text NOT NULL DEFAULT 'Draft',       -- Draft|PendingReview|PlacementRequired|Approved|Rejected|Cancelled
  custom_values jsonb NOT NULL DEFAULT '{}'::jsonb,
  total_amount numeric(18,0) NOT NULL DEFAULT 0,
  discount_amount numeric(18,0) NOT NULL DEFAULT 0,
  final_amount numeric(18,0) NOT NULL DEFAULT 0,
  invoice_id uuid REFERENCES invoice(id),
  signature_hash text,
  notes text,
  submitted_at timestamptz,
  reviewed_by uuid,
  reviewed_at timestamptz,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz,
  UNIQUE (tenant_id, application_number)
);
CREATE INDEX ON registration_application(tenant_id, status, created_at DESC);

CREATE TABLE registration_field_value (
  id bigserial PRIMARY KEY,
  tenant_id uuid NOT NULL REFERENCES tenant(id),
  application_id uuid NOT NULL REFERENCES registration_application(id),
  field_id uuid NOT NULL REFERENCES registration_field_definition(id),
  field_key text NOT NULL,
  value_text text,
  value_numeric numeric(18,4),
  value_json jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON registration_field_value(tenant_id, application_id);
CREATE INDEX ON registration_field_value(tenant_id, field_key);

-- =====================================================================
-- ROW LEVEL SECURITY — apply to EVERY tenant-scoped table
-- =====================================================================
DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.columns
           WHERE column_name = 'tenant_id' AND table_schema = 'public'
  LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY;', t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY;', t);
    EXECUTE format($f$CREATE POLICY tenant_isolation ON %I
      USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid
             OR current_setting('app.system_context', true) = 'on')
      WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid
             OR current_setting('app.system_context', true) = 'on');$f$, t);
  END LOOP;
END $$;
-- NOTE: the application DB role must NOT have BYPASSRLS (docker-compose: acadora_app, see db/init/02-app-role.sh).
-- Phase 2: empty app.tenant_id matches nothing; app.system_context='on' is set only by the API for system jobs
-- and reviewed anonymous cross-tenant lookups (the EF runtime applies the same policy text: DatabaseIsolation.PolicySql).
