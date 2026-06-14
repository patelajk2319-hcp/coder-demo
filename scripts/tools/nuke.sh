#!/usr/bin/env bash
# Destroy everything: Terraform resources and the k3d cluster.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/infra"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"

# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${CLUSTER_NAME:?CLUSTER_NAME must be set in .env}"

warn "This will destroy the k3d cluster and all data. Ctrl-C within 5s to cancel."
sleep 5

# Destroy Terraform resources first (best-effort — cluster may already be gone).
if [[ -f "${TF_DIR}/terraform.tfstate" ]]; then
  section "Destroying Terraform resources..."
  # shellcheck source=scripts/lib/cluster_context.sh
  source "${SCRIPT_DIR}/../lib/cluster_context.sh" 2>/dev/null || true
  terraform -chdir="${TF_DIR}" destroy \
    -var="kubeconfig_context=${KUBECONFIG_CONTEXT:-k3d-coder-demo}" \
    -var="coder_access_url=${CODER_ACCESS_URL:-http://coder.coder.svc.cluster.local}" \
    -var="coder_version=${CODER_VERSION:-2.33.6}" \
    -var="postgres_password=${POSTGRES_PASSWORD:-placeholder}" \
    -var="anthropic_api_key=${ANTHROPIC_API_KEY:-placeholder}" \
    -auto-approve 2>/dev/null || warn "Terraform destroy failed — cluster may already be gone"
fi

section "Deleting k3d cluster '${CLUSTER_NAME}'..."
k3d cluster delete "${CLUSTER_NAME}" 2>/dev/null || warn "Cluster not found"

rm -f "${ROOT_DIR}/coder-init.json"
info "All resources destroyed"
