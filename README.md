# Coder on AKS

Deploys the Coder platform on Azure Kubernetes Service: AKS, Azure Database for PostgreSQL, Key Vault, and the Coder server itself, with full audit logging. This is the one-time platform bootstrap — re-run `infra`/`coder` only for infra changes or version upgrades, not routinely.

Workspaces, agent templates, and AI task provisioning live in a separate repo: [aks-vault-coder-workspace](https://github.com/patelajk2319-hcp/aks-vault-coder-workspace).

## Prerequisites

### Azure Requirements
- Active Azure subscription
- Azure CLI authenticated (`task login` handles this)
- Contributor access to the subscription

### Required Tools (install via Homebrew)
```bash
brew install terraform azure-cli kubectl jq go-task coder
```

## Quick Start

### 1. Clone the Repository
```bash
git clone https://github.com/patelajk2319-hcp/coder-demo.git
cd coder-demo
```

### 2. Create `.env` File
```bash
cp .env.example .env
```

Fill in the required values:
```env
ARM_TENANT_ID=<your-azure-tenant-id>
ARM_SUBSCRIPTION_ID=<your-subscription-id>

CODER_ADMIN_PASSWORD=<your-secure-password>
TF_VAR_postgres_admin_password=<your-secure-password>
ANTHROPIC_API_KEY=<your-anthropic-key>
```

### 3. Deploy the Stack
```bash
task login  # Authenticate to Azure
task infra  # AKS cluster + Azure PostgreSQL + VNet + Log Analytics
task coder  # Coder Helm release
task init   # Create admin user, write credentials to coder-init.json
```

### 4. Access Coder

Coder's LoadBalancer is internal-only (VNet-private) — nothing about this stack is reachable from the public internet. Reach it via port-forward:

```bash
task port-forward   # forwards localhost:8080 -> Coder, foreground (Ctrl-C to stop)
```

Then open `http://localhost:8080` in a browser.

Run `task info` to see the internal access URL, admin credentials, and cluster state.

## Cleanup

```bash
# Reset Coder (keeps AKS + PostgreSQL running — re-deploy with task coder && task init)
task clean

# Destroy all Azure infrastructure including AKS and PostgreSQL
task nuke
```

## Available Commands

| Task | Description |
|------|-------------|
| `task login` | Authenticate to Azure |
| `task infra` | Deploy AKS + Azure PostgreSQL + VNet + Log Analytics |
| `task coder` | Deploy Coder Helm release to AKS |
| `task init` | Create Coder admin user and write credentials |
| `task clean` | Reset Coder to clean state (keeps AKS + PostgreSQL) |
| `task nuke` | Destroy all Azure infrastructure |
| `task status` | Check Coder pod status |
| `task pods` | List pods with node placement |
| `task ports` | Show Coder service and internal LoadBalancer IP |
| `task port-forward` | Forward Coder to localhost:8080 for browser/CLI access |
| `task nodes` | List AKS nodes |
| `task logs` | Stream Coder control plane logs |
| `task info` | Display connection info and credentials |
| `task audit-logs` | Export AI governance audit logs |
| `task ai-logs` | Export AI Bridge interception logs |

## Architecture

```
Azure Subscription
└── Resource Group: rg-coder-demo (UK South)
    ├── AKS Cluster (Premium, LTS) — public API server, private workloads
    │   └── coder namespace
    │       └── Coder (Helm, internal Azure LoadBalancer — VNet-private)
    ├── Azure PostgreSQL Flexible Server (private VNet only)
    ├── Virtual Network
    │   ├── AKS subnet        10.0.1.0/24
    │   └── PostgreSQL subnet  10.0.2.0/24
    └── Log Analytics Workspace (Container Insights)
```

- **Workspace isolation**: one namespace per workspace (`coder-ws-<owner>-<workspace>`) with NetworkPolicy egress allowlist
- **AI key handling**: Anthropic API key is stored in the `coder` namespace only — never injected into workspace pod environments
- **Credentials**: admin credentials and session token written to `coder-init.json` by `task init` (gitignored)

## Terraform Structure

```
terraform/
├── core-infra/          # AKS, VNet, PostgreSQL, Log Analytics
│   └── modules/
│       ├── aks/         # AKS cluster with OIDC + workload identity
│       ├── vnet/        # VNet with dedicated subnets
│       ├── postgresql/  # Azure PostgreSQL Flexible Server (private access)
│       └── logs/        # Log Analytics + Container Insights
└── coder/               # Coder Helm release (helm + kubernetes providers)
```
