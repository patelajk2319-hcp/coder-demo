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

variable "key_vault_name" {
  description = "Name of the Azure Key Vault containing Coder secrets"
  type        = string
}

variable "key_vault_uri" {
  description = "URI of the Azure Key Vault (e.g. https://coder-demo-kv.vault.azure.net/)"
  type        = string
}

variable "coder_identity_client_id" {
  description = "Client ID of the Coder workload identity used to access Key Vault"
  type        = string
}

variable "coder_identity_id" {
  description = "Resource ID of the Coder user-assigned managed identity"
  type        = string
}
