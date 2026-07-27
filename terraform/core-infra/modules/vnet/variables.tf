variable "name" {
  description = "Name prefix for VNet resources"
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

variable "address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
}

variable "aks_subnet_cidr" {
  description = "CIDR block for the AKS node pool subnet"
  type        = string
}

variable "postgres_subnet_cidr" {
  description = "CIDR block for the dedicated PostgreSQL flexible server subnet"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
