# diagnose.sh  -  "a deploy failed / something doesn't work": prints the likely reason. Read-only.
#   bash infra/diagnose.sh
source "$(dirname "$0")/00_config.sh" >/dev/null
line(){ printf '\n== %s ==\n' "$1"; }

line "1. Secrets (values are NOT printed, only checked)"
U=$(gcloud secrets versions access latest --secret=database-url 2>/dev/null)
if [ -z "$U" ]; then echo "  database-url: MISSING or not readable"
else
  case "$U" in postgresql://*|postgres://*) echo "  ok   database-url starts with postgresql://";;
    *) echo "  FAIL database-url does not START with postgresql:// (did you paste a psql command or quotes?)";; esac
  echo "$U" | grep -q -- "-pooler" && echo "  ok   pooled host (-pooler)" || echo "  WARN not the pooled URL (no -pooler in host)"
  echo "$U" | grep -q "sslmode=require" && echo "  ok   sslmode=require" || echo "  WARN sslmode=require missing"
  echo "$U" | grep -q "[[:space:]'\"]" && echo "  FAIL contains spaces or quotes" || echo "  ok   no spaces or quotes"
  echo "       host: $(echo "$U" | sed -E 's#^[^@]*@([^/?]*).*#\1#')"
fi
K=$(gcloud secrets versions access latest --secret=gemini-api-key 2>/dev/null)
if [ -z "$K" ]; then echo "  gemini-api-key: MISSING"
else echo "  gemini-api-key: ${#K} characters, starts with ${K:0:4}… (usually AIza, about 39 chars)"; fi
echo "  Fix a secret: bash infra/02_secrets.sh  (or for the DB only: bash infra/07_new_repo.sh db)"

for SVC in $(active_services); do
  line "2. $SVC"
  gcloud run services describe "$SVC" --region="$REGION" \
    --format="value(status.latestCreatedRevisionName, status.latestReadyRevisionName)" 2>/dev/null \
    | awk '{ if ($1==$2) print "  newest revision is healthy: " $1; else print "  newest revision " $1 " FAILED; still serving " $2 }'
  echo "  last errors (newest first):"
  gcloud logging read "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"$SVC\" AND severity>=ERROR" \
    --limit=15 --freshness=3h --format="value(timestamp.date('%H:%M:%S'), textPayload)" 2>/dev/null \
    | sed 's/^/    /' | cut -c1-180
done

line "3. Builds (Cloud Build, region $CONN_REGION)"
gcloud builds list --region="$CONN_REGION" --limit=6 \
  --format="table(createTime.date('%H:%M'), status, substitutions._SERVICE, id.slice(0:8))" 2>/dev/null
echo
echo "Details of a build: Console > Cloud Build > History (region $CONN_REGION) > click it > red step"
