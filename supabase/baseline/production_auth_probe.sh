#!/usr/bin/env bash
set -u; set +x
: "${PROD_URL:?PROD_URL required}"
: "${PROD_ANON_KEY:?PROD_ANON_KEY required}"
PROBE_EMAIL="${PROBE_EMAIL:-reception@tajdentics.com}"

case "$PROD_URL" in
  *nmczthzqbpkvweshitvv.supabase.co*) ;;
  *) echo "REFUSED: not production host"; exit 2 ;;
esac

echo "timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "target   : ${PROD_URL}"
echo "probe    : ${PROBE_EMAIL}"

RESP="$(curl -sS --connect-timeout 5 --max-time 20 \
  -X POST "${PROD_URL}/auth/v1/token?grant_type=password" \
  -H "apikey: ${PROD_ANON_KEY}" \
  -H "Content-Type: application/json" \
  --data-binary "{\"email\":\"${PROBE_EMAIL}\",\"password\":\"invalid-probe-$(date +%s)\"}" \
  -w $'\n%{http_code}')" || { echo "NETWORK_ERROR"; exit 3; }

CODE="${RESP##*$'\n'}"
BODY="${RESP%$'\n'*}"
BODY="$(printf '%s' "$BODY" | sed -E 's/("(access|refresh)_token")[[:space:]]*:[[:space:]]*"[^"]*"/\1:"REDACTED"/g')"

echo "http     : ${CODE}"
case "$CODE" in
  2??) echo "BODY_WITHHELD_UNEXPECTED_2XX"; echo "RESULT: ALARM_PASSWORD_ACCEPTED"; exit 4 ;;
  5??) echo "body     : ${BODY}"; echo "RESULT: FAIL_SCHEMA_500_PRESENT"; exit 1 ;;
  4??) echo "body     : ${BODY}"; echo "RESULT: PASS_SCHEMA_HEALTHY_4XX"; exit 0 ;;
  *)   echo "body     : ${BODY}"; echo "RESULT: INCONCLUSIVE_HTTP_${CODE}"; exit 5 ;;
esac