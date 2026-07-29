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
  rbac_authorization_enabled = true

  # Deny all public access by default; only explicitly listed IPs can reach the vault.
  # bypass = "AzureServices" allows workload identity / CSI driver traffic from AKS
  # without needing to allowlist every node — it uses Azure's internal service fabric.
  network_acls {
    bypass         = "AzureServices"
    default_action = "Deny"
    ip_rules       = var.allowed_ips
  }

  tags = var.tags
}

# ── Secrets ────────────────────────────────────────────────────────────────────
# Declared individually because Terraform does not allow for_each over sensitive maps.

resource "azurerm_key_vault_secret" "anthropic_api_key" {
  name         = "anthropic-api-key"
  value        = var.anthropic_api_key
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.terraform_admin]
}

resource "azurerm_key_vault_secret" "postgres_admin_password" {
  name         = "postgres-admin-password"
  value        = var.postgres_admin_password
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
  name                      = "coder-sa-federation"
  user_assigned_identity_id = azurerm_user_assigned_identity.coder.id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = var.aks_oidc_issuer_url
  subject                   = "system:serviceaccount:coder:coder"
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
