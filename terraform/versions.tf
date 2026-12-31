# azure-aiops-agent — PoC: AI agent that answers questions from Azure Monitor logs
# Foundry (prompt agent) + MCP tool on Azure Functions + demo Log Analytics workspace
#
# Backend: an existing Azure Storage account for state (set it in envs/*.backend.hcl):
#   <state-resource-group> / <state-storage-account> / container "tfstate"
# State key is namespaced under this project: azure-aiops-agent/poc/terraform.tfstate
# Auth: use_azuread_auth = true -> deployer needs Storage Blob Data Contributor on the state account.
# Login first: az login --tenant <tenant-id>

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.81"
    }
  }

  backend "azurerm" {}
}

provider "azurerm" {
  tenant_id       = var.tenant_id
  subscription_id = var.subscription_id
  features {}
}
