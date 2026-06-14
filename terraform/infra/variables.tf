variable "kubeconfig_context" {
  description = "kubectl context for the k3d cluster (written to .env by 10_create_cluster.sh)"
  type        = string
  default     = "k3d-coder-demo"
}

variable "coder_access_url" {
  description = "In-cluster URL at which workspace pods reach the Coder control plane"
  type        = string
  default     = "http://coder.coder.svc.cluster.local"
}

variable "coder_version" {
  description = "Coder Helm chart version to deploy"
  type        = string
  default     = "2.33.6"
}

variable "anthropic_api_key" {
  description = "Anthropic API key for Coder AI features — set via ANTHROPIC_API_KEY in .env"
  type        = string
  sensitive   = true
}

variable "github_oauth_client_id" {
  description = "GitHub OAuth App client ID for external auth — set via GITHUB_OAUTH_CLIENT_ID in .env"
  type        = string
}

variable "github_oauth_client_secret" {
  description = "GitHub OAuth App client secret for external auth — set via GITHUB_OAUTH_CLIENT_SECRET in .env"
  type        = string
  sensitive   = true
}

variable "postgres_password" {
  description = "PostgreSQL password for the coder user — set via POSTGRES_PASSWORD in .env"
  type        = string
  sensitive   = true
}
