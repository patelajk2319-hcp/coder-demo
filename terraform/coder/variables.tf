variable "kubeconfig_context" {
  description = "kubectl context name written by 10_deploy_core_infra.sh (e.g. coder-demo-aks-admin)"
  type        = string
}

variable "coder_access_url" {
  description = "Public URL at which Coder is reachable (used by workspace agents)"
  type        = string
}

variable "coder_version" {
  description = "Coder Helm chart version to deploy"
  type        = string
  default     = "2.33.6"
}

variable "postgres_connection_url" {
  description = "PostgreSQL connection URL for Coder (postgresql://user:pass@host/db?sslmode=require)"
  type        = string
  sensitive   = true
}

variable "anthropic_api_key" {
  description = "Anthropic API key for Coder AI features"
  type        = string
  sensitive   = true
}
