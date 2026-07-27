#!/usr/bin/env bash
# Deploy Coder to AKS via Terraform (Helm release).
# Requires core infrastructure to be running (task infra).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/coder"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

# ── Load environment ───────────────────────────────────────────────────────────
if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found — run task infra first"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${AKS_CLUSTER_NAME:?AKS_CLUSTER_NAME missing — run task infra first}"
: "${AKS_RESOURCE_GROUP:?AKS_RESOURCE_GROUP missing — run task infra first}"
: "${POSTGRES_SERVER_FQDN:?POSTGRES_SERVER_FQDN missing — run task infra first}"
: "${POSTGRES_DATABASE:?POSTGRES_DATABASE missing — run task infra first}"
: "${TF_VAR_postgres_admin_password:?TF_VAR_postgres_admin_password must be set in .env}"
: "${CODER_VERSION:?CODER_VERSION must be set in .env}"
: "${KEY_VAULT_NAME:?KEY_VAULT_NAME missing — run task infra first}"
: "${KEY_VAULT_URI:?KEY_VAULT_URI missing — run task infra first}"
: "${CODER_IDENTITY_CLIENT_ID:?CODER_IDENTITY_CLIENT_ID missing — run task infra first}"
: "${CODER_IDENTITY_ID:?CODER_IDENTITY_ID missing — run task infra first}"

# shellcheck source=scripts/lib/cluster_context.sh
source "${SCRIPT_DIR}/lib/cluster_context.sh"

POSTGRES_CONN_URL="postgresql://${POSTGRES_ADMIN_USER:-pgadmin}:${TF_VAR_postgres_admin_password}@${POSTGRES_SERVER_FQDN}/${POSTGRES_DATABASE}?sslmode=require"

# On first deploy CODER_ACCESS_URL is empty — use a placeholder so Helm
# accepts the value; the real URL is written back to .env after LB IP assignment.
ACCESS_URL="${CODER_ACCESS_URL:-http://placeholder}"

# ── Terraform init ─────────────────────────────────────────────────────────────
section "Initialising Terraform (terraform/coder)..."
terraform -chdir="${TF_DIR}" init -upgrade

# ── Terraform apply ────────────────────────────────────────────────────────────
section "Deploying Coder to AKS..."
terraform -chdir="${TF_DIR}" apply \
  -var="kubeconfig_context=${AKS_CLUSTER_NAME}-admin" \
  -var="coder_access_url=${ACCESS_URL}" \
  -var="coder_version=${CODER_VERSION}" \
  -var="postgres_connection_url=${POSTGRES_CONN_URL}" \
  -var="key_vault_name=${KEY_VAULT_NAME}" \
  -var="key_vault_uri=${KEY_VAULT_URI}" \
  -var="coder_identity_client_id=${CODER_IDENTITY_CLIENT_ID}" \
  -var="coder_identity_id=${CODER_IDENTITY_ID}" \
  -auto-approve

# ── Wait for Coder rollout ─────────────────────────────────────────────────────
section "Waiting for Coder deployment to be ready..."
kubectl rollout status deployment/coder -n coder --timeout=5m

# ── Resolve Coder URL — prefer stable Azure DNS label over raw IP ──────────────
section "Retrieving Coder service endpoint..."
DNS_LABEL="coder-demo"
DNS_HOSTNAME="${DNS_LABEL}.uksouth.cloudapp.azure.com"
CODER_URL="http://${DNS_HOSTNAME}"

# Wait for the LoadBalancer IP to confirm the service is provisioned
LB_IP=""
for _ in $(seq 1 30); do
  LB_IP=$(kubectl get svc coder -n coder -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
  [[ -n "${LB_IP}" ]] && break
  sleep 10
done

if [[ -z "${LB_IP}" ]]; then
  warn "LoadBalancer IP not yet assigned — check: kubectl get svc coder -n coder"
  warn "Re-run 'task coder' once the IP is available"
  exit 1
fi

info "LoadBalancer IP: ${LB_IP}"
info "Coder URL: ${CODER_URL}"

if grep -q "^CODER_ACCESS_URL=" "${ROOT_DIR}/.env"; then
  sed -i '' "s|^CODER_ACCESS_URL=.*|CODER_ACCESS_URL=${CODER_URL}|" "${ROOT_DIR}/.env"
else
  echo "CODER_ACCESS_URL=${CODER_URL}" >> "${ROOT_DIR}/.env"
fi

section "Re-applying Coder with correct access URL..."
terraform -chdir="${TF_DIR}" apply \
  -var="kubeconfig_context=${AKS_CLUSTER_NAME}-admin" \
  -var="coder_access_url=${CODER_URL}" \
  -var="coder_version=${CODER_VERSION}" \
  -var="postgres_connection_url=${POSTGRES_CONN_URL}" \
  -var="key_vault_name=${KEY_VAULT_NAME}" \
  -var="key_vault_uri=${KEY_VAULT_URI}" \
  -var="coder_identity_client_id=${CODER_IDENTITY_CLIENT_ID}" \
  -var="coder_identity_id=${CODER_IDENTITY_ID}" \
  -auto-approve

echo ""
info "Coder is running on AKS"
echo ""
echo -e "\033[0;32m  ┌──────────────────────────────────────────────────────────────┐\033[0m"
echo -e "\033[0;32m  │  Coder URL:  ${CODER_URL}\033[0m"
echo -e "\033[0;32m  └──────────────────────────────────────────────────────────────┘\033[0m"
echo ""
info "Run: task bootstrap"
