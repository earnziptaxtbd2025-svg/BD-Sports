#!/usr/bin/env bash
# Black-box Supabase API authorization tests (non-destructive by design).
# Usage:
#   export SUPABASE_URL="https://xxxx.supabase.co"
#   export SUPABASE_ANON_KEY="<anon key>"            # the PUBLIC anon key only
#   export USER_JWT="<regular user access token>"    # optional
#   export TABLES_WRITE_PROTECTED="tournaments matches teams"   # edit to match your schema
#   export TABLES_PRIVATE_READ="reports profiles"               # tables anon must not read
#   ./scripts/security_api_test.sh
# NEVER use the service_role key here. Mutating requests target an impossible ID
# (00000000-...) so even if a policy is wrong no real row is changed.
set -u
: "${SUPABASE_URL:?set SUPABASE_URL}"; : "${SUPABASE_ANON_KEY:?set SUPABASE_ANON_KEY}"
WRITE_TABLES=${TABLES_WRITE_PROTECTED:-"tournaments matches teams"}
PRIVATE_TABLES=${TABLES_PRIVATE_READ:-"reports"}
FAKE="00000000-0000-0000-0000-000000000000"
pass=0; fail=0
req() { # token method path body -> prints "code|body"
  local tok="$1" m="$2" p="$3" b="${4:-}"
  curl -s -o /tmp/bsp_body -w "%{http_code}" -X "$m" "$SUPABASE_URL/rest/v1/$p" \
    -H "apikey: $SUPABASE_ANON_KEY" -H "Authorization: Bearer $tok" \
    -H "Content-Type: application/json" -H "Prefer: return=representation" ${b:+-d "$b"} \
    | tr -d '\n'; printf '|'; cat /tmp/bsp_body
}
expect_denied() { # label token method path body
  local out code body; out=$(req "$2" "$3" "$4" "${5:-}"); code=${out%%|*}; body=${out#*|}
  if [[ "$code" == "401" || "$code" == "403" || "$body" == "[]" ]]; then
    echo "PASS  $1 (HTTP $code)"; pass=$((pass+1))
  else
    echo "FAIL  $1 -> HTTP $code body: ${body:0:120}"; fail=$((fail+1))
  fi
}
for t in $WRITE_TABLES; do
  expect_denied "anon cannot UPDATE $t"  "$SUPABASE_ANON_KEY" PATCH  "$t?id=eq.$FAKE" '{"id":"'$FAKE'"}'
  expect_denied "anon cannot DELETE $t"  "$SUPABASE_ANON_KEY" DELETE "$t?id=eq.$FAKE"
  expect_denied "anon cannot INSERT $t"  "$SUPABASE_ANON_KEY" POST   "$t" '{"id":"'$FAKE'"}'
  if [[ -n "${USER_JWT:-}" ]]; then
    expect_denied "regular user cannot UPDATE someone else's $t" "$USER_JWT" PATCH "$t?id=eq.$FAKE" '{"id":"'$FAKE'"}'
    expect_denied "regular user cannot DELETE $t row not owned"   "$USER_JWT" DELETE "$t?id=eq.$FAKE"
  fi
done
for t in $PRIVATE_TABLES; do
  expect_denied "anon cannot read private table $t" "$SUPABASE_ANON_KEY" GET "$t?select=*&limit=1"
done
echo; echo "Passed: $pass  Failed: $fail"
echo "Review any FAIL as a Critical/High security bug. Manually test: admin-only RPCs, approve-tournament, block-user."
[[ $fail -eq 0 ]]
