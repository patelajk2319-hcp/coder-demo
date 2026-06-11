# Enterprise Architecture Whiteboard
## Platform Architect — 15–20 minutes

---

## Topic 1: Deployment Architecture

### Topology

```
┌──────────────────────────────────────────────────────────────────┐
│  Kubernetes Cluster  (k3d locally → EKS/GKE/AKS in production)  │
│                                                                  │
│  namespace: coder                   namespace: postgres          │
│  ┌──────────────────────┐           ┌───────────────────────┐    │
│  │ coderd (Deployment)  │           │ PostgreSQL             │    │
│  │ - stateless Go binary│           │ (single node demo;    │    │
│  │ - HPA-backed         │           │  managed HA in prod)  │    │
│  │ - chatd agent loop   │           └───────────────────────┘    │
│  └──────────┬───────────┘                                        │
│             │ API keys as K8s secrets (coder ns only)            │
│  ┌──────────▼──────────────────────────────────────────────┐     │
│  │  LLM Providers (Anthropic, Azure OAI, etc.)             │     │
│  └─────────────────────────────────────────────────────────┘     │
│                                                                  │
│  namespace: coder-ws-<owner>-<workspace>  (one per workspace)   │
│  ┌──────────────────────────────────────────────────────┐        │
│  │  workspace pod                                       │        │
│  │  - code-server (VS Code in browser)                  │        │
│  │  - coder-agent binary                                │        │
│  │  - user code on PVC                                  │        │
│  │  - NO LLM credentials                                │        │
│  │  - NetworkPolicy: egress whitelist only              │        │
│  └──────────────────────────────────────────────────────┘        │
│                                                                  │
│  namespace: ingress-nginx                                        │
│  LoadBalancer → port 8080 → coderd service                       │
└──────────────────────────────────────────────────────────────────┘
```

### Key decisions

**coderd:** Stateless Go binary. Horizontally scalable — add replicas, put them behind a load balancer. In production: 3+ replicas minimum, HPA on CPU/memory, dedicated node pool to isolate control plane from workspace workload noise.

**Database tier:** PostgreSQL is the single source of truth. For production: cloud-managed HA — RDS Multi-AZ (AWS), Cloud SQL with read replicas (GCP), Azure DB for PostgreSQL Flexible Server (zone-redundant HA). Migrations run at coderd startup — zero-downtime schema upgrades.

**Ingress and TLS:** NGINX ingress locally. In production: cloud provider managed load balancer (ALB, GLB, Azure Application Gateway) with TLS termination, cert-manager for automated cert rotation. WebSocket passthrough required for workspace terminal and IDE sessions.

**Namespace strategy:** `coder` — control plane only. `postgres` — database. `coder-ws-<owner>-<workspace>` — one namespace per workspace, enforcing hard isolation at the Kubernetes RBAC and NetworkPolicy level.

**Persistent volumes:** Home directory PVC per workspace survives stop/start cycles. Deleted only on workspace deletion. `local-path` in k3d demo; `gp3` (EKS) or `pd-ssd` (GKE) in production.

---

## Topic 2: Agentic Workload Architecture

### Diagram

```
CONTROL PLANE — namespace: coder
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  User / CI trigger                                          │
│       │                                                     │
│  ┌────▼──────────────────────────────────────────────────┐  │
│  │  chatd  (Coder Agents loop — runs in coderd process)  │  │
│  │  1. receives task prompt                              │  │
│  │  2. calls LLM provider API (key from K8s secret)      │  │
│  │  3. parses tool calls from model response             │  │
│  │  4. dispatches execution via workspace agent token    │  │
│  │  5. writes step-level audit record                    │  │
│  └──────────────────────────────┬────────────────────────┘  │
│                   agent token only (no LLM creds)           │
└───────────────────────────────────────────────────────────  │
                                  │
WORKSPACE — namespace: coder-ws-<owner>-<workspace>
┌─────────────────────────────────▼──────────────────────────┐
│  coder-agent                                               │
│  - file read / write                                       │
│  - bash execution                                          │
│  - git operations                                          │
│  - returns output to chatd                                 │
│                                                            │
│  NetworkPolicy: no outbound to LLM providers               │
└────────────────────────────────────────────────────────────┘
```

### Why the agent loop belongs on coderd

1. **Credential isolation** — LLM API key is a K8s secret scoped to the `coder` namespace. A compromised workspace gets source code, not AI credentials. Blast radius: one workspace.

2. **Audit lineage** — Every LLM prompt, response, and tool call is logged against the authorising user, workspace ID, and template version. The audit answer to "what did the agent do Tuesday at 2pm" is complete and tamper-evident.

3. **Lifecycle independence** — Agent tasks persist beyond workspace stop. Long-running background agents are not interrupted when a developer closes their laptop.

4. **Parallelism at scale** — 50 concurrent agent tasks = 50 isolated workspace namespaces, each with identical governance applied from one control plane. No per-workspace coordination overhead.

### Credential scoping

