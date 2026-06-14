locals {
  coder_namespace    = "coder"
  postgres_namespace = "postgres"

  postgres_connection_url = "postgresql://coder:${var.postgres_password}@coder-db-postgresql.${local.postgres_namespace}.svc.cluster.local:5432/coder?sslmode=disable"

  helm_values_root = abspath("${path.module}/../../helm-chart/coder-stack/values")
}

# ── Namespaces ─────────────────────────────────────────────────────────────────

resource "kubernetes_namespace" "coder" {
  metadata {
    name = local.coder_namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

resource "kubernetes_namespace" "postgres" {
  metadata {
    name = local.postgres_namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# ── Helm releases ──────────────────────────────────────────────────────────────

resource "helm_release" "postgresql" {
  name       = "coder-db"
  repository = "oci://registry-1.docker.io/bitnamicharts"
  chart      = "postgresql"
  version    = "18.7.3"
  namespace  = kubernetes_namespace.postgres.metadata[0].name

  values = [file("${local.helm_values_root}/postgresql/postgresql.yaml")]

  set_sensitive {
    name  = "auth.password"
    value = var.postgres_password
  }

  wait            = true
  timeout         = 300
  cleanup_on_fail = true
}

resource "helm_release" "coder" {
  name       = "coder"
  repository = "https://helm.coder.com/v2"
  chart      = "coder"
  version    = var.coder_version
  namespace  = kubernetes_namespace.coder.metadata[0].name

  # Static structural config (service, ingress, resources) from the values file.
  # Dynamic and sensitive env vars are injected via yamlencode so Helm list
  # merging is deterministic — avoids fragile positional index overrides.
  values = [
    file("${local.helm_values_root}/coder/coder.yaml"),
    yamlencode({
      coder = {
        env = [
          { name = "CODER_ACCESS_URL", value = var.coder_access_url },
          { name = "CODER_PG_CONNECTION_URL", value = local.postgres_connection_url },
          { name = "CODER_AUDIT_LOGGING", value = "true" },
          { name = "CODER_EXPERIMENTS", value = "ai-tasks" },
          { name = "CODER_TELEMETRY_ENABLE", value = "false" },
          { name = "CODER_SESSION_DURATION", value = "24h" },
          { name = "CODER_MAX_TOKEN_LIFETIME", value = "720h" },
          { name = "CODER_AIBRIDGE_ANTHROPIC_KEY", value = var.anthropic_api_key },
          { name = "CODER_EXTERNAL_AUTH_0_ID",            value = "github" },
          { name = "CODER_EXTERNAL_AUTH_0_TYPE",          value = "github" },
          { name = "CODER_EXTERNAL_AUTH_0_DISPLAY_NAME",  value = "GitHub" },
          { name = "CODER_EXTERNAL_AUTH_0_CLIENT_ID",     value = var.github_oauth_client_id },
          { name = "CODER_EXTERNAL_AUTH_0_CLIENT_SECRET", value = var.github_oauth_client_secret },
        ]
      }
    }),
  ]

  depends_on = [helm_release.postgresql]

  wait            = true
  timeout         = 300
  cleanup_on_fail = true
}
