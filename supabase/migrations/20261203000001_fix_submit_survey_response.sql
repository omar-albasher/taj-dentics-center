-- ============================================================================
-- Fix submit_survey_response (42703: column "answered_at" does not exist)
-- ============================================================================
-- public.survey_dispatches defines (id, enrollment_id, template_id,
-- at_session_count, status, dispatched_at, read_at) with no answered_at column;
-- response submission timestamp lives on survey_responses.submitted_at.
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.submit_survey_response(
  p_dispatch_id uuid,
  p_answers jsonb
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  v_dispatch uuid;
BEGIN
  SELECT sd.id INTO v_dispatch
  FROM public.survey_dispatches sd
  JOIN public.enrollments e ON e.id = sd.enrollment_id
  JOIN public.trainees t ON t.id = e.trainee_id
  WHERE sd.id = p_dispatch_id
    AND t.user_id = auth.uid();

  IF v_dispatch IS NULL THEN
    RAISE EXCEPTION 'غير مصرح: هذا الاستبيان غير مخصص لك أو انتهت صلاحيته';
  END IF;

  INSERT INTO public.survey_responses (dispatch_id, answers)
  VALUES (p_dispatch_id, p_answers)
  ON CONFLICT (dispatch_id) DO UPDATE
    SET answers = EXCLUDED.answers;

  UPDATE public.survey_dispatches
  SET status = 'answered',
      read_at = COALESCE(read_at, NOW())
  WHERE id = p_dispatch_id;
END;
$$;

REVOKE ALL ON FUNCTION public.submit_survey_response(uuid, jsonb) FROM PUBLIC;
GRANT ALL ON FUNCTION public.submit_survey_response(uuid, jsonb) TO authenticated;
GRANT ALL ON FUNCTION public.submit_survey_response(uuid, jsonb) TO service_role;

COMMIT;
