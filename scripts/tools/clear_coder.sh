#!/usr/bin/env bash
# Remove Coder and PostgreSQL Helm releases and namespaces.
# Keeps the k3d cluster running so it can be redeployed with task infra.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/infra"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"

# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a
# shellcheck source=scripts/lib/cluster_context.sh
source "${SCRIPT_DIR}/../lib/cluster_context.sh"

: "${KUBECONFIG_CONTEXT:?KUBECONFIG_CONTEXT missing — run task cluster first}"
: "${CODER_VERSION:?CODER_VERSION must be set in .env}"

section "Destroying Terraform-managed resources (Coder + PostgreSQL)..."
terraform -chdir="${TF_DIR}" destroy \
  -var="kubeconfig_context=${KUBECONFIG_CONTEXT}" \
  -var="coder_access_url=${CODER_ACCESS_URL:-http://coder.coder.svc.cluster.local}" \
  -var="coder_version=${CODER_VERSION}" \
  -var="postgres_password=${POSTGRES_PASSWORD:-placeholder}" \
  -var="anthropic_api_key=${ANTHROPIC_API_KEY:-placeholder}" \
  -auto-approve

rm -f "${ROOT_DIR}/coder-init.json"

info "Coder and PostgreSQL removed — cluster is still running"
info "Re-deploy with: task infra"
