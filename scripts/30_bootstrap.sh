#!/usr/bin/env bash
# Bootstrap Coder: create admin user, write credentials to coder-init.json, apply license.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"

if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  error ".env not found"
  exit 1
fi
# shellcheck source=/dev/null
set -a; source "${ROOT_DIR}/.env"; set +a

: "${CODER_ACCESS_URL:?CODER_ACCESS_URL must be set in .env — run task coder first}"
: "${CODER_ADMIN_EMAIL:?CODER_ADMIN_EMAIL must be set in .env}"
: "${CODER_ADMIN_PASSWORD:?CODER_ADMIN_PASSWORD must be set in .env}"

if ! command -v coder &>/dev/null; then
  section "Installing Coder CLI..."
  brew install coder/coder/coder
fi

# ── Wait for Coder to be reachable ────────────────────────────────────────────
section "Waiting for Coder at ${CODER_ACCESS_URL}..."
until curl -sf "${CODER_ACCESS_URL}/healthz" &>/dev/null; do sleep 2; done
info "Coder reachable"

# ── Create admin user (first-time only) ───────────────────────────────────────
section "Creating Coder admin user..."

HAS_FIRST_USER=$(curl -sf "${CODER_ACCESS_URL}/api/v2/users/first" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('has_first_user', True))" 2>/dev/null \
  || echo "true")

if [[ "${HAS_FIRST_USER}" == "false" ]]; then
  CODER_URL="${CODER_ACCESS_URL}" coder login \
    --first-user-email    "${CODER_ADMIN_EMAIL}" \
    --first-user-password "${CODER_ADMIN_PASSWORD}" \
    --first-user-username "coderadmin" \
    --first-user-trial=false
  info "Admin user created"
else
  info "Admin user already exists — continuing"
fi

# ── Obtain session token ───────────────────────────────────────────────────────
section "Obtaining session token..."

TOKEN=$(curl -sf -X POST "${CODER_ACCESS_URL}/api/v2/users/login" \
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
  "admin_email": "${CODER_ADMIN_EMAIL}",
  "session_token": "${TOKEN}"
}
EOF
chmod 600 "${ROOT_DIR}/coder-init.json"
info "Credentials written to coder-init.json"

# ── Apply license ──────────────────────────────────────────────────────────────
LICENSE_FILE="${ROOT_DIR}/licence.lic"
if [[ -f "${LICENSE_FILE}" ]]; then
  section "Checking for an existing license..."
  EXISTING=$(curl -sf "${CODER_ACCESS_URL}/api/v2/licenses" \
    -H "Coder-Session-Token: ${TOKEN}" | jq 'length')
  if [[ "${EXISTING}" -gt 0 ]]; then
    info "License already active — skipping upload"
  else
    section "Uploading license..."
    curl -sf -X POST "${CODER_ACCESS_URL}/api/v2/licenses" \
      -H "Coder-Session-Token: ${TOKEN}" \
      -H "Content-Type: application/json" \
      -d "{\"license\":\"$(cat "${LICENSE_FILE}")\"}" >/dev/null
    info "License applied"
  fi
fi

echo ""
info "Bootstrap complete"
echo ""
echo -e "\033[0;32m  ┌──────────────────────────────────────────────────────────────┐\033[0m"
echo -e "\033[0;32m  │  Coder URL:   ${CODER_ACCESS_URL}\033[0m"
echo -e "\033[0;32m  │  Admin user:  ${CODER_ADMIN_EMAIL}\033[0m"
echo -e "\033[0;32m  └──────────────────────────────────────────────────────────────┘\033[0m"
echo ""
