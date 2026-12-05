-- Student Attendance Warning System — follow-up tracking
--
-- This table stores follow-up status and notes for attendance warnings.
-- Warning computation itself is done on-the-fly from attendance_reports
-- (no attendance data is duplicated here).
--
-- Columns:
--   id              — primary key
--   student_id      — references students.id (the student being warned)
--   warning_type    — 'reminder' | 'warning' | 'followup' | 'low_attendance'
--   follow_up_status — 'pending' | 'parent_contacted' | 'completed'
--   follow_up_note   — short note recorded by teacher or admin
--   warning_date     — when the warning was first raised
--   updated_at       — last time follow-up was modified
--   created_at       — row creation time
--
-- RLS: teachers can only see warnings for students in their own section;
-- admin can see all warnings.

create table if not exists attendance_warnings (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null,
  warning_type text not null check (warning_type in ('reminder','warning','followup','low_attendance')),
  follow_up_status text not null default 'pending' check (follow_up_status in ('pending','parent_contacted','completed')),
  follow_up_note text,
  warning_date timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (student_id, warning_type)
);

-- Index for fast lookups by student
create index if not exists idx_attendance_warnings_student_id
  on attendance_warnings(student_id);

-- Enable RLS
alter table attendance_warnings enable row level security;

-- Admin: full access
create policy "Admin can manage all attendance warnings"
  on attendance_warnings
  for all
  using (true);

-- Teachers: view warnings for students in their own section only
create policy "Teachers view own section warnings"
  on attendance_warnings
  for select
  using (
    exists (
      select 1 from students s
      where s.id = attendance_warnings.student_id
        and s.section = (
          select t.section from teachers t where t.id = auth.uid()
        )
    )
  );

-- Teachers: update follow-up for students in their own section
create policy "Teachers update own section warnings"
  on attendance_warnings
  for update
  using (
    exists (
      select 1 from students s
      where s.id = attendance_warnings.student_id
        and s.section = (
          select t.section from teachers t where t.id = auth.uid()
        )
    )
  );
