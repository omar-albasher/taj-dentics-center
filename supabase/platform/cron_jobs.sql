-- ============================================================================
-- Platform Artifact: Scheduled Jobs (pg_cron) (#47)
-- ============================================================================

-- Ensure pg_cron extension is available
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;

-- Clear any existing schedules matching these commands before re-registering
-- (prevents duplicate jobs when historical names differ from unified names)
DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT jobid
    FROM cron.job
    WHERE command ILIKE '%auto_open_close_sessions%'
       OR command ILIKE '%enqueue_session_reminders%'
       OR command ILIKE '%dispatch_push_batch%'
       OR command ILIKE '%expire_waitlist_notifications%'
       OR command ILIKE '%enqueue_payment_reminders%'
  LOOP
    PERFORM cron.unschedule(r.jobid);
  END LOOP;
END $$;

-- 1. Auto open and close sessions (runs every 2 minutes)
SELECT cron.schedule(
  'taj_auto_open_close_sessions',
  '*/2 * * * *',
  'SELECT public.auto_open_close_sessions(false);'
);

-- 2. Enqueue session reminders (runs every 5 minutes)
SELECT cron.schedule(
  'taj_push_session_reminders',
  '*/5 * * * *',
  'SELECT public.enqueue_session_reminders();'
);

-- 3. Dispatch push batch (runs every minute)
SELECT cron.schedule(
  'taj_push_send_batch',
  '* * * * *',
  'SELECT public.dispatch_push_batch();'
);

-- 4. Expire waitlist notifications (runs every 15 minutes)
SELECT cron.schedule(
  'taj_waitlist_expiry',
  '*/15 * * * *',
  'SELECT public.expire_waitlist_notifications();'
);

-- 5. Enqueue payment reminders (runs every Sunday at 07:00 UTC)
SELECT cron.schedule(
  'taj_push_payment_reminders',
  '0 7 * * 0',
  'SELECT public.enqueue_payment_reminders();'
);
