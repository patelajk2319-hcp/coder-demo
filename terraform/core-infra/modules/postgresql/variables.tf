variable "name" {
  description = "Name of the PostgreSQL flexible server"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "admin_username" {
  description = "PostgreSQL administrator username"
  type        = string
}

variable "admin_password" {
  description = "PostgreSQL administrator password"
  type        = string
  sensitive   = true
}

variable "sku_name" {
  description = "SKU name for the PostgreSQL flexible server"
  type        = string
}

variable "postgres_version" {
  description = "PostgreSQL major version"
  type        = string
}

variable "storage_mb" {
  description = "Storage size in MB"
  type        = number
}

variable "delegated_subnet_id" {
  description = "Subnet ID for VNet integration (private access)"
  type        = string
}

variable "private_dns_zone_id" {
  description = "Private DNS zone ID for the PostgreSQL server"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
