#!/usr/bin/env bash
# Deploy PostgreSQL and Coder via Terraform (Helm releases).
# Requires the k3d cluster to be running (task cluster).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/infra"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

# ── Load environment ───────────────────────────────────────────────────────────
if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found — run task cluster first"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${KUBECONFIG_CONTEXT:?KUBECONFIG_CONTEXT missing — run task cluster first}"
: "${CODER_ACCESS_URL:?CODER_ACCESS_URL must be set in .env}"
: "${CODER_VERSION:?CODER_VERSION must be set in .env}"
: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD must be set in .env}"
: "${ANTHROPIC_API_KEY:?ANTHROPIC_API_KEY must be set in .env}"

# shellcheck source=scripts/lib/cluster_context.sh
source "${SCRIPT_DIR}/lib/cluster_context.sh"

# ── Terraform init ─────────────────────────────────────────────────────────────
section "Initialising Terraform (terraform/infra)..."
terraform -chdir="${TF_DIR}" init -upgrade

# ── Terraform apply ────────────────────────────────────────────────────────────
section "Deploying PostgreSQL and Coder..."
terraform -chdir="${TF_DIR}" apply \
  -var="kubeconfig_context=${KUBECONFIG_CONTEXT}" \
  -var="coder_access_url=${CODER_ACCESS_URL}" \
  -var="coder_version=${CODER_VERSION}" \
  -var="postgres_password=${POSTGRES_PASSWORD}" \
  -var="anthropic_api_key=${ANTHROPIC_API_KEY}" \
  -auto-approve

# ── Wait for Coder to be ready ─────────────────────────────────────────────────
section "Waiting for Coder deployment to be Ready..."
kubectl rollout status deployment/coder -n coder --timeout=5m

# ── Done ───────────────────────────────────────────────────────────────────────
echo ""
info "PostgreSQL and Coder are running"
info "Run: task bootstrap"
