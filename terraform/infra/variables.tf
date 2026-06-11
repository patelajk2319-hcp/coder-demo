variable "kubeconfig_context" {
  description = "kubectl context for the k3d cluster (written to .env by 10_create_cluster.sh)"
  type        = string
  default     = "k3d-coder-demo"
}

variable "coder_access_url" {
  description = "Public URL at which Coder will be reachable"
  type        = string
  default     = "http://localhost:8080"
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

variable "postgres_password" {
  description = "PostgreSQL password for the coder user — set via POSTGRES_PASSWORD in .env"
  type        = string
  sensitive   = true
}
