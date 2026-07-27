variable "name" {
  description = "Name of the AKS cluster"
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

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
}

variable "node_vm_size" {
  description = "VM size for the system node pool"
  type        = string
}

variable "node_count" {
  description = "Initial node count"
  type        = number
}

variable "min_node_count" {
  description = "Minimum node count for autoscaler"
  type        = number
}

variable "max_node_count" {
  description = "Maximum node count for autoscaler"
  type        = number
}

variable "aks_subnet_id" {
  description = "Subnet ID for the node pool"
  type        = string
}

variable "service_cidr" {
  description = "CIDR for Kubernetes services"
  type        = string
}

variable "dns_service_ip" {
  description = "DNS service IP within service_cidr"
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID for Container Insights"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
