# 00_config.sh  -  run with:  source infra/00_config.sh   (from the repo root, in Cloud Shell)
# ---- fill these 4 ------------------------------------------------------------
export PROJECT_ID="shop-ai-hcl-2026"             # existing project, or a new unique ID
export BILLING_ACCOUNT="XXXXXX-XXXXXX-XXXXXX"    # course billing account (from 00_preflight.sh)
export GITHUB_OWNER="your-github-user-or-org"    # github.com/<owner>/<repo>
export GITHUB_REPO="shop-ai"
# Which repo folder holds each service's Dockerfile. Only these 3 lines know your folder layout.
#   e.g. WEB_DIR="frontend"  API_DIR="backend"  AGENT_DIR="ai-service"
#   No separate AI service?  AGENT_DIR=""  (AI code then lives inside the backend)
export WEB_DIR="web"
export API_DIR="api"
export AGENT_DIR="agent"
active_services() { echo web api; [ -n "${AGENT_DIR:-}" ] && echo agent; return 0; }
dir_of() { case "$1" in web) echo "$WEB_DIR";; api) echo "$API_DIR";; agent) echo "$AGENT_DIR";; esac; }
# ---- usually leave as is -----------------------------------------------------
export REGION="asia-southeast1"   # Singapore: same city as Neon's aws-ap-southeast-1
export INVOKER_FLAG="--allow-unauthenticated"    # "--no-invoker-iam-check" if allUsers is blocked
export AR_REPO="apps"                            # Artifact Registry repository (images)
export CONN="github-conn"                        # Cloud Build <-> GitHub connection name
export WEB_SA="web-sa@${PROJECT_ID}.iam.gserviceaccount.com"
export API_SA="api-sa@${PROJECT_ID}.iam.gserviceaccount.com"
export AGENT_SA="agent-sa@${PROJECT_ID}.iam.gserviceaccount.com"
export DEPLOY_SA="deployer-sa@${PROJECT_ID}.iam.gserviceaccount.com"   # used by CI builds

gcloud config set project "$PROJECT_ID" 2>/dev/null
gcloud config set run/region "$REGION" 2>/dev/null
