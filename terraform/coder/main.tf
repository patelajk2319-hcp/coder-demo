locals {
  coder_namespace  = "coder"
  helm_values_root = abspath("${path.module}/../../helm-chart/coder-stack/values")
}

# ── Namespace ──────────────────────────────────────────────────────────────────

resource "kubernetes_namespace" "coder" {
  metadata {
    name = local.coder_namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# ── Coder Helm release ─────────────────────────────────────────────────────────

resource "helm_release" "coder" {
  name       = "coder"
  repository = "https://helm.coder.com/v2"
  chart      = "coder"
  version    = var.coder_version
  namespace  = kubernetes_namespace.coder.metadata[0].name

  values = [
    file("${local.helm_values_root}/coder/coder.yaml"),
    yamlencode({
      coder = {
        env = [
          { name = "CODER_ACCESS_URL", value = var.coder_access_url },
          { name = "CODER_PG_CONNECTION_URL", value = var.postgres_connection_url },
          { name = "CODER_AUDIT_LOGGING", value = "true" },
          { name = "CODER_EXPERIMENTS", value = "ai-tasks" },
          { name = "CODER_TELEMETRY_ENABLE", value = "true" },
          { name = "CODER_SESSION_DURATION", value = "720h" },
          { name = "CODER_MAX_TOKEN_LIFETIME", value = "876h" },
          { name = "CODER_DEFAULT_OAUTH_REFRESH_LIFETIME", value = "876h" },
          { name = "CODER_AIBRIDGE_ENABLED", value = "true" },
          { name = "CODER_AIBRIDGE_ANTHROPIC_KEY", value = var.anthropic_api_key },
        ]
      }
    }),
  ]

  wait            = true
  timeout         = 300
  cleanup_on_fail = true
}
