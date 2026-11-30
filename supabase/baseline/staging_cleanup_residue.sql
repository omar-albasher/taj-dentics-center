-- ═══════════════════════════════════════════════════════════════════════
-- Staging — Verify & Purge Run 1 Residue (17ddb3cb)
-- ═══════════════════════════════════════════════════════════════════════
\pset pager off

-- 1. Read-only verification of residue
BEGIN TRANSACTION READ ONLY;
SET LOCAL search_path = public, auth, pg_temp;

SELECT 
    (SELECT count(*) FROM public.users WHERE id = '17ddb3cb-0c05-4c18-b638-3fd985996e3e') AS old_orphan_user,
    (SELECT count(*) FROM public.audit_log WHERE performed_by = '17ddb3cb-0c05-4c18-b638-3fd985996e3e') AS old_audit_rows;

-- Any public users without auth row on staging:
SELECT u.id, u.email, u.role 
FROM public.users u
WHERE NOT EXISTS (SELECT 1 FROM auth.users a WHERE a.id = u.id);

ROLLBACK;

-- 2. Idempotent cleanup if present
BEGIN;
DELETE FROM public.audit_log WHERE performed_by = '17ddb3cb-0c05-4c18-b638-3fd985996e3e';
DELETE FROM public.users WHERE id = '17ddb3cb-0c05-4c18-b638-3fd985996e3e';

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.users WHERE id = '17ddb3cb-0c05-4c18-b638-3fd985996e3e') THEN 
    RAISE EXCEPTION 'users residue still exists'; 
  END IF;
  IF EXISTS (SELECT 1 FROM public.audit_log WHERE performed_by = '17ddb3cb-0c05-4c18-b638-3fd985996e3e') THEN 
    RAISE EXCEPTION 'audit residue still exists'; 
  END IF;
  RAISE NOTICE 'STAGING_QA_RESIDUE_CLEARED';
END $$;

COMMIT;

-- 3. Final post-cleanup verification
BEGIN TRANSACTION READ ONLY;
SELECT count(*) AS residual_orphans
FROM public.users u
WHERE NOT EXISTS (SELECT 1 FROM auth.users a WHERE a.id = u.id);
ROLLBACK;
