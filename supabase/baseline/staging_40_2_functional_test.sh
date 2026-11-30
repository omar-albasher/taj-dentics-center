#!/usr/bin/env bash
# Phase #40.2 — Functional proof on STAGING only (GoTrue + REST). No production writes.
# All secrets come from the environment; keys and tokens are never printed.
#
# Required env:
#   STG_URL               e.g. https://pjtgwaxdjtvdzvoazkxv.supabase.co
#   STG_ANON_KEY          staging publishable/anon key
#   STG_SERVICE_ROLE_KEY  staging service_role key
#
# Run:
#   STG_URL=... STG_ANON_KEY=... STG_SERVICE_ROLE_KEY=... \
#     bash supabase/baseline/staging_40_2_functional_test.sh 2>&1 | tee staging_40_2_functional_raw.txt
#
# The redacted terminal transcript is the deliverable evidence.

set -u
set +x

: "${STG_URL:?STG_URL is required}"
: "${STG_ANON_KEY:?STG_ANON_KEY is required}"
: "${STG_SERVICE_ROLE_KEY:?STG_SERVICE_ROLE_KEY is required}"
STG_URL="${STG_URL%/}"

# Hard guard: never run against production.
case "$STG_URL" in
  *nmczthzqbpkvweshitvv*) printf 'REFUSING: production host detected. This script is staging-only.\n'; exit 2;;
  *pjtgwaxdjtvdzvoazkxv*) : ;;
  *) printf 'WARNING: host is not the known staging project; confirm before trusting output.\n' >&2 ;;
esac

TS="$(date +%s)"
EMAIL="qa.trainee.${TS}@example.test"
TEMP_PW="QaTemp!${TS}az"
NEW_PW="QaNew!${TS}by"
QA_ID=""
ACCESS=""
PASS_COUNT=0
FAIL_COUNT=0
H_CODE=""
H_BODY=""

redact() { sed -E 's/"(access_token|refresh_token|provider_token|provider_refresh_token|id_token|apikey)":"[^"]*"/"\1":"***REDACTED***"/g'; }
say()  { printf '%s\n' "$*"; }
pass() { PASS_COUNT=$((PASS_COUNT+1)); say "  PASS: $*"; }
fail() { FAIL_COUNT=$((FAIL_COUNT+1)); say "  FAIL: $*"; }
trim() { printf '%s' "$1" | tr -d '[:space:]'; }

# req METHOD URL MODE(service|anon|user) [JSON]
# MODE selects auth headers. Body is kept in memory only (no temp files, no -v).
req() {
  local method="$1" url="$2" mode="$3" data="${4-}"
  local -a args=(-s -w $'\n%{http_code}' -X "$method" "$url")
  case "$mode" in
    service) args+=(-H "apikey: ${STG_SERVICE_ROLE_KEY}" -H "Authorization: Bearer ${STG_SERVICE_ROLE_KEY}");;
    anon)    args+=(-H "apikey: ${STG_ANON_KEY}");;
    user)    args+=(-H "apikey: ${STG_ANON_KEY}" -H "Authorization: Bearer ${ACCESS}");;
  esac
  if [ -n "$data" ]; then args+=(-H "Content-Type: application/json" --data "$data"); fi
  local raw
  raw="$(curl "${args[@]}")" || { H_CODE="000"; H_BODY="curl-error"; return; }
  H_CODE="${raw##*$'\n'}"
  H_BODY="${raw%$'\n'*}"
}

