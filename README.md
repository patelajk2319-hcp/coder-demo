# Coder on AKS

Deploy Coder on Azure Kubernetes Service with Azure Database for PostgreSQL, governed AI agent workspaces, and full audit logging.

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
task login   # Authenticate to Azure
task init    # Deploy everything: AKS + PostgreSQL + Coder + bootstrap
```

Or step by step:
```bash
task login
task infra      # AKS cluster + Azure PostgreSQL + VNet + Log Analytics
task coder      # Coder Helm release
task bootstrap  # Create admin user, write credentials to coder-init.json
```

### 4. Access Coder

Coder is exposed via a stable Azure DNS hostname:

```
http://coder-demo.uksouth.cloudapp.azure.com
```

Run `task info` to see the URL, admin credentials, and cluster state.

## Cleanup

```bash
# Reset Coder (keeps AKS + PostgreSQL running — re-deploy with task coder && task bootstrap)
task clean

# Destroy all Azure infrastructure including AKS and PostgreSQL
task nuke
```

## Available Commands

| Task | Description |
|------|-------------|
| `task login` | Authenticate to Azure |
| `task init` | Full deployment: infra + coder + bootstrap |
| `task infra` | Deploy AKS + Azure PostgreSQL + VNet + Log Analytics |
| `task coder` | Deploy Coder Helm release to AKS |
| `task bootstrap` | Create Coder admin user and write credentials |
| `task clean` | Reset Coder to clean state (keeps AKS + PostgreSQL) |
| `task nuke` | Destroy all Azure infrastructure |
| `task status` | Check Coder pod status |
| `task pods` | List pods with node placement |
| `task ports` | Show Coder service and LoadBalancer IP |
| `task nodes` | List AKS nodes |
| `task logs` | Stream Coder control plane logs |
| `task info` | Display connection info and credentials |
| `task audit-logs` | Export AI governance audit logs |
| `task ai-logs` | Export AI Bridge interception logs |

## Architecture

```
Azure Subscription
└── Resource Group: rg-coder-demo (UK South)
    ├── AKS Cluster (Premium, LTS)
    │   └── coder namespace
    │       └── Coder (Helm, Azure LoadBalancer)
    ├── Azure PostgreSQL Flexible Server (private VNet only)
    ├── Virtual Network
    │   ├── AKS subnet        10.0.1.0/24
    │   └── PostgreSQL subnet  10.0.2.0/24
    └── Log Analytics Workspace (Container Insights)
```

- **Workspace isolation**: one namespace per workspace (`coder-ws-<owner>-<workspace>`) with NetworkPolicy egress allowlist
- **AI key handling**: Anthropic API key is stored in the `coder` namespace only — never injected into workspace pod environments
- **Credentials**: admin credentials and session token written to `coder-init.json` after bootstrap (gitignored)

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
