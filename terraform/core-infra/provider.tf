terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

# Auth is sourced from the environment automatically:
#   ARM_SUBSCRIPTION_ID, ARM_TENANT_ID — set in .env and exported by the deploy script.
provider "azurerm" {
  resource_provider_registrations = "none"

  features {}
}
