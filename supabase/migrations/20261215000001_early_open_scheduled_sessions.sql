-- ============================================================================
-- Migration: 20261215000001_early_open_scheduled_sessions.sql
-- Description: Auto-open scheduled sessions 10 minutes before scheduled_at,
--              while anchoring auto-close to GREATEST(opened_at, scheduled_at)
--              so early-opened sessions remain open for the full
--              duration_minutes past scheduled_at.
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.auto_open_close_sessions(p_dry_run boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_opened_count INT := 0;
  v_closed_count INT := 0;
  v_missed_count INT := 0;
  v_opened_ids UUID[] := '{}';
  v_closed_ids UUID[] := '{}';
  v_missed_ids UUID[] := '{}';
BEGIN
  -- A. الفتح التلقائي (قبل الموعد المجدول بـ 10 دقائق وحتى 60 دقيقة بعده)
  SELECT COALESCE(array_agg(id), '{}') INTO v_opened_ids
  FROM public.sessions
  WHERE status = 'scheduled'
    AND scheduled_at <= now() + interval '10 minutes'
    AND scheduled_at > now() - interval '60 minutes';

  v_opened_count := cardinality(v_opened_ids);

  IF NOT p_dry_run AND v_opened_count > 0 THEN
    UPDATE public.sessions
    SET status = 'open',
        qr_token = gen_random_uuid(),
        opened_at = now(),
        opened_by = NULL
    WHERE id = ANY(v_opened_ids)
      AND status = 'scheduled';
  END IF;

  -- B. الإغلاق التلقائي (احتساب المدة من الموعد المجدول إذا فُتحت مبكراً، أو من وقت الفتح إذا تأخرت)
  SELECT COALESCE(array_agg(id), '{}') INTO v_closed_ids
  FROM public.sessions
  WHERE status = 'open'
    AND opened_at IS NOT NULL
    AND (
      GREATEST(opened_at, COALESCE(scheduled_at, opened_at))
      + make_interval(mins => duration_minutes)
    ) <= now();

  v_closed_count := cardinality(v_closed_ids);

  IF NOT p_dry_run AND v_closed_count > 0 THEN
    UPDATE public.sessions
    SET status = 'closed',
        closed_at = now()
    WHERE id = ANY(v_closed_ids)
      AND status = 'open';
  END IF;

  -- C. معالجة الجلسات المهجورة (Scheduled -> Missed بعد ساعتين)
  SELECT COALESCE(array_agg(id), '{}') INTO v_missed_ids
  FROM public.sessions
  WHERE status = 'scheduled'
    AND scheduled_at <= now() - interval '120 minutes';

  v_missed_count := cardinality(v_missed_ids);

  IF NOT p_dry_run AND v_missed_count > 0 THEN
    UPDATE public.sessions
    SET status = 'missed'
    WHERE id = ANY(v_missed_ids)
      AND status = 'scheduled';
  END IF;

  -- D. تسجيل نبض التشغيل
  INSERT INTO public.cron_job_log (
    job_name,
    opened_sessions_count,
    closed_sessions_count,
    missed_sessions_count,
    details,
    status
  ) VALUES (
    CASE WHEN p_dry_run THEN 'auto_sessions_dry_run' ELSE 'auto_sessions_live' END,
    v_opened_count,
    v_closed_count,
    v_missed_count,
    jsonb_build_object(
      'dry_run', p_dry_run,
      'opened_ids', v_opened_ids,
      'closed_ids', v_closed_ids,
      'missed_ids', v_missed_ids
    ),
    'success'
  );

  RETURN jsonb_build_object(
    'success', true,
    'opened_count', v_opened_count,
    'closed_count', v_closed_count,
    'missed_count', v_missed_count
  );
END;
$$;

REVOKE ALL ON FUNCTION public.auto_open_close_sessions(boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.auto_open_close_sessions(boolean) TO authenticated, service_role;

COMMIT;
