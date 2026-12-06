# 00_preflight.sh  -  READ-ONLY checks for a student / education account. Changes nothing.
# Run:  bash 00_preflight.sh            (optionally: bash 00_preflight.sh my-existing-project)
P="${1:-$(gcloud config get-value project 2>/dev/null)}"
line(){ printf '\n== %s ==\n' "$1"; }

line "1. Who am I"
gcloud auth list --filter=status:ACTIVE --format="value(account)"
echo "(A college e-mail usually means your projects sit inside the university's organisation.)"

line "2. Billing accounts I can use (look for the one named after your course)"
gcloud billing accounts list --format="table(name.basename():label=ACCOUNT_ID, displayName, open)"
echo "Remaining credit and expiry date are shown only in the Console: Billing -> Credits."

line "3. My projects"
gcloud projects list --format="table(projectId, name, parent.type, parent.id)"

if [ -n "$P" ]; then
  line "4. Project $P: billing link and parent"
  gcloud billing projects describe "$P" --format="value(billingAccountName, billingEnabled)"
  gcloud projects describe "$P" --format="value(parent.type, parent.id)"

  line "5. Organisation policies that could affect our design (effective values)"
  for C in iam.allowedPolicyMemberDomains storage.publicAccessPrevention \
           gcp.resourceLocations compute.vmExternalIpAccess run.allowedIngress \
           compute.requireOsLogin iam.disableServiceAccountKeyCreation; do
    echo "--- $C"
    gcloud org-policies describe "$C" --project="$P" --effective \
      --format="yaml(spec.rules)" 2>/dev/null || echo "    (not set / not visible)"
  done
fi

line "6. Can I create projects?"
echo "Try:  gcloud projects create <new-unique-id>   - if it fails, reuse an existing project."
