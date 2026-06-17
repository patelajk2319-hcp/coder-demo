#!/usr/bin/env bash
# Export Coder Premium connection logs to data/connection-logs.json.
# Tracks SSH, app, and port-forward sessions — complements the audit log,
# which only tracks resource mutations (workspace/template/user changes).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
OUTPUT_DIR="${ROOT_DIR}/data"
OUTPUT_FILE="${OUTPUT_DIR}/connection-logs.json"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/../lib/colors.sh"

# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a
# shellcheck source=scripts/lib/cluster_context.sh
source "${SCRIPT_DIR}/../lib/cluster_context.sh"

mkdir -p "${OUTPUT_DIR}"

INIT_FILE="${ROOT_DIR}/coder-init.json"
if [[ ! -f "${INIT_FILE}" ]]; then
  error "coder-init.json not found — run task bootstrap first"
  exit 1
fi

# Use the port-forward URL — CODER_ACCESS_URL is in-cluster DNS, unreachable locally.
LOCAL_URL=$(jq -r '.bootstrap_url' "${INIT_FILE}")

TOKEN=$(curl -sf -X POST "${LOCAL_URL}/api/v2/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"${CODER_ADMIN_EMAIL}\",\"password\":\"${CODER_ADMIN_PASSWORD}\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['session_token'])")

# Start a port-forward if one isn't already running.
if ! curl -sf "${LOCAL_URL}/healthz" &>/dev/null; then
  section "Starting port-forward on ${LOCAL_URL}..."
  kubectl port-forward svc/coder 18080:80 -n coder &>/dev/null &
  PF_PID=$!
  trap 'kill "${PF_PID}" 2>/dev/null' EXIT
  until curl -sf "${LOCAL_URL}/healthz" &>/dev/null; do sleep 1; done
fi

section "Fetching connection log from Coder API..."

curl -sf \
  -H "Coder-Session-Token: ${TOKEN}" \
  "${LOCAL_URL}/api/v2/connectionlog?limit=100&offset=0" \
  | jq '.' > "${OUTPUT_FILE}"

COUNT=$(jq '.count' "${OUTPUT_FILE}" 2>/dev/null || echo 0)
info "Exported ${COUNT} connection events to ${OUTPUT_FILE}"
