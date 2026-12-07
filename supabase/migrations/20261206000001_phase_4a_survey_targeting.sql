-- ============================================================================
-- Phase 4A: Flexible Survey Targeting & Multi-Template Dispatch Support
-- ============================================================================
-- 1. Allow optional (nullable) trigger_after_sessions on survey_templates
--    so surveys can be manual-only or periodic every N sessions.
-- 2. Add target_type ('all' | 'course' | 'cohort'), target_course_id, and
--    target_cohort_id to public.survey_templates.
-- 3. Replace UNIQUE (enrollment_id, at_session_count) on survey_dispatches
--    with UNIQUE (enrollment_id, template_id, at_session_count) so multiple
--    templates can be dispatched to the same enrollment without silent drops.
-- 4. Update check_survey_dispatch() trigger to dispatch all matching active
--    periodic templates (cohort, course, or all) instead of only LIMIT 1.
-- 5. Add dispatch_survey(...) RPC with targeting support and update
--    dispatch_survey_to_all(uuid) to honor template targeting.
-- ============================================================================

BEGIN;

-- 1. Optional periodic trigger on survey_templates
ALTER TABLE public.survey_templates
  ALTER COLUMN trigger_after_sessions DROP NOT NULL,
  ALTER COLUMN trigger_after_sessions DROP DEFAULT;

ALTER TABLE public.survey_templates
  DROP CONSTRAINT IF EXISTS survey_templates_trigger_positive_check;

ALTER TABLE public.survey_templates
  ADD CONSTRAINT survey_templates_trigger_positive_check
  CHECK (trigger_after_sessions IS NULL OR trigger_after_sessions > 0);

