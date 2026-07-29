#!/usr/bin/env bash
# Deploy AKS cluster, Azure PostgreSQL Flexible Server, VNet, and Log Analytics.
# Writes infrastructure outputs back to .env for subsequent steps.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${ROOT_DIR}/terraform/core-infra"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found — copy .env.example and fill in values"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${ARM_TENANT_ID:?ARM_TENANT_ID must be set in .env}"
: "${ARM_SUBSCRIPTION_ID:?ARM_SUBSCRIPTION_ID must be set in .env}"
: "${TF_VAR_postgres_admin_password:?TF_VAR_postgres_admin_password must be set in .env}"
: "${ANTHROPIC_API_KEY:?ANTHROPIC_API_KEY must be set in .env}"

# ── Terraform init ─────────────────────────────────────────────────────────────
section "Initialising Terraform (terraform/core-infra)..."
terraform -chdir="${TF_DIR}" init -upgrade

# ── Resolve deploy machine IP for Key Vault network ACL ────────────────────────
# AKS egress IP isn't knowable until AKS exists — added in a second pass below.
section "Resolving deploy machine IP..."
DEPLOY_IP=$(curl -sf https://api.ipify.org)
info "Deploy machine IP: ${DEPLOY_IP}"
KV_ALLOWED_IPS="[\"${DEPLOY_IP}/32\"]"

# ── Terraform apply ────────────────────────────────────────────────────────────
section "Deploying AKS cluster and Azure managed services..."
terraform -chdir="${TF_DIR}" apply \
  -var="tenant_id=${ARM_TENANT_ID}" \
  -var="anthropic_api_key=${ANTHROPIC_API_KEY}" \
  -var="key_vault_allowed_ips=${KV_ALLOWED_IPS}" \
  -auto-approve

# ── Extract outputs ────────────────────────────────────────────────────────────
section "Extracting Terraform outputs..."
AKS_CLUSTER_NAME=$(terraform -chdir="${TF_DIR}" output -raw aks_cluster_name)
AKS_RESOURCE_GROUP=$(terraform -chdir="${TF_DIR}" output -raw resource_group_name)
POSTGRES_FQDN=$(terraform -chdir="${TF_DIR}" output -raw postgres_fqdn)
POSTGRES_DB=$(terraform -chdir="${TF_DIR}" output -raw postgres_database_name)
KEY_VAULT_NAME=$(terraform -chdir="${TF_DIR}" output -raw key_vault_name)
CODER_IDENTITY_CLIENT_ID=$(terraform -chdir="${TF_DIR}" output -raw coder_identity_client_id)

# ── Resolve AKS egress IP and re-apply Key Vault ACL ────────────────────────────
# Without this the CSI driver's traffic to Key Vault is firewalled off.
section "Resolving AKS egress IP..."
AKS_EGRESS_IP=""
for _ in $(seq 1 12); do
  AKS_EGRESS_IP=$(az aks show \
      --resource-group "${AKS_RESOURCE_GROUP}" \
      --name "${AKS_CLUSTER_NAME}" \
      --query 'networkProfile.loadBalancerProfile.effectiveOutboundIPs[0].id' \
      -o tsv 2>/dev/null | xargs -I{} az network public-ip show --ids {} --query ipAddress -o tsv 2>/dev/null) \
    && [[ -n "${AKS_EGRESS_IP}" ]] && break
  sleep 10
done

if [[ -z "${AKS_EGRESS_IP}" ]]; then
  error "Could not resolve AKS egress IP — Key Vault ACL will not permit CSI driver access"
  error "Re-run 'task infra' once the AKS LoadBalancer has an outbound IP assigned"
  exit 1
fi

info "AKS egress IP: ${AKS_EGRESS_IP}"
KV_ALLOWED_IPS="[\"${DEPLOY_IP}/32\",\"${AKS_EGRESS_IP}/32\"]"

section "Re-applying Key Vault ACL with AKS egress IP..."
terraform -chdir="${TF_DIR}" apply \
  -var="tenant_id=${ARM_TENANT_ID}" \
  -var="anthropic_api_key=${ANTHROPIC_API_KEY}" \
  -var="key_vault_allowed_ips=${KV_ALLOWED_IPS}" \
  -auto-approve

# ── Write outputs back to .env ─────────────────────────────────────────────────
section "Updating .env with infrastructure outputs..."

update_env() {
  local key="$1" value="$2"
  if grep -q "^${key}=" "${ROOT_DIR}/.env"; then
    sed -i '' "s|^${key}=.*|${key}=${value}|" "${ROOT_DIR}/.env"
  else
    echo "${key}=${value}" >> "${ROOT_DIR}/.env"
  fi
}

update_env "AKS_CLUSTER_NAME"          "${AKS_CLUSTER_NAME}"
update_env "AKS_RESOURCE_GROUP"        "${AKS_RESOURCE_GROUP}"
update_env "POSTGRES_SERVER_FQDN"      "${POSTGRES_FQDN}"
update_env "POSTGRES_DATABASE"         "${POSTGRES_DB}"
update_env "KEY_VAULT_NAME"            "${KEY_VAULT_NAME}"
update_env "CODER_IDENTITY_CLIENT_ID"  "${CODER_IDENTITY_CLIENT_ID}"

# ── Fetch AKS credentials ──────────────────────────────────────────────────────
section "Fetching AKS credentials..."
az aks get-credentials \
  --resource-group "${AKS_RESOURCE_GROUP}" \
  --name "${AKS_CLUSTER_NAME}" \
  --admin \
  --overwrite-existing

info "AKS context '${AKS_CLUSTER_NAME}-admin' written to kubeconfig"

# ── Verify connectivity ────────────────────────────────────────────────────────
section "Verifying cluster connectivity..."
kubectl get nodes

echo ""
info "Core infrastructure is ready"
info "Run: task coder"
