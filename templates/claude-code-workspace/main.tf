terraform {
  required_version = ">= 1.5.0"

  required_providers {
    coder = {
      source  = "coder/coder"
      version = "~> 2.1"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
  }
}

# ── Workspace parameters ───────────────────────────────────────────────────────

data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

data "coder_parameter" "repo_url" {
  name         = "repo_url"
  display_name = "Git Repository"
  description  = "Repository to clone on workspace start"
  default      = "https://github.com/patelajk2319-hcp/aks-vault-stack"
  type         = "string"
  mutable      = true
}

data "coder_parameter" "instance_size" {
  name         = "instance_size"
  display_name = "Workspace Size"
  default      = "medium"
  type         = "string"
  mutable      = false

  option {
    name  = "Small  (1 CPU / 1 GB)"
    value = "small"
  }
  option {
    name  = "Medium (2 CPU / 2 GB)"
    value = "medium"
  }
  option {
    name  = "Large  (4 CPU / 4 GB)"
    value = "large"
  }
}

# ── Resource sizing ────────────────────────────────────────────────────────────

locals {
  sizes = {
    small  = { cpu_req = "500m", cpu_lim = "1", mem_req = "512Mi", mem_lim = "1Gi" }
    medium = { cpu_req = "1", cpu_lim = "2", mem_req = "1Gi", mem_lim = "2Gi" }
    large  = { cpu_req = "2", cpu_lim = "4", mem_req = "2Gi", mem_lim = "4Gi" }
  }
  size = local.sizes[data.coder_parameter.instance_size.value]

  workspace_namespace = "coder-ws-${lower(data.coder_workspace_owner.me.name)}-${lower(data.coder_workspace.me.name)}"
}

# ── Workspace namespace ────────────────────────────────────────────────────────

resource "kubernetes_namespace" "workspace" {
  metadata {
    name = local.workspace_namespace
    labels = {
      "coder.com/workspace-id"    = data.coder_workspace.me.id
      "coder.com/workspace-owner" = data.coder_workspace_owner.me.name
    }
  }
}

# ── Network policy — egress allowlist ─────────────────────────────────────────

resource "kubernetes_network_policy" "workspace_egress" {
  metadata {
    name      = "workspace-egress"
    namespace = kubernetes_namespace.workspace.metadata[0].name
  }

  spec {
    pod_selector {}
    policy_types = ["Egress"]

    egress {
      ports {
        port     = "53"
        protocol = "UDP"
      }
    }

    egress {
      ports {
        port     = "443"
        protocol = "TCP"
      }
    }

    egress {
      ports {
        port     = "80"
        protocol = "TCP"
      }
    }

    # k3s evaluates NetworkPolicy after DNAT — allow backend port 8080, not just service port 80.
    egress {
      ports {
        port     = "8080"
        protocol = "TCP"
      }
    }
  }
}

# ── Persistent home directory ──────────────────────────────────────────────────

resource "kubernetes_persistent_volume_claim" "home" {
  metadata {
    name      = "home"
    namespace = kubernetes_namespace.workspace.metadata[0].name
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "local-path"
    resources {
      requests = { storage = "10Gi" }
    }
  }

  wait_until_bound = false
}

# ── Coder workspace agent ──────────────────────────────────────────────────────

resource "coder_agent" "main" {
  arch = "amd64"
  os   = "linux"

  # Blocking: agent doesn't report ready until startup script exits.
  # Guarantees the AI agent CLI is installed before Coder dispatches the task prompt.
  startup_script_behavior = "blocking"

  startup_script = <<-EOT
    #!/bin/bash
    set -e

    # All tools install into $HOME/.local/bin which lives on the PVC —
    # so first boot installs everything, subsequent restarts skip straight through.
    mkdir -p "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"
    grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc" || \
      echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"

    # ── Node.js + AI agent CLI ────────────────────────────────────────────────
    # nvm is the only non-root Node.js install method available in this image.
    export NVM_DIR="$HOME/.nvm"
    if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
      curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
    fi
    # shellcheck source=/dev/null
    source "$NVM_DIR/nvm.sh"
    if ! command -v node &>/dev/null; then
      nvm install --lts --no-progress
    fi
    if ! command -v claude &>/dev/null; then
      npm install -g @anthropic-ai/claude-code@latest --quiet
    fi

    # ── Infrastructure toolchain ───────────────────────────────────────────────
    if ! command -v terraform &>/dev/null; then
      TF_VERSION="1.9.8"
      curl -fsSL "https://releases.hashicorp.com/terraform/$${TF_VERSION}/terraform_$${TF_VERSION}_linux_amd64.zip" \
        -o /tmp/tf.zip
      unzip -qo /tmp/tf.zip -d "$HOME/.local/bin"
      rm /tmp/tf.zip
    fi

    if ! command -v task &>/dev/null; then
      sh -c "$(curl -fsSL https://taskfile.dev/install.sh)" -- -d -b "$HOME/.local/bin" 2>/dev/null
    fi

    if ! command -v kubectl &>/dev/null; then
      K8S_VER=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
      curl -fsSL "https://dl.k8s.io/release/$${K8S_VER}/bin/linux/amd64/kubectl" \
        -o "$HOME/.local/bin/kubectl"
      chmod +x "$HOME/.local/bin/kubectl"
    fi

    if ! command -v helm &>/dev/null; then
      curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
        | HELM_INSTALL_DIR="$HOME/.local/bin" USE_SUDO=false bash 2>/dev/null
    fi

    if ! command -v az &>/dev/null; then
      pip3 install --user --quiet azure-cli 2>/dev/null || true
    fi

    # ── Clone repository ───────────────────────────────────────────────────────
    REPO_DIR="$HOME/$(basename "${data.coder_parameter.repo_url.value}" .git)"
    if [[ ! -d "$REPO_DIR" ]]; then
      git clone --depth=1 "${data.coder_parameter.repo_url.value}" "$REPO_DIR"
    fi

    # ── VS Code in browser ─────────────────────────────────────────────────────
    # Install to $HOME/.local so it persists on the PVC across restarts.
    if ! command -v code-server &>/dev/null; then
      curl -fsSL https://code-server.dev/install.sh \
        | sh -s -- --method=standalone --prefix="$HOME/.local" 2>&1 | tail -3
    fi

    code-server \
      --auth none \
      --port 13337 \
      --disable-telemetry \
      "$REPO_DIR" > /tmp/code-server.log 2>&1 &
  EOT

  metadata {
    display_name = "CPU"
    key          = "cpu_usage"
    script       = "coder stat cpu"
    interval     = 5
    timeout      = 5
  }

  metadata {
    display_name = "Memory"
    key          = "mem_usage"
    script       = "coder stat mem"
    interval     = 5
    timeout      = 5
  }

  metadata {
    display_name = "Disk"
    key          = "disk"
    script       = "coder stat disk --path $HOME"
    interval     = 60
    timeout      = 5
  }
}

# ── AI Task declaration ────────────────────────────────────────────────────────
# Marks this template as task-capable (required for coder task create).

resource "coder_ai_task" "main" {
  sidebar_app {
    id = coder_app.code_server.id
  }
}

# ── App shortcuts ──────────────────────────────────────────────────────────────

resource "coder_app" "code_server" {
  agent_id     = coder_agent.main.id
  slug         = "code-server"
  display_name = "VS Code"
  url          = "http://localhost:13337/?folder=/home/coder/${basename(trimsuffix(data.coder_parameter.repo_url.value, ".git"))}"
  icon         = "/icon/code.svg"
  subdomain    = false
  share        = "owner"

  healthcheck {
    url       = "http://localhost:13337/healthz"
    interval  = 5
    threshold = 6
  }
}

resource "coder_app" "terminal" {
  agent_id     = coder_agent.main.id
  slug         = "terminal"
  display_name = "Terminal"
  command      = "/bin/bash"
  icon         = "/icon/terminal.svg"
}

# ── Workspace pod ──────────────────────────────────────────────────────────────

resource "kubernetes_pod" "workspace" {
  count = data.coder_workspace.me.start_count

  metadata {
    name      = "coder-${lower(data.coder_workspace_owner.me.name)}-${lower(data.coder_workspace.me.name)}"
    namespace = kubernetes_namespace.workspace.metadata[0].name
    labels = {
      "app"                       = "coder-workspace"
      "coder.com/workspace-id"    = data.coder_workspace.me.id
      "coder.com/workspace-name"  = data.coder_workspace.me.name
      "coder.com/workspace-owner" = data.coder_workspace_owner.me.name
    }
    annotations = {
      "coder.com/workspace-id" = data.coder_workspace.me.id
    }
  }

  spec {
    security_context {
      run_as_user     = 1000
      run_as_non_root = true
      fs_group        = 1000
    }

    # Prevents lateral movement via the K8s API from a compromised workspace.
    automount_service_account_token = false

    container {
      name    = "workspace"
      image   = "codercom/enterprise-base:ubuntu"
      command = ["/bin/bash", "-c", coder_agent.main.init_script]

      env {
        name  = "CODER_AGENT_TOKEN"
        value = coder_agent.main.token
      }

      # API keys are never injected here — the agent loop (chatd) runs on coderd.

      resources {
        requests = {
          cpu    = local.size.cpu_req
          memory = local.size.mem_req
        }
        limits = {
          cpu    = local.size.cpu_lim
          memory = local.size.mem_lim
        }
      }

      volume_mount {
        mount_path = "/home/coder"
        name       = "home"
      }
    }

    volume {
      name = "home"
      persistent_volume_claim {
        claim_name = kubernetes_persistent_volume_claim.home.metadata[0].name
      }
    }
  }
}