-- 2. Targeting columns on survey_templates
ALTER TABLE public.survey_templates
  ADD COLUMN IF NOT EXISTS target_type text NOT NULL DEFAULT 'all',
  ADD COLUMN IF NOT EXISTS target_course_id uuid REFERENCES public.courses(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS target_cohort_id uuid REFERENCES public.cohorts(id) ON DELETE RESTRICT;

ALTER TABLE public.survey_templates
  DROP CONSTRAINT IF EXISTS survey_templates_target_type_check;

ALTER TABLE public.survey_templates
  ADD CONSTRAINT survey_templates_target_type_check
  CHECK (target_type IN ('all', 'course', 'cohort'));

ALTER TABLE public.survey_templates
  DROP CONSTRAINT IF EXISTS survey_templates_target_scope_check;

ALTER TABLE public.survey_templates
  ADD CONSTRAINT survey_templates_target_scope_check
  CHECK (
    (target_type = 'all' AND target_course_id IS NULL AND target_cohort_id IS NULL) OR
    (target_type = 'course' AND target_course_id IS NOT NULL AND target_cohort_id IS NULL) OR
    (target_type = 'cohort' AND target_cohort_id IS NOT NULL)
  );

CREATE INDEX IF NOT EXISTS idx_survey_templates_active_target
  ON public.survey_templates (is_active, target_type, target_course_id, target_cohort_id);

-- 3. Allow multiple templates per enrollment/session count on survey_dispatches
ALTER TABLE public.survey_dispatches
  DROP CONSTRAINT IF EXISTS survey_dispatches_enrollment_id_at_session_count_key;

ALTER TABLE public.survey_dispatches
  DROP CONSTRAINT IF EXISTS survey_dispatches_enrollment_template_session_key;

ALTER TABLE public.survey_dispatches
  ADD CONSTRAINT survey_dispatches_enrollment_template_session_key
  UNIQUE (enrollment_id, template_id, at_session_count);

-- 4. Update attendance trigger to match all active periodic templates for this enrollment
CREATE OR REPLACE FUNCTION public.check_survey_dispatch()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_enrollment_id  uuid;
  v_cohort_id      uuid;
  v_course_id      uuid;
  v_attended_count int;
  v_is_extra       boolean;
  v_tmpl           record;
BEGIN
  SELECT s.is_extra, e.id, c.id, c.course_id
  INTO v_is_extra, v_enrollment_id, v_cohort_id, v_course_id
  FROM public.enrollments e
  JOIN public.cohorts c  ON c.id = e.cohort_id
  JOIN public.sessions s ON s.cohort_id = c.id
  WHERE s.id = NEW.session_id
    AND e.trainee_id = NEW.trainee_id
    AND e.lifecycle_status <> 'withdrawn';

  IF v_enrollment_id IS NULL OR v_is_extra IS TRUE THEN
    RETURN NEW;
  END IF;

  SELECT COUNT(*) INTO v_attended_count
  FROM public.attendance a
  JOIN public.sessions s ON s.id = a.session_id
  JOIN public.cohorts c  ON c.id = s.cohort_id
  JOIN public.enrollments e ON e.cohort_id = c.id AND e.trainee_id = a.trainee_id
  WHERE e.id = v_enrollment_id
    AND s.is_extra IS NOT TRUE;

  IF v_attended_count <= 0 THEN
    RETURN NEW;
  END IF;

  FOR v_tmpl IN
    SELECT st.id, st.trigger_after_sessions
    FROM public.survey_templates st
    WHERE st.is_active = TRUE
      AND st.trigger_after_sessions IS NOT NULL
      AND st.trigger_after_sessions > 0
      AND (
        st.target_type = 'all'
        OR (st.target_type = 'course' AND st.target_course_id = v_course_id)
        OR (st.target_type = 'cohort' AND st.target_cohort_id = v_cohort_id)
      )
  LOOP
    IF (v_attended_count % v_tmpl.trigger_after_sessions = 0) THEN
      INSERT INTO public.survey_dispatches (enrollment_id, template_id, at_session_count)
      VALUES (v_enrollment_id, v_tmpl.id, v_attended_count)
      ON CONFLICT (enrollment_id, template_id, at_session_count) DO NOTHING;
    END IF;
  END LOOP;

  RETURN NEW;
END;
$function$;

-- 5. Targeted manual dispatch RPC (+ backward-compatible wrapper)
CREATE OR REPLACE FUNCTION public.dispatch_survey(
  p_template_id uuid,
  p_target_type text DEFAULT NULL,
  p_target_course_id uuid DEFAULT NULL,
  p_target_cohort_id uuid DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  v_tmpl          public.survey_templates%ROWTYPE;
  v_target_type   text;
  v_course_id     uuid;
  v_cohort_id     uuid;
  v_inserted_count integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.users
    WHERE id = auth.uid() AND role = 'admin' AND is_active = true
  ) THEN
    RAISE EXCEPTION 'غير مصرح: عملية إرسال الاستبيانات مخصصة لمدير النظام فقط';
  END IF;

  SELECT * INTO v_tmpl
  FROM public.survey_templates
  WHERE id = p_template_id;

  IF v_tmpl.id IS NULL THEN
    RAISE EXCEPTION 'قالب الاستبيان غير موجود';
  END IF;

  IF p_target_type IS NULL OR NULLIF(trim(p_target_type), '') IS NULL THEN
    v_target_type := v_tmpl.target_type;
    v_course_id := v_tmpl.target_course_id;
    v_cohort_id := v_tmpl.target_cohort_id;
  ELSE
    v_target_type := trim(p_target_type);
    v_course_id := p_target_course_id;
    v_cohort_id := p_target_cohort_id;
  END IF;

  IF v_target_type NOT IN ('all', 'course', 'cohort') THEN
    RAISE EXCEPTION 'نوع الاستهداف غير صالح';
  END IF;

  IF v_target_type = 'course' AND v_course_id IS NULL THEN
    RAISE EXCEPTION 'يرجى تحديد الدورة المستهدفة';
  END IF;

  IF v_target_type = 'cohort' AND v_cohort_id IS NULL THEN
    RAISE EXCEPTION 'يرجى تحديد الفوج المستهدف';
  END IF;

  WITH inserted AS (
    INSERT INTO public.survey_dispatches (enrollment_id, template_id, at_session_count)
    SELECT e.id, p_template_id, 0
    FROM public.enrollments e
    JOIN public.cohorts c ON c.id = e.cohort_id
    WHERE e.lifecycle_status <> 'withdrawn'
      AND (
        v_target_type = 'all'
        OR (v_target_type = 'course' AND c.course_id = v_course_id)
        OR (v_target_type = 'cohort' AND e.cohort_id = v_cohort_id)
      )
    ON CONFLICT (enrollment_id, template_id, at_session_count) DO NOTHING
    RETURNING 1
  )
  SELECT count(*) INTO v_inserted_count FROM inserted;

  RETURN v_inserted_count;
END;
$$;

REVOKE ALL ON FUNCTION public.dispatch_survey(uuid, text, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_survey(uuid, text, uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.dispatch_survey_to_all(p_template_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
BEGIN
  RETURN public.dispatch_survey(p_template_id, NULL, NULL, NULL);
END;
$$;

REVOKE ALL ON FUNCTION public.dispatch_survey_to_all(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_survey_to_all(uuid) TO authenticated, service_role;

COMMIT;
