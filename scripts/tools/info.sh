#!/usr/bin/env bash
# Display Coder access URL, admin credentials, and live cluster state.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${SCRIPT_DIR}/../lib/colors.sh"

set -a; source "${ROOT_DIR}/.env"; set +a
source "${SCRIPT_DIR}/../lib/cluster_context.sh"

INIT_FILE="${ROOT_DIR}/coder-init.json"

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  Coder Demo — Connection Info${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

if [[ -f "${INIT_FILE}" ]]; then
  ACCESS_URL=$(jq -r '.access_url'  "${INIT_FILE}")
  ADMIN_USER=$(jq -r '.admin_user'  "${INIT_FILE}")
  ADMIN_EMAIL=$(jq -r '.admin_email' "${INIT_FILE}")
  echo "  URL:        ${ACCESS_URL}"
  echo "  User:       ${ADMIN_USER}"
  echo "  Email:      ${ADMIN_EMAIL}"
  echo "  Password:   (see .env → CODER_ADMIN_PASSWORD)"
else
  warn "coder-init.json not found — run: task bootstrap"
fi

echo ""
section "Pods (coder namespace)"
kubectl get pods -n coder 2>/dev/null || warn "coder namespace not found"

echo ""
section "Pods (postgres namespace)"
kubectl get pods -n postgres 2>/dev/null || warn "postgres namespace not found"

echo ""
section "AI Governance — recent audit events (last 10)"
CODER_POD=$(kubectl get pod -n coder -l app.kubernetes.io/name=coder \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")

if [[ -n "${CODER_POD}" ]]; then
  kubectl exec -n coder "${CODER_POD}" -- \
    coder audit list --limit 10 2>/dev/null || warn "No audit events yet"
else
  warn "Coder pod not found"
fi

echo ""
