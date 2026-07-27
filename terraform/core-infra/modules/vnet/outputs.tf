output "vnet_id" {
  description = "Resource ID of the virtual network"
  value       = azurerm_virtual_network.main.id
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = azurerm_virtual_network.main.name
}

output "aks_subnet_id" {
  description = "Resource ID of the AKS node pool subnet"
  value       = azurerm_subnet.aks.id
}

output "aks_subnet_cidr" {
  description = "CIDR block of the AKS subnet"
  value       = azurerm_subnet.aks.address_prefixes[0]
}

output "postgres_subnet_id" {
  description = "Resource ID of the dedicated PostgreSQL subnet"
  value       = azurerm_subnet.postgres.id
}
