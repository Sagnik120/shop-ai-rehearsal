# smoke_test.sh  -  is a deployed revision really working?  (used by CI and by hand)
#   CI (cloudbuild.yaml):  bash infra/smoke_test.sh SERVICE REGION COMMIT   tests the "candidate"
#                          revision (0% traffic) before it is promoted; a failure stops the deploy
#   By hand, end to end:   bash infra/smoke_test.sh e2e https://api-...run.app   (real Gemini)
set -uo pipefail

get() {   # get URL [TOKEN] -> body; retries because a new revision / sleeping Neon may need seconds
  local i
  for i in 1 2 3 4 5 6; do
    if [ -n "${2:-}" ]; then
      OUT=$(curl -fsS --max-time 30 -H "Authorization: Bearer $2" "$1") && { echo "$OUT"; return 0; }
    else
      OUT=$(curl -fsS --max-time 30 "$1") && { echo "$OUT"; return 0; }
    fi
    sleep 5
  done
  echo "FAILED: $1" >&2; return 1
}
check() { echo "$2" | grep -q "$3" && echo "  ok   $1" || { echo "  FAIL $1 (expected '$3')"; FAILED=1; }; }

if [ "${1:-}" = "e2e" ]; then
  API="${2:?api url}"; T="e2e-$(date +%s)"; FAILED=0
  B1=$(curl -fsS --max-time 120 -X POST "$API/api/v1/assistant/chat" -H "Content-Type: application/json" \
       -d "{\"thread_id\":\"$T\",\"message\":\"Say hello in one short sentence.\"}") || FAILED=1
  B2=$(curl -fsS --max-time 120 -X POST "$API/api/v1/assistant/chat" -H "Content-Type: application/json" \
       -d "{\"thread_id\":\"$T\",\"message\":\"What did I just ask you?\"}") || FAILED=1
  echo "1st: ${B1:-none}"; echo "2nd: ${B2:-none}"
  check "memory (turn 2)" "${B2:-}" '"turns":2'
  exit $FAILED
fi

SVC="${1:?service}"; REGION="${2:?region}"; SHA="${3:-}"; FAILED=0
# URL of the revision tagged "candidate" (deployed with --no-traffic)
URL=$(gcloud run services describe "$SVC" --region="$REGION" --format=json | python3 -c '
import json, sys
t = [x for x in json.load(sys.stdin)["status"].get("traffic", []) if x.get("tag") == "candidate"]
print(t[0]["url"] if t else "")')
[ -n "$URL" ] || { echo "no candidate revision found for $SVC"; exit 1; }
echo "Smoke-testing $SVC candidate: $URL"

case "$SVC" in
  web)
    check "page loads"        "$(get "$URL/")"          "<div id=\"root\">"
    check "runtime config"    "$(get "$URL/config.js")" "APP_CONFIG" ;;
  api)
    check "health"            "$(get "$URL/api/health")"     '"ok"'
    check "database"          "$(get "$URL/api/health/db")"  '"db":"ok"'
    check "new code is live"  "$(get "$URL/api/v1/version")" "$SHA" ;;
  agent)   # private: token for our custom audience (CI service account), else user token
    TOKEN=$(gcloud auth print-identity-token --audiences=shop-agent 2>/dev/null || gcloud auth print-identity-token)
    check "health + ready"    "$(get "$URL/health" "$TOKEN")"  '"ready":true'
    check "new code is live"  "$(get "$URL/version" "$TOKEN")" "$SHA" ;;
esac
[ "$FAILED" = 0 ] && echo "SMOKE TEST PASSED" || echo "SMOKE TEST FAILED: live traffic stays on the previous revision"
exit $FAILED
