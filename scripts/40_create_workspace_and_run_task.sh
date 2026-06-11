#!/usr/bin/env bash
# Run a Coder AI task against the claude-code-workspace template.
# Creates a short-lived task workspace, runs the prompt with the AI agent, and
# streams the result. Starts a port-forward if one is not already running.
# Requires: task bootstrap must have been run (coder-init.json must exist).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=scripts/lib/colors.sh
source "${SCRIPT_DIR}/lib/colors.sh"
set -a; source "${ROOT_DIR}/.env"; set +a

: "${CODER_ADMIN_EMAIL:?CODER_ADMIN_EMAIL must be set in .env}"
: "${CODER_ADMIN_PASSWORD:?CODER_ADMIN_PASSWORD must be set in .env}"

LOCAL_PORT=18080
BASE="http://127.0.0.1:${LOCAL_PORT}"

# ── Ensure port-forward ────────────────────────────────────────────────────────
if ! curl -sf "${BASE}/healthz" &>/dev/null; then
  section "Starting port-forward on :${LOCAL_PORT}..."
  kubectl port-forward svc/coder "${LOCAL_PORT}":80 -n coder &>/dev/null &
  PF_PID=$!
  trap 'kill "${PF_PID}" 2>/dev/null' EXIT
  until curl -sf "${BASE}/healthz" &>/dev/null; do sleep 1; done
  info "Coder reachable at ${BASE}"
fi

# ── Authenticate Coder CLI ─────────────────────────────────────────────────────
section "Authenticating..."
TOKEN=$(curl -sf -X POST "${BASE}/api/v2/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"${CODER_ADMIN_EMAIL}\",\"password\":\"${CODER_ADMIN_PASSWORD}\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['session_token'])")

CODER_URL="${BASE}" coder login "${BASE}" --token "${TOKEN}" &>/dev/null
info "Authenticated as ${CODER_ADMIN_EMAIL}"

# ── Run AI task ────────────────────────────────────────────────────────────────
PROMPT="${1:-List the top-level directories in the home directory and show what language runtimes are installed.}"

section "Creating AI task..."
info "Template: claude-code-workspace"
info "Prompt:   ${PROMPT}"
echo ""

CODER_URL="${BASE}" coder task create \
  --template claude-code-workspace \
  "${PROMPT}"
