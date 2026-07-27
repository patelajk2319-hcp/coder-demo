output "resource_group_name" {
  description = "Name of the Azure resource group"
  value       = azurerm_resource_group.main.name
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster"
  value       = module.aks.cluster_name
}

output "postgres_fqdn" {
  description = "Fully-qualified domain name of the PostgreSQL flexible server"
  value       = module.postgresql.fqdn
}

output "postgres_database_name" {
  description = "Name of the Coder application database"
  value       = module.postgresql.database_name
}

output "key_vault_name" {
  description = "Name of the Azure Key Vault"
  value       = module.key_vault.vault_name
}

output "key_vault_uri" {
  description = "URI of the Azure Key Vault"
  value       = module.key_vault.vault_uri
}

output "coder_identity_client_id" {
  description = "Client ID of the Coder workload identity"
  value       = module.key_vault.coder_identity_client_id
}

output "coder_identity_id" {
  description = "Resource ID of the Coder user-assigned managed identity"
  value       = module.key_vault.coder_identity_id
}
