-- ============================================================================
-- Unify auto_open_close_sessions pg_cron schedule
-- ============================================================================
-- Production accumulated two active schedules running the same command:
--   * taj_auto_sessions_check      (*/2 * * * *)
--   * taj_auto_open_close_sessions (*/5 * * * *)
-- Unschedule by matching command (so historical job names like
-- taj_auto_sessions_check are always removed) and register one unified
-- */2 * * * * job. No EXCEPTION WHEN OTHERS swallow so errors fail loudly.
-- ============================================================================

BEGIN;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT jobid
    FROM cron.job
    WHERE command ILIKE '%auto_open_close_sessions%'
  LOOP
    PERFORM cron.unschedule(r.jobid);
  END LOOP;
END $$;

SELECT cron.schedule(
  'taj_auto_open_close_sessions',
  '*/2 * * * *',
  'SELECT public.auto_open_close_sessions(false);'
);

COMMIT;
