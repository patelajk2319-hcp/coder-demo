variable "name" {
  description = "Name of the Key Vault (must be globally unique, 3-24 chars)"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to deploy the Key Vault into"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "tenant_id" {
  description = "Azure AD tenant ID"
  type        = string
}

variable "aks_oidc_issuer_url" {
  description = "OIDC issuer URL of the AKS cluster (for workload identity federation)"
  type        = string
}

variable "anthropic_api_key" {
  description = "Anthropic API key to store in Key Vault"
  type        = string
  sensitive   = true
}

variable "postgres_admin_password" {
  description = "PostgreSQL admin password to store in Key Vault"
  type        = string
  sensitive   = true
}

variable "allowed_ips" {
  description = "IP addresses (CIDR or /32) permitted to reach Key Vault — e.g. your deploy machine and AKS egress IP"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
}
