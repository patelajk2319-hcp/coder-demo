output "vault_uri" {
  description = "URI of the Key Vault (used by SecretProviderClass)"
  value       = azurerm_key_vault.main.vault_uri
}

output "vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "coder_identity_client_id" {
  description = "Client ID of the Coder workload identity (annotate the Kubernetes service account with this)"
  value       = azurerm_user_assigned_identity.coder.client_id
}

output "coder_identity_id" {
  description = "Resource ID of the Coder user-assigned managed identity"
  value       = azurerm_user_assigned_identity.coder.id
}
