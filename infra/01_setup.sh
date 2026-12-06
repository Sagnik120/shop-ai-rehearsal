# 01_setup.sh  -  ONE TIME: project, billing, APIs, image registry, service accounts, budget
# Console twin: project picker > New project | APIs & Services > Library | Artifact Registry >
#               Create repository | IAM & Admin > Service accounts | Billing > Budgets & alerts
set -euo pipefail
source "$(dirname "$0")/00_config.sh"

# 1) Project (reuse if it exists) and link the course billing account
gcloud projects describe "$PROJECT_ID" >/dev/null 2>&1 || gcloud projects create "$PROJECT_ID"
gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING_ACCOUNT"

# 2) Switch on only the APIs we use
gcloud services enable run.googleapis.com cloudbuild.googleapis.com \
  artifactregistry.googleapis.com secretmanager.googleapis.com iam.googleapis.com \
  logging.googleapis.com monitoring.googleapis.com billingbudgets.googleapis.com

# 3) Private Docker image registry in our region
gcloud artifacts repositories describe "$AR_REPO" --location="$REGION" >/dev/null 2>&1 || \
  gcloud artifacts repositories create "$AR_REPO" --repository-format=docker \
    --location="$REGION" --description="Images for web, api, agent"

# 4) One identity per service (least privilege) + one for CI deployments
for SA in web-sa api-sa agent-sa deployer-sa; do
  gcloud iam service-accounts describe "${SA}@${PROJECT_ID}.iam.gserviceaccount.com" >/dev/null 2>&1 || \
    gcloud iam service-accounts create "$SA" --display-name="$SA"
done
sleep 15   # new service accounts take a few seconds to become usable in IAM

# 5) What the CI deployer may do: push images, deploy Cloud Run, write build logs
for ROLE in roles/run.developer roles/artifactregistry.writer roles/logging.logWriter; do
  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${DEPLOY_SA}" --role="$ROLE" --condition=None >/dev/null
done
# ... and it may deploy services that run AS web-sa / api-sa / agent-sa ("act as")
for RUNTIME in "$WEB_SA" "$API_SA" "$AGENT_SA"; do
  gcloud iam service-accounts add-iam-policy-binding "$RUNTIME" \
    --member="serviceAccount:${DEPLOY_SA}" --role="roles/iam.serviceAccountUser" >/dev/null
done

# 6) Budget alert at 50% / 90% / 100% of 10 USD (needs billing permissions; else do it in Console)
gcloud billing budgets create --billing-account="$BILLING_ACCOUNT" \
  --display-name="hackathon-budget" --budget-amount=10USD \
  --threshold-rule=percent=0.5 --threshold-rule=percent=0.9 --threshold-rule=percent=1.0 \
  || echo "Budget not created here: Console > Billing > Budgets & alerts > Create budget"

echo "Setup done. Next: bash infra/02_secrets.sh"
