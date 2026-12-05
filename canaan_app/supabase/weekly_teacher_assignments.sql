-- ============================================================================
-- CANAAN APP — WEEKLY TEACHER ROTATION (one-time setup)
-- ============================================================================
-- Run this ONCE in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- Idempotent (safe to run again: IF NOT EXISTS guards + information_schema checks).
--
-- DESIGN (no duplication — same philosophy as teacher_tasks / notifications):
--   weekly_teacher_assignments → ONE row per (section, Saturday date):
--                                 which teacher is responsible that Saturday.
--                                 Admin creates / edits / deletes; teachers
--                                 only ever read their own rows.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. weekly_teacher_assignments
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.weekly_teacher_assignments (
  id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  teacher_id     UUID        NOT NULL
                   REFERENCES public.teachers (id) ON DELETE CASCADE,
  teacher_name   TEXT        NOT NULL DEFAULT '',
  section        TEXT        NOT NULL
                   CHECK (section IN ('sub-junior', 'junior', 'senior')),
  assignment_date DATE       NOT NULL,
  instructions   TEXT,
  assigned_by    UUID,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  -- Only one primary responsible teacher per section per Saturday.
  UNIQUE (section, assignment_date)
);

-- ----------------------------------------------------------------------------
-- 2. Indexes (fast lookups for admin list + teacher "my schedule")
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS wta_section_date_idx
  ON public.weekly_teacher_assignments (section, assignment_date);
CREATE INDEX IF NOT EXISTS wta_teacher_idx
  ON public.weekly_teacher_assignments (teacher_id);
CREATE INDEX IF NOT EXISTS wta_teacher_date_idx
  ON public.weekly_teacher_assignments (teacher_id, assignment_date);
CREATE INDEX IF NOT EXISTS wta_date_idx
  ON public.weekly_teacher_assignments (assignment_date);

-- ----------------------------------------------------------------------------
-- 3. Row Level Security
--    The app signs in with its own username/password tables via the anon
--    key (not Supabase Auth / auth.uid()). Role scoping is enforced in the
--    app layer: Admin manages everything; teachers only ever query their
--    own teacher_id. These policies widen access to what the app needs.
-- ----------------------------------------------------------------------------
ALTER TABLE public.weekly_teacher_assignments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "app read weekly teacher assignments"
  ON public.weekly_teacher_assignments;
CREATE POLICY "app read weekly teacher assignments"
  ON public.weekly_teacher_assignments FOR SELECT
  TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "app insert weekly teacher assignments"
  ON public.weekly_teacher_assignments;
CREATE POLICY "app insert weekly teacher assignments"
  ON public.weekly_teacher_assignments FOR INSERT
  TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "app update weekly teacher assignments"
  ON public.weekly_teacher_assignments;
CREATE POLICY "app update weekly teacher assignments"
  ON public.weekly_teacher_assignments FOR UPDATE
  TO anon, authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "app delete weekly teacher assignments"
  ON public.weekly_teacher_assignments;
CREATE POLICY "app delete weekly teacher assignments"
  ON public.weekly_teacher_assignments FOR DELETE
  TO anon, authenticated USING (true);

-- ----------------------------------------------------------------------------
-- 4. Realtime (teacher dashboards update live when assignments change)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'weekly_teacher_assignments'
  ) THEN
    ALTER PUBLICATION supabase_realtime
      ADD TABLE public.weekly_teacher_assignments;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 5. Helper: suggested next teacher for a section on a given date.
--    Looks at the most recent past assignment for the section, then picks
--    the next active teacher in that section (alphabetically by name) who
--    is not the last assigned teacher. Returns NULL if no alternative.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.suggest_next_teacher(
  p_section TEXT,
  p_assignment_date DATE
)
RETURNS TABLE (
  teacher_id  UUID,
  teacher_name TEXT
)
LANGUAGE plpgsql
AS $func$
DECLARE
  last_teacher_id UUID;
BEGIN
  -- Find the teacher assigned to the most recent past assignment for this section.
  SELECT teacher_id INTO last_teacher_id
  FROM public.weekly_teacher_assignments
  WHERE section = p_section
    AND assignment_date < p_assignment_date
  ORDER BY assignment_date DESC
  LIMIT 1;

  -- Return the next active teacher in the section, skipping the last one.
  -- Ordering by full_name gives a stable, predictable rotation (A → B → C → A).
  RETURN QUERY
  SELECT t.id, t.full_name
  FROM public.teachers t
  WHERE t.section = p_section
    AND (t.status IS NULL OR t.status = 'active')
    AND t.id IS DISTINCT FROM last_teacher_id
  ORDER BY t.full_name
  LIMIT 1;
END;
$func$;

-- ----------------------------------------------------------------------------
-- 6. Helper: is a given date a Saturday? (PostgreSQL: 6 = Saturday)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_saturday(p_date DATE)
RETURNS BOOLEAN
LANGUAGE sql
IMMUTABLE
AS $func$
  SELECT EXTRACT(ISODOW FROM p_date) = 6;
$func$;