- LLM keys: K8s secret, `coder` namespace, mounted only into chatd
- Git credentials: short-lived tokens scoped per repo, injected per workspace
- Cloud credentials: IRSA (EKS) or Workload Identity (GKE) — minimum necessary permissions
- NetworkPolicy: explicit egress allowlist per workspace namespace

### Human-in-the-loop breakpoints

- **Approval gates** — template can require explicit human approval before agent commits or deploys
- **Live visibility** — every tool call is logged and visible in real time
- **Session termination** — admin can kill any running agent session from the AI Governance console with full audit record
- **Workspace freeze** — template can define conditions that pause agent execution and notify the owner

---

## Topic 3: Governance and Compliance

### RBAC model

```
Org Admin
  └── Template Admin    (create / update templates)
       └── Template User (provision workspaces from approved templates)
            └── Workspace Owner (start / stop own workspaces only)
```

Template access is role-gated — a developer cannot create a workspace from a template they are not assigned to. Groups sync from LDAP/OIDC.

### Audit logging strategy

- Every workspace lifecycle event written to PostgreSQL audit table
- Every agent session: model used, tokens consumed, tools invoked, files touched
- Retention configurable per template (30 / 90 / 365 days)
- **SIEM ingestion** — structured JSON events via Coder API endpoint. Two paths:
  1. Direct webhook to Splunk / Datadog / Elastic HTTP Event Collector
  2. CloudWatch / Cloud Logging → existing log pipeline → SIEM

### Policy-as-code

- Templates are Terraform — they live in Git, go through code review, have versions
- Template version promotion requires explicit publish; existing workspaces can be pinned or forced to upgrade
- Drift detection: Coder flags workspaces whose running state diverges from the template
- This is "infrastructure as code for developer infrastructure" — same auditability as production Terraform

### AI Governance: managed settings policy

- Platform team defines permitted AI tools, session retention, audit hook behaviour — developers cannot override these from inside the workspace
- **LLM gateway enforcement** — in high-compliance environments, route all LLM traffic through a proxy (LiteLLM, Azure AI Gateway); configure the endpoint once on the control plane and all agents comply automatically
- **Model allowlisting** — only approved model IDs can be invoked; prevents engineers pointing agents at unvetted models

### Cost and licence controls

- Workspace auto-stop on idle (configurable per template — e.g., 2 hours → pod terminates)
- Auto-start on first connection — sub-60-second resume from a warm PVC
- Per-workspace metadata labels map to cloud billing tags for chargeback

---

## Q&A Topics

### Scalability and Resiliency

- coderd is stateless — add replicas, put them behind the load balancer, HPA on CPU/memory
- Auto-stop economics: 60–70% compute savings versus always-on VDI; combine with cluster autoscaler so node count tracks active workspaces
- Node pool strategy: separate pools for control plane (on-demand) and workspaces (spot/preemptible — workspaces are resumable, making them safe candidates for interruption)
- Multi-region HA: deploy coderd in multiple regions, all pointing at a globally distributed database (AlloyDB, Aurora Global); WireGuard routes workspace access to nearest coderd

### Security in Kubernetes

- Pod security standards: `restricted` profile on workspace namespaces — no root, no privilege escalation, read-only root filesystem where feasible
- RBAC: each workspace namespace has its own service account with zero cluster-level permissions; workspace pods cannot reach the Kubernetes API
- Network policy: Calico or Cilium for CNI-level egress filtering per workspace namespace
- Image registry: templates reference images from internal registry only (Harbor, ECR, Artifact Registry); no `latest` tags in production templates; images pinned to digest
- Secrets management: External Secrets Operator pulling from Vault / AWS Secrets Manager / GCP Secret Manager — secrets never stored in Git or pod specs

### Networking and VDI Replacement

- **WireGuard peer-to-peer** — the workspace agent establishes an outbound WireGuard tunnel to coderd; zero inbound ports required on workspace pods; works through NAT and corporate firewalls
- **DERP relay fallback** — if direct P2P fails (strict firewall), traffic routes through a self-hosted DERP relay; same protocol as Tailscale
- **vs. VDI** — Traditional VDI: developer in Tokyo → corporate network → New Jersey datacenter → VM → video encode → stream back to Tokyo. Latency: 200–400ms + encoding overhead. Coder: workspace runs in Tokyo (nearest region), IDE either runs locally via remote-SSH or in-browser — no video encoding, no hairpin, sub-20ms to workspace

---

## Governance Gaps Observed During Setup

Raise these proactively — it demonstrates production judgment:

1. **PostgreSQL HA** — single node in this demo; production requires managed HA from day one
2. **TLS** — HTTP locally; production requires cert-manager and a corporate CA before any credentials touch the environment
3. **Secrets in values files** — DB credentials in Helm values; production uses External Secrets Operator pulling from a secrets manager
4. **Image scanning** — the base image should be pulled into an internal registry, scanned with Trivy/Snyk, and pinned to a digest
5. **Audit log durability** — PostgreSQL retention is the primary store in this demo; production streams events to SIEM before the retention window expires so the audit trail remains intact if the DB is compromised

> "I raise these not as blockers, but because a production deployment requires all five addressed. Each has a well-defined solution path, and I can walk through the implementation for any of them."
