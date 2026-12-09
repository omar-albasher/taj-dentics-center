-- ============================================================================
-- Phase 2.1 — Trainer & Non-Login Staff Profiles + Cohort Trainer Assignment
-- ============================================================================
-- 1. Allow public.users rows without auth/login accounts (has_login = false,
--    email NULL) strictly for 'trainer' and 'staff' roles, while enforcing
--    has_login = true + non-empty email for 'admin', 'reception', 'trainee'.
-- 2. Add admin-only RPC assign_cohort_trainer(p_cohort_id, p_trainer_id) to
--    reassign a cohort's trainer safely and refresh its rate snapshot when no
--    paid trainer dues exist.
-- ============================================================================

BEGIN;

-- 1. Non-login profile support on public.users
ALTER TABLE public.users
  ALTER COLUMN email DROP NOT NULL;

ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS has_login boolean NOT NULL DEFAULT true;

UPDATE public.users
SET has_login = false
WHERE email IS NULL;

ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_login_email_check;

ALTER TABLE public.users
  ADD CONSTRAINT users_login_email_check
  CHECK ((has_login = false) OR (email IS NOT NULL AND length(trim(email)) > 0));

ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_no_login_role_check;

ALTER TABLE public.users
  ADD CONSTRAINT users_no_login_role_check
  CHECK ((has_login = true) OR (role IN ('trainer', 'staff')));

-- 2. Admin RPC to assign/reassign an active trainer ONLY before a cohort starts
CREATE OR REPLACE FUNCTION public.assign_cohort_trainer(
  p_cohort_id uuid,
  p_trainer_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  v_cohort    public.cohorts%ROWTYPE;
  v_on        date;
  v_rate      numeric(5,2);
  v_agreement uuid;
BEGIN
  PERFORM public.fn_c3_require_admin();

  SELECT * INTO v_cohort
  FROM public.cohorts
  WHERE id = p_cohort_id
  FOR UPDATE;

  IF v_cohort.id IS NULL THEN
    RAISE EXCEPTION 'المجموعة غير موجودة';
  END IF;

  IF NOT v_cohort.is_active THEN
    RAISE EXCEPTION 'لا يمكن تغيير مدرب مجموعة موقوفة';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.users u
    WHERE u.id = p_trainer_id
      AND u.role = 'trainer'
      AND u.is_active = true
  ) THEN
    RAISE EXCEPTION 'المدرب المحدد غير موجود أو غير نشط';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.sessions s
    WHERE s.cohort_id = p_cohort_id
      AND (s.status <> 'scheduled' OR s.opened_at IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'لا يمكن تغيير مدرب مجموعة بعد بدئها؛ أوقف المجموعة وابدأ مجموعة جديدة للمدرب الجديد';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.payments p
    JOIN public.enrollments e ON e.id = p.enrollment_id
    WHERE e.cohort_id = p_cohort_id
  ) THEN
    RAISE EXCEPTION 'لا يمكن تغيير مدرب مجموعة بعد تسجيل دفعات مالية؛ أوقف المجموعة وابدأ مجموعة جديدة للمدرب الجديد';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.trainer_dues d
    WHERE d.cohort_id = p_cohort_id
      AND d.status IN ('pending', 'paid')
  ) THEN
    RAISE EXCEPTION 'لا يمكن تغيير مدرب مجموعة صدرت لها مستحقات مدربين؛ أوقف المجموعة وابدأ مجموعة جديدة للمدرب الجديد';
  END IF;

  UPDATE public.cohorts
  SET trainer_id = p_trainer_id
  WHERE id = p_cohort_id;

  v_on := COALESCE(v_cohort.starts_at, CURRENT_DATE);

  SELECT a.rate_percent, a.id
  INTO v_rate, v_agreement
  FROM public.trainer_compensation_agreements a
  WHERE a.trainer_id = p_trainer_id
    AND a.course_id = v_cohort.course_id
    AND a.effective_from <= v_on
    AND (a.effective_to IS NULL OR a.effective_to >= v_on)
  ORDER BY a.effective_from DESC
  LIMIT 1;

  IF v_rate IS NOT NULL THEN
    INSERT INTO public.cohort_trainer_rate_snapshots
      (cohort_id, trainer_id, course_id, rate_percent, agreement_id, locked_on, locked_at)
    VALUES
      (p_cohort_id, p_trainer_id, v_cohort.course_id, v_rate, v_agreement, v_on, now())
    ON CONFLICT (cohort_id) DO UPDATE
      SET trainer_id   = EXCLUDED.trainer_id,
          rate_percent = EXCLUDED.rate_percent,
          agreement_id = EXCLUDED.agreement_id,
          locked_on    = EXCLUDED.locked_on,
          locked_at    = now();
  ELSE
    DELETE FROM public.cohort_trainer_rate_snapshots
    WHERE cohort_id = p_cohort_id;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.assign_cohort_trainer(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_cohort_trainer(uuid, uuid) TO authenticated, service_role;

COMMIT;
