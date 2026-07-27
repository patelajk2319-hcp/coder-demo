data "azurerm_client_config" "current" {}

# ── Key Vault ──────────────────────────────────────────────────────────────────

resource "azurerm_key_vault" "main" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  tenant_id           = var.tenant_id
  sku_name            = "standard"

  # Soft-delete is mandatory; purge protection prevents accidental permanent loss.
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  # RBAC is the modern access model — no legacy access policies.
  enable_rbac_authorization = true

  tags = var.tags
}

# ── Secrets ────────────────────────────────────────────────────────────────────

resource "azurerm_key_vault_secret" "secrets" {
  for_each = var.secrets

  name         = each.key
  value        = each.value
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.terraform_admin]
}

# ── Workload identity — user-assigned managed identity for the Coder pod ───────

resource "azurerm_user_assigned_identity" "coder" {
  name                = "id-coder-keyvault"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# Federated credential: allows the Coder Kubernetes service account to exchange
# its projected token for an Azure access token (no client secret needed).
resource "azurerm_federated_identity_credential" "coder" {
  name                = "coder-sa-federation"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.coder.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.aks_oidc_issuer_url
  subject             = "system:serviceaccount:coder:coder"
}

# ── RBAC assignments ───────────────────────────────────────────────────────────

# Terraform deployer needs Secrets Officer to write secrets during apply.
resource "azurerm_role_assignment" "terraform_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Coder workload identity can only read secrets — least privilege.
resource "azurerm_role_assignment" "coder_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.coder.principal_id
}
