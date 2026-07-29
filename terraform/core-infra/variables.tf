variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "uksouth"
}

variable "resource_group_name" {
  description = "Name of the Azure resource group"
  type        = string
  default     = "rg-coder-demo"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the AKS cluster"
  type        = string
  default     = "1.32.10"
}

variable "node_vm_size" {
  description = "VM size for the AKS system node pool"
  type        = string
  default     = "Standard_D2pds_v6"
}

variable "node_count" {
  description = "Initial node count for the system node pool"
  type        = number
  default     = 2
}

variable "min_node_count" {
  description = "Minimum node count for the system node pool autoscaler"
  type        = number
  default     = 1
}

variable "max_node_count" {
  description = "Maximum node count for the system node pool autoscaler"
  type        = number
  default     = 3
}

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "aks_subnet_cidr" {
  description = "CIDR block for the AKS node pool subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "postgres_subnet_cidr" {
  description = "CIDR block for the dedicated Azure PostgreSQL Flexible Server subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "service_cidr" {
  description = "CIDR for Kubernetes services"
  type        = string
  default     = "10.1.0.0/16"
}

variable "dns_service_ip" {
  description = "DNS service IP within the service CIDR"
  type        = string
  default     = "10.1.0.10"
}

variable "postgres_admin_username" {
  description = "PostgreSQL administrator username"
  type        = string
  default     = "pgadmin"
}

variable "postgres_admin_password" {
  description = "PostgreSQL administrator password"
  type        = string
  sensitive   = true
}

variable "anthropic_api_key" {
  description = "Anthropic API key — stored in Key Vault, never passed to Coder Terraform"
  type        = string
  sensitive   = true
}

variable "tenant_id" {
  description = "Azure AD tenant ID (used for Key Vault RBAC)"
  type        = string
}

variable "key_vault_allowed_ips" {
  description = "IP addresses (as /32 CIDRs) allowed to reach Key Vault — include your deploy machine and the AKS egress IP"
  type        = list(string)
  default     = []
}

variable "postgres_sku" {
  description = "SKU for the Azure PostgreSQL Flexible Server"
  type        = string
  default     = "B_Standard_B2ms"
}

variable "postgres_version" {
  description = "PostgreSQL major version"
  type        = string
  default     = "16"
}

variable "postgres_storage_mb" {
  description = "Storage size in MB for the PostgreSQL server"
  type        = number
  default     = 32768
}

variable "log_analytics_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    project     = "coder-demo"
    managed-by  = "terraform"
    environment = "demo"
  }
}
