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

variable "secrets" {
  description = "Map of secret name → value to store in Key Vault"
  type        = map(string)
  sensitive   = true
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default     = {}
}
