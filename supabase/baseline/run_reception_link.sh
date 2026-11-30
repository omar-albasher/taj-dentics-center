#!/usr/bin/env bash
set -euo pipefail

: "${PROD_DB_URL:?PROD_DB_URL is required}"

# Ensure Supabase pooler connection uses port 6543 (port 5432 is rejected by pooler)
if [[ "$PROD_DB_URL" == *"pooler.supabase.com"* ]]; then
  if [[ "$PROD_DB_URL" == *":5432"* ]]; then
    PROD_DB_URL="${PROD_DB_URL/:5432/:6543}"
  elif [[ "$PROD_DB_URL" != *":6543"* ]]; then
    PROD_DB_URL="${PROD_DB_URL/pooler.supabase.com\//pooler.supabase.com:6543\/}"
  fi
fi

# Auto-detect psql in standard PostgreSQL installation paths on Windows if not in PATH
if ! command -v psql >/dev/null 2>&1; then
  for psql_dir in "/c/Program Files/PostgreSQL/17/bin" "/c/Program Files/PostgreSQL/16/bin" "/c/Program Files/PostgreSQL/15/bin"; do
    if [ -d "$psql_dir" ]; then
      export PATH="$psql_dir:$PATH"
      break
    fi
  done
fi

if ! command -v psql >/dev/null 2>&1; then
  echo "ERROR: psql command not found in PATH or C:\Program Files\PostgreSQL"
  exit 127
fi

TARGET_SQL="supabase/baseline/production_link_reception_user.sql"
EXPECTED_SHA="c857dffe4678d19b546acdff34fd54832ae788495d9e322627657ec910358bba"

echo "=== PHASE: RECEPTION USER LINK (PRODUCTION) ==="
echo "timestamp : $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "psql bin  : $(command -v psql)"
echo "target sql: ${TARGET_SQL}"

ACTUAL_SHA="$(sha256sum "${TARGET_SQL}" | awk '{print $1}')"
echo "sha256    : ${ACTUAL_SHA}"

if [ "${ACTUAL_SHA}" != "${EXPECTED_SHA}" ]; then
  echo "ERROR: Target SQL SHA256 mismatch! Expected ${EXPECTED_SHA}, got ${ACTUAL_SHA}"
  exit 1
fi

echo ""
echo "--- STEP 1: IDENTITY & PRE-CHECK ---"
psql "${PROD_DB_URL}" -X -v ON_ERROR_STOP=1 << 'EOF'
\pset pager off
SELECT current_database(), current_user, inet_server_addr(), now();
SELECT
  (SELECT count(*) FROM public.users u LEFT JOIN auth.users a ON a.id=u.id WHERE a.id IS NULL) AS public_without_auth,
  (SELECT count(*) FROM auth.users a LEFT JOIN public.users u ON u.id=a.id WHERE u.id IS NULL) AS auth_without_public,
  (SELECT count(*) FROM public.users) AS total_public_users,
  (SELECT count(*) FROM auth.users) AS total_auth_users;
EOF

echo ""
echo "--- STEP 2: EXECUTE MIGRATION ---"
psql "${PROD_DB_URL}" -X -v ON_ERROR_STOP=1 -f "${TARGET_SQL}"

echo ""
echo "--- STEP 3: POST-CHECK BIDIRECTIONAL VERIFICATION ---"
psql "${PROD_DB_URL}" -X -v ON_ERROR_STOP=1 -f supabase/baseline/production_final_bidirectional_verify.sql

echo ""
echo "=== RECEPTION LINK FINISHED ==="
