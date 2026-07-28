# CLAUDE.md — Project Standards

## Scope
This repo owns the platform layer only: AKS, PostgreSQL, Key Vault, and the
Coder server. It never defines `coder_agent`/`coder_app`/templates or creates
workspaces — that belongs in `aks-vault-coder-workspace`. RBAC granted here
(e.g. the workspace-provisioner ClusterRole) is the platform's job since it's
a cluster security boundary, but *what* gets provisioned with it is not.

## Language
US English throughout all documentation, comments, and output strings.

## Shell Scripts
- Strict mode in every script: `set -euo pipefail`
- Source `scripts/lib/colors.sh` for all output (never raw `echo` with colour codes)
- Source `scripts/lib/cluster_context.sh` before any `kubectl` or `helm` invocation
- All scripts must be idempotent — safe to re-run without side effects
- Validate required environment variables at the top of each script using `: "${VAR:?message}"`

## Terraform
- Official providers only — never community forks
- Version constraints: `~>` for providers, `>= 1.5.0` for Terraform itself
- No heredocs for Kubernetes manifests — use `yamlencode()`
- One module per logical concern; no monolithic main.tf files
- All sensitive outputs marked `sensitive = true`

## Helm
- Official charts only, pinned to explicit versions — never `latest`
- All values externalised to `helm-chart/coder-stack/values/<component>/<component>.yaml`
- No inline `--set` flags in scripts for non-trivial values

## Taskfile
- Tasks must have a `desc:` field
- Tasks that call scripts pass through `.env` via the `dotenv` directive at file root
- Deployment order: `login` → `infra` → `coder` → `init`
- Cleanup order: `clean` (keep AKS running) or `nuke` (destroy everything)

## Deployment Workflow
Strict ordering must be followed:
1. `task login`  — authenticate to Azure
2. `task infra`  — deploy AKS cluster + Azure PostgreSQL Flexible Server via Terraform
3. `task coder`  — deploy Coder to AKS via Terraform (Helm release)
4. `task init`   — create admin user + write credentials to coder-init.json

## Governance Notes (for interview context)
- LLM API keys are stored as Kubernetes secrets in the `coder` namespace only
- They are never injected into workspace pod specs
- Workspace pods run in isolated namespaces: `coder-ws-<owner>-<workspace>`
- NetworkPolicy restricts workspace egress to an explicit allowlist

## Network Exposure
- Coder's service LoadBalancer is internal-only (VNet-private) — never expose it publicly
- Access from outside the VNet goes through `task port-forward` / `scripts/lib/port_forward.sh`
- `CODER_ACCESS_URL` is the internal LB IP, advertised to workspace agents — scripts outside the cluster must use the local port-forward, not this URL directly
- The AKS API server itself stays public so `kubectl`/`helm`/Terraform work from the deploy machine
