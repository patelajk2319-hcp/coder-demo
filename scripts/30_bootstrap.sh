#!/usr/bin/env bash
# Bootstrap Coder: create admin user and write credentials to coder-init.json.
# Uses a local port-forward so the Coder CLI can reach the in-cluster service.
# Writes credentials to coder-init.json 

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

# ── Load environment ───────────────────────────────────────────────────────────
if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${CODER_ACCESS_URL:?CODER_ACCESS_URL must be set in .env}"
: "${CODER_ADMIN_EMAIL:?CODER_ADMIN_EMAIL must be set in .env}"
: "${CODER_ADMIN_PASSWORD:?CODER_ADMIN_PASSWORD must be set in .env}"
: "${CODER_ADMIN_USER:?CODER_ADMIN_USER must be set in .env}"

# shellcheck source=scripts/lib/cluster_context.sh
source "${SCRIPT_DIR}/lib/cluster_context.sh"

# ── Install Coder CLI locally
if ! command -v coder &>/dev/null; then
  section "Installing Coder CLI..."
  brew install coder/coder/coder
fi

# ── Port-forward Coder service 
LOCAL_PORT=18080
section "Starting port-forward on localhost:${LOCAL_PORT}..."
kubectl port-forward svc/coder "${LOCAL_PORT}":80 -n coder &>/dev/null &
PF_PID=$!
# SC2064: single quotes defer expansion to trap fire time — PF_PID is in scope then.
trap 'kill "${PF_PID}" 2>/dev/null' EXIT

until curl -sf "http://127.0.0.1:${LOCAL_PORT}/healthz" &>/dev/null; do
  sleep 1
done
info "Coder reachable at http://127.0.0.1:${LOCAL_PORT}"

BOOTSTRAP_URL="http://127.0.0.1:${LOCAL_PORT}"

# ── Create admin user 
section "Creating Coder admin user..."

if coder login "${BOOTSTRAP_URL}" \
     --first-user-email    "${CODER_ADMIN_EMAIL}" \
     --first-user-password "${CODER_ADMIN_PASSWORD}" \
     --first-user-username "${CODER_ADMIN_USER}" \
     --first-user-trial    false 2>/dev/null; then
  info "Admin user '${CODER_ADMIN_USER}' created"
else
  warn "Admin user already exists — continuing"
fi

# ── Obtain a session token via REST API ────────────────────────────────────────
section "Obtaining session token..."

TOKEN=$(curl -sf -X POST "${BOOTSTRAP_URL}/api/v2/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"${CODER_ADMIN_EMAIL}\",\"password\":\"${CODER_ADMIN_PASSWORD}\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['session_token'])")

if [[ -z "${TOKEN}" ]]; then
  error "Failed to obtain session token — check admin credentials in .env"
  exit 1
fi

cat > "${ROOT_DIR}/coder-init.json" <<EOF
{
  "access_url": "${CODER_ACCESS_URL}",
  "bootstrap_url": "${BOOTSTRAP_URL}",
  "admin_user": "${CODER_ADMIN_USER}",
  "admin_email": "${CODER_ADMIN_EMAIL}",
  "session_token": "${TOKEN}"
}
EOF
chmod 600 "${ROOT_DIR}/coder-init.json"
info "Credentials written to coder-init.json"

# Ensure the CLI is authenticated for any subsequent steps (covers re-runs
# where --first-user-* is skipped because the admin already exists).
coder login "${BOOTSTRAP_URL}" --token "${TOKEN}" &>/dev/null

# ── Apply license 
LICENSE_FILE="${ROOT_DIR}/licence.lic"
if [[ -f "${LICENSE_FILE}" ]]; then
  section "Checking for an existing license..."
  EXISTING=$(coder licenses list -o json 2>/dev/null | jq 'length')
  if [[ "${EXISTING}" -gt 0 ]]; then
    info "License already active (${EXISTING} on file) — skipping upload"
  else
    section "Uploading license from licence.lic..."
    coder licenses add -f "${LICENSE_FILE}"
    info "License applied"
  fi
  coder licenses list
fi

echo ""
info "Bootstrap complete"


