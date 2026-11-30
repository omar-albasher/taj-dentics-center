#!/usr/bin/env bash
set -u
: "${STG_URL:?STG_URL is required}"
: "${STG_SERVICE_ROLE_KEY:?STG_SERVICE_ROLE_KEY is required}"

echo "=== Staging Residue Verification via REST ==="
echo "Target: ${STG_URL}"
echo ""

# 1. Check if 17ddb3cb exists in public.users
echo "1. Checking public.users for 17ddb3cb:"
USER_RES="$(curl -s -X GET "${STG_URL}/rest/v1/users?id=eq.17ddb3cb-0c05-4c18-b638-3fd985996e3e&select=id,email,role" \
  -H "apikey: ${STG_SERVICE_ROLE_KEY}" -H "Authorization: Bearer ${STG_SERVICE_ROLE_KEY}")"
echo "Response: ${USER_RES}"

# 2. Check if 17ddb3cb exists in audit_log
echo "2. Checking audit_log for performed_by = 17ddb3cb:"
AUDIT_RES="$(curl -s -X GET "${STG_URL}/rest/v1/audit_log?performed_by=eq.17ddb3cb-0c05-4c18-b638-3fd985996e3e&select=id" \
  -H "apikey: ${STG_SERVICE_ROLE_KEY}" -H "Authorization: Bearer ${STG_SERVICE_ROLE_KEY}")"
echo "Response: ${AUDIT_RES}"

# 3. Check if 17ddb3cb exists in auth.users
echo "3. Checking auth.users for 17ddb3cb:"
AUTH_CODE="$(curl -s -o /dev/null -w "%{http_code}" -X GET "${STG_URL}/auth/v1/admin/users/17ddb3cb-0c05-4c18-b638-3fd985996e3e" \
  -H "apikey: ${STG_SERVICE_ROLE_KEY}" -H "Authorization: Bearer ${STG_SERVICE_ROLE_KEY}")"
echo "HTTP Status (expect 404): ${AUTH_CODE}"

echo ""
if [ "${USER_RES}" = "[]" ] && [ "${AUDIT_RES}" = "[]" ] && [ "${AUTH_CODE}" = "404" ]; then
  echo "RESULT: RESIDUE_COMPLETELY_ZERO (Run 1 residue is 100% purged)"
else
  echo "RESULT: RESIDUE_STILL_PRESENT"
fi
