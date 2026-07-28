#!/usr/bin/env bash
# Destroy all Azure infrastructure, including AKS — leaves a clean environment.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/core-infra"
CODER_TF_DIR="${ROOT_DIR}/terraform/coder"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"
# shellcheck source=scripts/lib/port_forward.sh
source "${SCRIPT_DIR}/../lib/port_forward.sh"

if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${ARM_TENANT_ID:?ARM_TENANT_ID must be set in .env}"
: "${ARM_SUBSCRIPTION_ID:?ARM_SUBSCRIPTION_ID must be set in .env}"
: "${ANTHROPIC_API_KEY:?ANTHROPIC_API_KEY must be set in .env}"

stop_coder_port_forward

# tenant_id/anthropic_api_key have no default — must be passed or destroy prompts
# interactively. Deleting the AKS cluster takes Coder down with it, no separate
# cleanup needed.
section "Destroying Azure core infrastructure..."
terraform -chdir="${TF_DIR}" destroy -auto-approve \
  -var="tenant_id=${ARM_TENANT_ID}" \
  -var="anthropic_api_key=${ANTHROPIC_API_KEY}" \
  || warn "Terraform destroy failed — some resources may require manual cleanup in the Azure portal"

# terraform/coder state now refers to resources that no longer exist — clear it.
section "Clearing local terraform/coder state..."
rm -f "${CODER_TF_DIR}"/terraform.tfstate "${CODER_TF_DIR}"/terraform.tfstate.backup

rm -f "${ROOT_DIR}/coder-init.json"
info "All Azure resources destroyed"
