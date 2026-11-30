-- ═══════════════════════════════════════════════════════════════════════
-- Production — Link Reception User to public.users (Hardened Fail-Closed)
-- ═══════════════════════════════════════════════════════════════════════
\pset pager off
BEGIN;
SET LOCAL search_path = public, auth, pg_temp;

DO $$
DECLARE 
  v_email text; 
  v_cnt integer;
BEGIN
  -- 1. Assert auth.users row exists
  SELECT email INTO v_email FROM auth.users
   WHERE id = 'b8f53cea-fb26-4ecf-83ea-5a3d8910b470';
  IF v_email IS NULL THEN 
    RAISE EXCEPTION 'Reception auth row missing'; 
  END IF;

  -- 2. Assert email exact match
  IF lower(v_email) <> 'reception@tajdentics.com' THEN
    RAISE EXCEPTION 'Auth email mismatch: %', v_email; 
  END IF;

  -- 3. Assert no pre-existing row in public.users
  SELECT count(*) INTO v_cnt FROM public.users
   WHERE id = 'b8f53cea-fb26-4ecf-83ea-5a3d8910b470'
      OR lower(email) = 'reception@tajdentics.com';
  IF v_cnt > 0 THEN 
    RAISE EXCEPTION 'Reception public row already exists — abort'; 
  END IF;

  -- 4. Insert reception profile with NULL phone (clean data)
  INSERT INTO public.users (
    id, email, role, full_name, phone, is_active, created_at, must_change_password
  ) VALUES (
    'b8f53cea-fb26-4ecf-83ea-5a3d8910b470',
    'reception@tajdentics.com',
    'reception',
    'موظف الاستقبال',
    NULL,
    true,
    '2026-11-21 11:51:31.890562+00',
    false
  );

  -- 5. Fail-closed post-check
  IF (SELECT count(*) FROM public.users
       WHERE id = 'b8f53cea-fb26-4ecf-83ea-5a3d8910b470' AND role = 'reception') <> 1 THEN
    RAISE EXCEPTION 'Insert verification failed'; 
  END IF;

  RAISE NOTICE 'RECEPTION_LINK_SUCCESS';
END $$;

COMMIT;
