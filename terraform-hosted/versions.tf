# azure-aiops-agent — comparison solution: Foundry HOSTED agent (OpenCode harness in a container)
# Separate resource group + separate state from the prompt-agent PoC (terraform/):
#   rg-acme-aiops-hosted-sea  vs  rg-acme-aiops-poc-sea
# Shared with the PoC (referenced, NOT recreated): the MCP function server and the demo log
# workspace — both solutions must query the same logs for a fair comparison.
#
# Backend: same state storage, own key: azure-aiops-agent/hosted/terraform.tfstate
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
