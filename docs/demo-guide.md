# Business Demo Guide — Fortune 500 CTO
## Time: 15–20 minutes

---

## Opening Hook (2 min)

> "Before I show you anything, I want to ask you a question.
>
> Three months ago, how many of your engineers were running AI coding assistants? Now how many are? And where does that code run, who authorised it, and what did it touch?
>
> That gap — between adoption speed and governance readiness — is exactly why we're here today."

---

## Beat 1: The Problem (3 min)

> "The SDLC you built your organisation around is dissolving. It was designed around human handoffs: design to dev, dev to QA, QA to ops. AI erases those boundaries. Developers are running continuous agentic loops — an AI proposes code, tests it, iterates, sometimes commits — all within the same session, with no human in that loop.
>
> The risk is not that your developers are using AI. They are, and that is the right call. The risk is that the infrastructure governing that work has not kept up. API keys live in dotfiles on laptops. Agents touch production repos with no audit trail. Your security team cannot answer: who authorised that agent, what did it change, and which model did it use?
>
> That is a SOC 2 finding waiting to happen. That is the conversation your CISO does not want to have with the board."

---

## Beat 2: The Infrastructure Layer (10 min)

### 2a. Workspace Provisioning (2 min)

**Navigate to:** Templates → `claude-code-workspace` → Create Workspace

> "A developer provisions a workspace. Notice what they do not have to do: no environment setup, no dependency installation, no credential configuration. The workspace arrives fully configured — IDE, tooling, language runtime, internal repo — all defined in Terraform, owned by the platform team. The developer cannot override the template. The workspace is the governance boundary."

Key points:
- Show VS Code opening in-browser with the repo already cloned and ready
- "This replaces VDI. A developer anywhere in the world gets sub-20ms latency to their environment — no video encoding, no hairpin routing through a datacentre."
- "The template is Terraform. It lives in Git, goes through code review, has versions. This is infrastructure-as-code for your developer infrastructure."

### 2b. Coder Agents — AI in a governed environment (4 min)

**Run in terminal:**
```bash
coder task create --template claude-code-workspace \
  "Review the Terraform code in this repository. Identify security misconfigurations, missing best practices, and anything that would not meet enterprise production standards. Provide a prioritised list of findings."
```

Watch the sidebar — Claude is reading files, running analysis, producing a structured report.

Draw on whiteboard while it runs:

```
┌─────────────────────────────────────┐
│  CONTROL PLANE (coderd)             │
│  Agent loop ──► Anthropic API       │
│  API keys NEVER leave this layer    │
└─────────────┬───────────────────────┘
              │ agent token only
┌─────────────▼───────────────────────┐
│  WORKSPACE POD (isolated namespace) │
│  source code | no LLM credentials   │
│  NetworkPolicy: egress allowlist    │
└─────────────────────────────────────┘
```

> "The agent loop runs on the control plane. The API key never touches the workspace. If a workspace is compromised — leaked token, malicious dependency, rogue commit — the attacker gets source code. They do not get your AI provider credentials, and they cannot pivot to another developer's namespace. Blast radius: one workspace."

### 2c. Governance (2 min)

**Navigate to:** Admin → Audit Log

> "Every agent session is fully audited — who triggered it, which model was used, which files it read and wrote, every tool call it made, the exact timestamp. This is not application logging. This is a tamper-evident governance record."

Show a recent AI task event. Point out:
- User identity
- Model name
- Tools invoked
- Files touched

**Run in terminal:**
```bash
task audit-logs
cat data/audit-logs.json | jq '.logs[0]'
```

> "One API call exports this to your SIEM. Splunk, Datadog, Elastic — it does not matter. Your compliance team gets the evidence trail they need for SOC 2 Type II and ISO 27001 without asking engineers to manually document what the AI did."

**Navigate to:** Admin → AI → Managed Settings

> "Model allowlisting. Your CISO defines which models are permitted across the organisation. A developer cannot point an agent at an unapproved model — not because we ask them not to, but because the platform enforces it. One change here applies to every developer, every workspace, immediately."

**Show namespace isolation:**
```bash
kubectl get namespaces | grep coder-ws
```

> "Every workspace runs in its own Kubernetes namespace. NetworkPolicy enforces egress at the infrastructure level — not application logic. A workspace can only reach what the template permits."

### 2d. Reporting (2 min)

**Navigate to:** Admin → Users

> "Usage is visible at the user and team level. You can see who is using AI assistance, how frequently, and on which workspaces. This is the data your FinOps team needs for chargeback and the data your security team needs to identify outlier behaviour."

> "In a production deployment you map this to your existing billing tags — cost centre, team, project. AI usage becomes a line item you can attribute, cap, and report on — the same as any other cloud resource."

> "The question your board will ask is not 'are we using AI?' They are already asking 'are we governing it?' This is how you answer yes."

---

## Beat 3: The Outcome (2 min)

> "Developers move faster inside governed environments than they do with ungoverned local tools — zero setup time before first commit. Security gets the audit trail to answer what AI agents did in any given quarter. Platform teams manage one control plane for humans and agents — the same policies, the same visibility, the same governance.
>
> This is not a developer tool with governance bolted on. It is governance infrastructure that happens to be a great developer experience."

---

## Call to Action (2 min)

> "Here is what I propose as a next step: a 30-day lighthouse pilot. Pick your highest-velocity team — ten to twenty engineers. Deploy Coder in your VPC in week one, migrate two workspace types in week two, and by week four you have real data: time-to-first-commit, audit log completeness, governance posture.
>
> Success criteria: every AI-assisted commit is auditable end-to-end, and your CISO can pull a report on AI agent activity for any time window in under five minutes.
>
> Which team would this be for?"

---

## Objection Handling

**"We already have GitHub Codespaces."**
> "Codespaces is a great developer experience. It does not give you a governance control plane. You cannot write policy-as-code for workspace environments, you cannot audit agent sessions, and you cannot enforce which LLM models your engineers use. When your auditor asks what AI touched your codebase last quarter, Codespaces cannot answer that question. Coder can."

**"Our developers won't adopt another tool."**
> "They don't see a new tool. They see their IDE, already configured, with their repo already cloned. The Coder UI is just the provisioning surface — most developers interact with it once when they start their workspace."

**"This is more infrastructure to manage."**
> "It's a Helm chart on Kubernetes you already run. Operational overhead is lower than managing VDI seats — and the governance payoff is significantly higher. You are not adding infrastructure complexity; you are replacing unmanaged sprawl with a single control plane."

**"What about cost?"**
> "Workspace auto-stop means you pay only for active compute. We typically see 60–70% cost reduction versus always-on VDI. More importantly, you can now attribute and report on AI compute costs by team and project — which most organisations currently cannot do at all."

**"We need to be SOC 2 / ISO 27001 compliant."**
> "Coder's audit log is designed for exactly this. Every agent action is recorded with user identity, model, tools, and file-level detail. Your auditors get structured evidence rather than asking engineers to reconstruct what happened from memory. That is the difference between a control that exists on paper and one that is operationally enforced."

**"What if an AI agent does something it shouldn't?"**
> "Three answers. First, the NetworkPolicy restricts what the workspace can reach — the agent cannot exfiltrate data to an arbitrary endpoint. Second, every action is logged in real time — you see it as it happens, not after the fact. Third, any admin can terminate a running agent session from the governance console immediately, and that termination is itself audited. You have kill-switch capability with an evidence trail."
