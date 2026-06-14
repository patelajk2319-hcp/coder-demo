#!/usr/bin/env bash
# Create a k3d Kubernetes cluster for the Coder demo environment.
# Writes KUBECONFIG_CONTEXT back to .env on success.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

# ── Load environment ───────────────────────────────────────────────────────────
if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found — copy .env.example to .env and fill in values"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${CLUSTER_NAME:?CLUSTER_NAME must be set in .env}"
: "${CLUSTER_AGENTS:?CLUSTER_AGENTS must be set in .env}"

# ── Install dependencies ───────────────────────────────────────────────────────
section "Checking dependencies..."

for tool in k3d helm; do
  if ! command -v "${tool}" &>/dev/null; then
    info "Installing ${tool} via brew..."
    brew install "${tool}"
  else
    info "${tool}: $(${tool} version --short 2>/dev/null | head -1 || echo ok)"
  fi
done

# ── Create cluster ─────────────────────────────────────────────────────────────
section "Creating k3d cluster '${CLUSTER_NAME}'..."

if k3d cluster list 2>/dev/null | grep -q "^${CLUSTER_NAME}"; then
  warn "Cluster '${CLUSTER_NAME}' already exists — skipping creation"
else
  k3d cluster create "${CLUSTER_NAME}" \
    --port "8080:80@loadbalancer" \
    --port "8443:443@loadbalancer" \
    --agents "${CLUSTER_AGENTS}" \
    --k3s-arg "--disable=traefik@server:0" \
    --wait

  info "Cluster created"
fi

# ── Update kubeconfig ──────────────────────────────────────────────────────────
k3d kubeconfig merge "${CLUSTER_NAME}" --kubeconfig-switch-context
CONTEXT="k3d-${CLUSTER_NAME}"
info "kubectl context: ${CONTEXT}"

# ── Write context back to .env ─────────────────────────────────────────────────
if grep -q "^KUBECONFIG_CONTEXT=" "${ROOT_DIR}/.env"; then
  sed -i '' "s|^KUBECONFIG_CONTEXT=.*|KUBECONFIG_CONTEXT=${CONTEXT}|" "${ROOT_DIR}/.env"
else
  echo "KUBECONFIG_CONTEXT=${CONTEXT}" >> "${ROOT_DIR}/.env"
fi

# ── Install NGINX ingress controller ──────────────────────────────────────────
section "Installing NGINX ingress controller..."

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx --force-update >/dev/null

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.service.type=LoadBalancer \
  --wait \
  --timeout 3m

info "NGINX ingress ready"

# ── Done ───────────────────────────────────────────────────────────────────────
echo ""
info "Cluster '${CLUSTER_NAME}' is ready"
info "Run: task infra"
