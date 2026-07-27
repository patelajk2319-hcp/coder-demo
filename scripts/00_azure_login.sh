#!/usr/bin/env bash
# Authenticate with Azure and set the active subscription.
# Opens a browser for interactive login against the configured tenant.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

# shellcheck source=/dev/null
if [[ -f "${ROOT_DIR}/.env" ]]; then
  set -a; source "${ROOT_DIR}/.env"; set +a
fi

: "${ARM_TENANT_ID:?ARM_TENANT_ID must be set in .env}"
: "${ARM_SUBSCRIPTION_ID:?ARM_SUBSCRIPTION_ID must be set in .env}"

section "Logging in to Azure (tenant: ${ARM_TENANT_ID})..."
az login --tenant "${ARM_TENANT_ID}"

section "Setting active subscription..."
az account set --subscription "${ARM_SUBSCRIPTION_ID}"

echo ""
az account show --output table
echo ""
info "Azure login complete"