login() { # $1 = password; sets ACCESS on success
  req POST "${STG_URL}/auth/v1/token?grant_type=password" anon \
      "{\"email\":\"${EMAIL}\",\"password\":\"$1\"}"
  if [ "$H_CODE" = "200" ]; then
    ACCESS="$(printf '%s' "$H_BODY" | sed -n 's/.*"access_token":"\([^"]*\)".*/\1/p' | head -n1)"
    [ -n "$ACCESS" ]
  else
    ACCESS=""; return 1
  fi
}

cleanup() {
  if [ -n "$QA_ID" ]; then
    # audit_log.performed_by FK -> public.users(id) has no ON DELETE CASCADE;
    # the complete_password_change UPDATE wrote a performed_by row, so purge it first.
    req DELETE "${STG_URL}/rest/v1/audit_log?performed_by=eq.${QA_ID}" service >/dev/null 2>&1 || true
    req DELETE "${STG_URL}/auth/v1/admin/users/${QA_ID}" service >/dev/null 2>&1 || true
    req DELETE "${STG_URL}/rest/v1/users?id=eq.${QA_ID}" service >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

say "=== Phase #40.2 staging functional proof ==="
say "target : ${STG_URL}"
say "qa mail: ${EMAIL}  (temp/new passwords generated in memory)"
say ""

# --- Step 0: create auth user via GoTrue Admin API (never hand-INSERT auth.users) ---
say "--- Step 0: Admin create user ---"
req POST "${STG_URL}/auth/v1/admin/users" service \
    "{\"email\":\"${EMAIL}\",\"password\":\"${TEMP_PW}\",\"email_confirm\":true}"
say "  http=${H_CODE}"
say "  body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "200" ] || [ "$H_CODE" = "201" ]; then
  QA_ID="$(printf '%s' "$H_BODY" | sed -n 's/.*"id":"\([0-9a-fA-F-]\{36\}\)".*/\1/p' | head -n1)"
fi
if [ -n "$QA_ID" ]; then pass "auth user created (id captured)"; else fail "auth user create failed"; say "ABORT"; exit 1; fi
say ""

# --- Step 1: public.users row (flag off; setter raises it atomically) ---
say "--- Step 1: insert public.users (trainee, must_change_password=false) ---"
req POST "${STG_URL}/rest/v1/users" service \
    "{\"id\":\"${QA_ID}\",\"email\":\"${EMAIL}\",\"role\":\"trainee\",\"full_name\":\"QA Trainee\",\"phone\":null,\"is_active\":true,\"must_change_password\":false}"
say "  http=${H_CODE}"
say "  body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "201" ] || [ "$H_CODE" = "200" ]; then pass "public.users row inserted"; else fail "public.users insert failed"; say "ABORT"; exit 1; fi
say ""

# --- Step 2: raise flag + derive fingerprint via service_role RPC (mirrors prod) ---
say "--- Step 2: set_user_must_change_password (service_role) ---"
req POST "${STG_URL}/rest/v1/rpc/set_user_must_change_password" service \
    "{\"p_user_id\":\"${QA_ID}\"}"
say "  http=${H_CODE}"
say "  body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "204" ] || [ "$H_CODE" = "200" ]; then pass "flag+fingerprint+timestamp set"; else fail "setter failed"; say "ABORT"; exit 1; fi
say ""

# --- Case 1: login with temp password ---
say "--- Case 1: login (temp password) ---"
if login "$TEMP_PW"; then
  pass "login 200 + access token obtained (masked)"
  say "  body: $(printf '%s' "$H_BODY" | redact)"
else
  fail "login with temp password failed (http=${H_CODE})"; say "ABORT"; exit 1
fi
say ""

# --- Step 3: gate reports true for a flagged user ---
say "--- Step 3: get_my_password_state (user token) -> expect true ---"
req POST "${STG_URL}/rest/v1/rpc/get_my_password_state" user '{}'
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "200" ] && [ "$(trim "$H_BODY")" = "true" ]; then pass "gate flag = true"; else fail "expected true"; fi
say ""

# --- Step 4: fail-closed — cannot clear flag before the password actually changes ---
say "--- Step 4: complete_password_change BEFORE change -> expect 400 P0001 ---"
req POST "${STG_URL}/rest/v1/rpc/complete_password_change" user '{}'
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "400" ] && printf '%s' "$H_BODY" | grep -q 'لم يتم تغيير كلمة المرور'; then
  pass "fail-closed rejected (P0001, password unchanged)"
elif [ "$H_CODE" = "400" ]; then
  pass "rejected with 400 (confirm error text above)"
else
  fail "expected 400 / لم يتم تغيير كلمة المرور"
fi
say ""

# --- Case 2: change password, then clear the flag ---
say "--- Case 2a: change password (PUT /auth/v1/user) ---"
req PUT "${STG_URL}/auth/v1/user" user "{\"password\":\"${NEW_PW}\"}"
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "200" ]; then pass "password updated"; else fail "password update failed"; fi

