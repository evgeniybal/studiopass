#!/usr/bin/env bash
# GitHub side of the delivery pipeline: variables, environments, branch ruleset.
# Idempotent. Run after scripts/platform-deploy.sh deploy (it reads the platform stack outputs).
# Needs: az login (Reader on the subscription is enough), gh auth login (admin on the repo).
#
#   scripts/github-setup.sh
set -euo pipefail

REPO=evgeniybal/studiopass
REVIEWER=evgeniybal # required reviewer for prod

# ---- values: from Azure, never from git ----
OUTPUTS=$(az stack sub show --name studiopass-platform --query outputs -o json)
PLAN_CLIENT_ID=$(jq -r '.planClientId.value' <<<"$OUTPUTS")
DEV_CLIENT_ID=$(jq -r '.deployClientIds.value[] | select(.environment == "dev") | .clientId' <<<"$OUTPUTS")
PROD_CLIENT_ID=$(jq -r '.deployClientIds.value[] | select(.environment == "prod") | .clientId' <<<"$OUTPUTS")
TENANT_ID=$(az account show --query tenantId -o tsv)
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
REVIEWER_ID=$(gh api "users/$REVIEWER" --jq .id)

# ---- repository: squash merges only, delete merged branches ----
gh repo edit "$REPO" \
  --enable-squash-merge --enable-merge-commit=false --enable-rebase-merge=false \
  --delete-branch-on-merge

# ---- environments ----
# Deployments only from main. prod also waits for a reviewer: the job that gets
# the "environment:prod" OIDC token does not start before someone clicks Approve.
setup_environment() {
  local env=$1 reviewers=$2
  jq -n --argjson reviewers "$reviewers" '{
      reviewers: $reviewers,
      prevent_self_review: false,
      deployment_branch_policy: { protected_branches: false, custom_branch_policies: true }
    }' | gh api --method PUT "repos/$REPO/environments/$env" --input - >/dev/null

  if ! gh api "repos/$REPO/environments/$env/deployment-branch-policies" \
    --jq '.branch_policies[].name' | grep -qx main; then
    gh api --method POST "repos/$REPO/environments/$env/deployment-branch-policies" \
      -f name=main -f type=branch >/dev/null
  fi
  echo "environment $env: ok"
}
# LEARNING: prevent_self_review is false because there is one person. In a team it is true:
# whoever pushed the change cannot approve its deployment to prod.
setup_environment dev '[]'
setup_environment prod "[{\"type\": \"User\", \"id\": $REVIEWER_ID}]"

# ---- identifiers ----
# None of them is a credential: an ID grants nothing without an OIDC token with the right subject.
# Tenant and subscription are secrets anyway: the repo is public, and GitHub masks secrets in all logs.
gh secret set AZURE_TENANT_ID --repo "$REPO" --body "$TENANT_ID"
gh secret set AZURE_SUBSCRIPTION_ID --repo "$REPO" --body "$SUBSCRIPTION_ID"
# The developer's object ID: dev deployments from CI give the same data roles as local ones.
gh secret set DEVELOPER_PRINCIPAL_ID --repo "$REPO" --body "$(az ad signed-in-user show --query id -o tsv)"
gh variable delete AZURE_TENANT_ID --repo "$REPO" 2>/dev/null || true # moved to secrets
gh variable delete AZURE_SUBSCRIPTION_ID --repo "$REPO" 2>/dev/null || true
gh variable set AZURE_CLIENT_ID_PLAN --repo "$REPO" --body "$PLAN_CLIENT_ID" # PR jobs run without an environment
gh variable set AZURE_CLIENT_ID --repo "$REPO" --env dev --body "$DEV_CLIENT_ID"
gh variable set AZURE_CLIENT_ID --repo "$REPO" --env prod --body "$PROD_CLIENT_ID"
# Excluded from the prod stack's deny settings (cd.yml). The CI identity cannot look it up itself:
# it has no rights on the platform resource group.
PROD_PRINCIPAL_ID=$(az identity show -g rg-studiopass-platform-gwc-01 -n id-studiopass-github-prod --query principalId -o tsv)
gh variable set AZURE_PRINCIPAL_ID --repo "$REPO" --env prod --body "$PROD_PRINCIPAL_ID"

# ---- ruleset on the default branch ----
# Changes only through pull requests; no force pushes; the branch cannot be deleted.
# 0 required approvals: one person cannot approve their own PR.
# Required checks = job names in .github/workflows/ci.yml. integration_id 15368 is the GitHub Actions
# app: a check with the same name reported by anything else does not count.
# Add a check here only after it has run once: requiring a check that never ran blocks every merge.
RULESET=$(jq -n '{
    name: "main",
    target: "branch",
    enforcement: "active",
    bypass_actors: [],
    conditions: { ref_name: { include: ["~DEFAULT_BRANCH"], exclude: [] } },
    rules: [
      { type: "deletion" },
      { type: "non_fast_forward" },
      { type: "pull_request", parameters: {
          required_approving_review_count: 0,
          dismiss_stale_reviews_on_push: true,
          require_code_owner_review: false,
          require_last_push_approval: false,
          required_review_thread_resolution: true,
          allowed_merge_methods: ["squash"]
      } },
      { type: "required_status_checks", parameters: {
          strict_required_status_checks_policy: false,
          do_not_enforce_on_create: false,
          required_status_checks: [
            { context: "build", integration_id: 15368 },
            { context: "bicep", integration_id: 15368 },
            { context: "what-if (dev)", integration_id: 15368 }
          ]
      } }
    ]
  }')
RULESET_ID=$(gh api "repos/$REPO/rulesets" --jq '.[] | select(.name == "main") | .id')
if [ -n "$RULESET_ID" ]; then
  gh api --method PUT "repos/$REPO/rulesets/$RULESET_ID" --input - <<<"$RULESET" >/dev/null
else
  gh api --method POST "repos/$REPO/rulesets" --input - <<<"$RULESET" >/dev/null
fi
echo "ruleset main: ok"
