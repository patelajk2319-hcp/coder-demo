# coder-demo

Deploy Coder on local Kubernetes (k3d) with a governed AI agent workspace template and task execution.

## Prerequisites

### System Requirements
- Docker Desktop running
- macOS (scripts use Homebrew)

### Required Tools (install via Homebrew)
```bash
brew install terraform
brew install kubectl
brew install jq
brew install go-task
```

> `k3d` and `helm` are installed automatically by `task cluster`.

### API Keys
- **Anthropic API key** — required for Coder Agents (AI task execution)

## Quick Start

### 1. Clone the Repository
```bash
git clone <repo-url>
cd coder-demo
```

### 2. Create `.env` File
```bash
cp .env.example .env
```

Fill in the required values:
```bash
CODER_ADMIN_PASSWORD=<your-password>
POSTGRES_PASSWORD=<your-password>
ANTHROPIC_API_KEY=<your-anthropic-key>
```

### 3. Deploy the Stack
```bash
# Create k3d cluster with NGINX ingress
task cluster

# Deploy PostgreSQL and Coder via Terraform
task infra

# Create admin user and push workspace template
task bootstrap
```

### 4. Access Coder
```bash
kubectl port-forward svc/coder 18080:80 -n coder
```

Then open **http://localhost:18080** — log in with the credentials from `.env`.

## Running the Demo

```bash
# Run an AI task (Coder Agents demo)
task demo
```

This provisions an isolated workspace, installs the AI agent CLI, runs the prompt, and streams the result — all within a governed namespace with a full audit trail.

To run a custom prompt:
```bash
coder task create --template claude-code-workspace "Your prompt here"
```

## Exporting Audit Logs

```bash
task audit-logs
```

Exports AI governance audit events to `data/audit-logs.json`. Demonstrates the SIEM integration point.

## Cleanup

```bash
# Remove Coder and PostgreSQL (keep k3d cluster)
task rm

# Destroy everything including the k3d cluster
task nuke
```

## Available Commands

```bash
task --list
```

## Architecture

- **k3d**: Kubernetes cluster running locally in Docker (k3s under the hood)
- **Coder**: Control plane deployed via Helm into the `coder` namespace
- **PostgreSQL**: Bitnami chart in the `postgres` namespace; managed HA in production
- **Workspace pods**: One namespace per workspace (`coder-ws-<owner>-<workspace>`) with NetworkPolicy egress allowlist
- **AI agent CLI**: Installed in the workspace via nvm + npm at startup; executes tasks dispatched by the Coder agent loop on the control plane

## Notes

- The Anthropic API key is configured at deploy time via Helm (`CODER_AIBRIDGE_ANTHROPIC_KEY`) and stored as a Kubernetes secret in the `coder` namespace — it is never injected into workspace pod environments
- Admin credentials and session token are written to `coder-init.json` after `task bootstrap` (gitignored)
- Workspace auto-stop is not configured in this demo environment
