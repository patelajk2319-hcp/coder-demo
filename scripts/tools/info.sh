#!/usr/bin/env bash
# Display Coder access URL, admin credentials, and live cluster state.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"

# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a
# shellcheck source=scripts/lib/cluster_context.sh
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
info "To export audit logs: task audit-logs"
echo ""
