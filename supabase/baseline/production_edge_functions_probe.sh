#!/usr/bin/env bash
set -u; set +x
: "${MGMT_PAT:?MGMT_PAT required}"
PROJECT_REF="nmczthzqbpkvweshitvv"

echo "timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "target   : api.supabase.com / project: ${PROJECT_REF}"

RESP="$(curl -sS -4 --connect-timeout 15 --max-time 30 --max-filesize 1048576 \
  -X GET "https://api.supabase.com/v1/projects/${PROJECT_REF}/functions" \
  -H "Authorization: Bearer ${MGMT_PAT}" \
  -H "Accept: application/json" \
  -w $'\n%{http_code}')" || { echo "NETWORK_ERROR"; exit 3; }

CODE="${RESP##*$'\n'}"
BODY="${RESP%$'\n'*}"
BODY="$(printf '%s' "$BODY" | sed -E 's/("(value|secret|apikey|api_key)"[[:space:]]*:[[:space:]]*")[^"]*"/\1***REDACTED***"/g; s/eyJ[A-Za-z0-9._-]{20,}/***REDACTED***/g')"

echo "http     : ${CODE}"
case "$CODE" in
  200)
    if printf '%s' "$BODY" | grep -q '"slug"'; then
      echo "body     : ${BODY}"
      echo "RESULT: PASS_EDGE_METADATA_FETCHED"
      exit 0
    fi
    echo "body     : ${BODY}"
    echo "RESULT: INCONCLUSIVE_EMPTY_OR_UNEXPECTED_BODY"
    exit 2
    ;;
  401|403)
    echo "body     : ${BODY}"
    echo "RESULT: FAIL_AUTH_UNAUTHORIZED"
    exit 1
    ;;
  *)
    echo "body     : ${BODY}"
    echo "RESULT: INCONCLUSIVE_HTTP_${CODE}"
    exit 2
    ;;
esac