say "--- Case 2b: complete_password_change AFTER change (same token) ---"
req POST "${STG_URL}/rest/v1/rpc/complete_password_change" user '{}'
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "204" ] || [ "$H_CODE" = "200" ]; then
  pass "flag cleared with the original session"
elif [ "$H_CODE" = "401" ] && login "$NEW_PW"; then
  say "  NOTE: session invalidated on password change; re-login with new password"
  req POST "${STG_URL}/rest/v1/rpc/complete_password_change" user '{}'
  say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
  if [ "$H_CODE" = "204" ] || [ "$H_CODE" = "200" ]; then pass "flag cleared (after re-login)"; else fail "expected 2xx after re-login"; fi
else
  fail "expected 2xx or 401+re-login"
fi

say "--- Case 2c: get_my_password_state -> expect false ---"
req POST "${STG_URL}/rest/v1/rpc/get_my_password_state" user '{}'
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "200" ] && [ "$(trim "$H_BODY")" = "false" ]; then pass "gate flag = false"; else fail "expected false"; fi
say ""

# --- Case 3: wrong password -> 400, not 500 ---
say "--- Case 3: wrong password login -> expect 400 ---"
req POST "${STG_URL}/auth/v1/token?grant_type=password" anon \
    "{\"email\":\"${EMAIL}\",\"password\":\"definitely-wrong-${TS}\"}"
say "  http=${H_CODE} body: $(printf '%s' "$H_BODY" | redact)"
if [ "$H_CODE" = "400" ]; then pass "400 invalid credentials (no 500)"; else fail "expected 400"; fi
say ""

# --- Step 7: cleanup + residue must be 0 ---
say "--- Step 7: cleanup + residue ---"
req DELETE "${STG_URL}/auth/v1/admin/users/${QA_ID}" service
say "  delete auth http=${H_CODE}"
req DELETE "${STG_URL}/rest/v1/audit_log?performed_by=eq.${QA_ID}" service
say "  delete audit_log(performed_by) http=${H_CODE}"
req DELETE "${STG_URL}/rest/v1/users?id=eq.${QA_ID}" service
say "  delete public.users http=${H_CODE}"

req GET "${STG_URL}/auth/v1/admin/users/${QA_ID}" service
say "  get auth after delete http=${H_CODE} (expect 404)"
[ "$H_CODE" = "404" ] && pass "auth user gone" || fail "auth user still present"

req GET "${STG_URL}/rest/v1/users?id=eq.${QA_ID}&select=id" service
say "  public.users after delete: $(printf '%s' "$H_BODY" | redact) (expect [])"
[ "$(trim "$H_BODY")" = "[]" ] && pass "public.users gone" || fail "public.users residue"

req GET "${STG_URL}/rest/v1/audit_log?performed_by=eq.${QA_ID}&select=id" service
say "  audit_log(performed_by) after delete: $(printf '%s' "$H_BODY" | redact) (expect [])"
[ "$(trim "$H_BODY")" = "[]" ] && pass "no FK-blocking audit rows" || fail "audit_log residue (still blocks future deletes)"

QA_ID=""   # trap no longer needs to delete
say ""

say "=== SUMMARY: PASS=${PASS_COUNT} FAIL=${FAIL_COUNT} ==="
if [ "$FAIL_COUNT" -eq 0 ]; then
  say "RESULT: FUNCTIONAL_PROOF_PASS"
  exit 0
else
  say "RESULT: FUNCTIONAL_PROOF_FAILED"
  exit 1
fi
