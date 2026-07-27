#!/usr/bin/env bash
# Destroy everything: Coder, then all Azure infrastructure.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/core-infra"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"

if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${ARM_TENANT_ID:?ARM_TENANT_ID must be set in .env}"
: "${ARM_SUBSCRIPTION_ID:?ARM_SUBSCRIPTION_ID must be set in .env}"

warn "This will destroy all Azure resources including AKS and PostgreSQL. Ctrl-C within 5s to cancel."
sleep 5

# Remove Coder first (best-effort)
section "Removing Coder from AKS..."
bash "${SCRIPT_DIR}/clean_coder.sh" 2>/dev/null || warn "clean_coder.sh failed — continuing with infra destroy"

# Destroy core infrastructure — ARM_* env vars are read natively by the azurerm provider
section "Destroying Azure core infrastructure..."
terraform -chdir="${TF_DIR}" destroy -auto-approve \
  || warn "Terraform destroy failed — some resources may require manual cleanup in the Azure portal"

rm -f "${ROOT_DIR}/coder-init.json"
info "All Azure resources destroyed"
