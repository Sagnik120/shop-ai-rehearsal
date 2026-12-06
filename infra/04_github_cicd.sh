# 04_github_cicd.sh  -  ONE TIME: push to main => only the changed service rebuilds and redeploys
# STEP A (browser, ~5 min) - connect GitHub to Cloud Build (2nd gen):
#   Console > Cloud Build > Repositories > 2nd gen tab > Create host connection
#   Region = same as $REGION, Name = github-conn > Connect > authorise + install the
#   "Google Cloud Build" GitHub App on your repo > back in Console: Link repository > pick repo.
# STEP B (this script) - one trigger per folder, all using infra/cloudbuild.yaml
set -euo pipefail
source "$(dirname "$0")/00_config.sh"

# If you linked the repo in the Console, it is usually named <owner>-<repo>; we look it up.
REPO_RES=$(gcloud builds repositories list --connection="$CONN" --region="$REGION" \
  --format="value(name)" | grep -iE "(/|-)${GITHUB_REPO}$" | head -n1 || true)
if [ -z "$REPO_RES" ]; then   # not linked yet: link it now
  gcloud builds repositories create "$GITHUB_REPO" --connection="$CONN" --region="$REGION" \
    --remote-uri="https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}.git"
  REPO_RES="projects/${PROJECT_ID}/locations/${REGION}/connections/${CONN}/repositories/${GITHUB_REPO}"
fi
echo "Repository: $REPO_RES"

for SVC in $(active_services); do
  DIR="$(dir_of "$SVC")"                        # Cloud Run service -> repo folder
  gcloud builds triggers describe "deploy-${SVC}" --region="$REGION" >/dev/null 2>&1 && continue
  gcloud builds triggers create github --name="deploy-${SVC}" --region="$REGION" \
    --repository="$REPO_RES" --branch-pattern='^main$' \
    --included-files="${DIR}/**" \
    --build-config="infra/cloudbuild.yaml" \
    --substitutions="_SERVICE=${SVC},_DIR=${DIR},_REGION=${REGION},_AR_REPO=${AR_REPO}" \
    --service-account="projects/${PROJECT_ID}/serviceAccounts/${DEPLOY_SA}"
done
gcloud builds triggers list --region="$REGION" --format="table(name, github.push.branch, includedFiles)"
echo "Test: change a file in api/, push to main, watch Console > Cloud Build > History."
echo "Manual run of a trigger:  gcloud builds triggers run deploy-api --region=$REGION --branch=main"
