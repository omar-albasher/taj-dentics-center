\pset pager off
BEGIN TRANSACTION READ ONLY;
SET LOCAL search_path = public, auth, pg_temp;

SELECT
 (SELECT count(*) FROM public.users u LEFT JOIN auth.users a ON a.id=u.id WHERE a.id IS NULL) AS public_without_auth,
 (SELECT count(*) FROM auth.users a LEFT JOIN public.users u ON u.id=a.id WHERE u.id IS NULL) AS auth_without_public,
 (SELECT count(*) FROM public.users u WHERE u.role='trainee'
    AND NOT EXISTS (SELECT 1 FROM public.trainees t WHERE t.user_id=u.id)) AS trainee_user_without_profile,
 (SELECT count(*) FROM public.trainees t
    WHERE NOT EXISTS (SELECT 1 FROM public.users u WHERE u.id=t.user_id)) AS profile_without_user,
 (SELECT count(*) FROM auth.identities i LEFT JOIN auth.users u ON u.id::text=i.user_id::text WHERE u.id IS NULL) AS orphan_identities,
 (SELECT count(*) FROM auth.sessions s LEFT JOIN auth.users u ON u.id::text=s.user_id::text WHERE u.id IS NULL) AS orphan_sessions,
 (SELECT count(*) FROM auth.refresh_tokens r LEFT JOIN auth.users u ON u.id::text=r.user_id::text WHERE u.id IS NULL) AS orphan_refresh_tokens,
 (SELECT count(*) FROM (SELECT lower(email) FROM auth.users GROUP BY 1 HAVING count(*)>1) d) AS duplicate_auth_emails,
 (SELECT count(*) FROM (SELECT provider, provider_id FROM auth.identities GROUP BY 1,2 HAVING count(*)>1) d) AS duplicate_identities;

SELECT a.id, left(a.email,1)||'***@'||split_part(a.email,'@',2) AS masked_email,
       a.created_at, a.last_sign_in_at,
       to_jsonb(a)->>'banned_until' AS banned_until,
       to_jsonb(a)->>'deleted_at'   AS deleted_at
FROM auth.users a LEFT JOIN public.users u ON u.id=a.id
WHERE u.id IS NULL;

SELECT count(*) AS flagged, count(*) FILTER (WHERE password_fingerprint IS NULL) AS flagged_no_fp
FROM public.users WHERE must_change_password;

ROLLBACK;
