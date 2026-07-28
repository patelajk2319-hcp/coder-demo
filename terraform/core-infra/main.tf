resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = local.common_tags
}

module "logs" {
  source = "./modules/logs"

  name                = "${local.name_prefix}-logs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  retention_days      = var.log_analytics_retention_days
  tags                = local.common_tags
}

module "vnet" {
  source = "./modules/vnet"

  name                 = "${local.name_prefix}-vnet"
  resource_group_name  = azurerm_resource_group.main.name
  location             = azurerm_resource_group.main.location
  address_space        = var.vnet_address_space
  aks_subnet_cidr      = var.aks_subnet_cidr
  postgres_subnet_cidr = var.postgres_subnet_cidr
  tags                 = local.common_tags
}

module "aks" {
  source = "./modules/aks"

  name                       = "${local.name_prefix}-aks"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  kubernetes_version         = var.kubernetes_version
  node_vm_size               = var.node_vm_size
  node_count                 = var.node_count
  min_node_count             = var.min_node_count
  max_node_count             = var.max_node_count
  aks_subnet_id              = module.vnet.aks_subnet_id
  service_cidr               = var.service_cidr
  dns_service_ip             = var.dns_service_ip
  log_analytics_workspace_id = module.logs.workspace_id
  tags                       = local.common_tags
}

# Required for the cloud-controller-manager to provision internal LoadBalancers.
resource "azurerm_role_assignment" "aks_network_contributor" {
  scope                = module.vnet.vnet_id
  role_definition_name = "Network Contributor"
  principal_id         = module.aks.cluster_identity_principal_id
}

module "key_vault" {
  source = "./modules/key-vault"

  name                = "${local.name_prefix}-kv"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tenant_id           = var.tenant_id
  aks_oidc_issuer_url = module.aks.oidc_issuer_url
  tags                = local.common_tags

  anthropic_api_key       = var.anthropic_api_key
  postgres_admin_password = var.postgres_admin_password

  # AKS egress IP: allows the CSI driver to reach Key Vault from the data plane.
  # Deploy machine IP: allows `terraform apply` and Azure Portal access from your workstation.
  allowed_ips = var.key_vault_allowed_ips

  depends_on = [module.aks]
}

module "postgresql" {
  source = "./modules/postgresql"

  name                = "${local.name_prefix}-postgres"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  admin_username      = var.postgres_admin_username
  admin_password      = var.postgres_admin_password
  sku_name            = var.postgres_sku
  postgres_version    = var.postgres_version
  storage_mb          = var.postgres_storage_mb
  delegated_subnet_id = module.vnet.postgres_subnet_id
  private_dns_zone_id = azurerm_private_dns_zone.postgres.id
  tags                = local.common_tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.postgres]
}

# ── Private DNS for PostgreSQL ─────────────────────────────────────────────────

resource "azurerm_private_dns_zone" "postgres" {
  name                = "privatelink.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "postgres" {
  name                  = "${local.name_prefix}-postgres-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.postgres.name
  virtual_network_id    = module.vnet.vnet_id
  registration_enabled  = false
  tags                  = local.common_tags
}
