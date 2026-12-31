# Microsoft Foundry (new experience): AIServices account with project management + project + model deployment.
# azurerm_ai_foundry / azurerm_ai_foundry_project are the legacy hub-based resources — do not use them here.
# custom_subdomain_name is required for Entra-authenticated Agent Service access.
# The hosted agent itself (container version + endpoint routing) is a DATA-PLANE object:
# agent/create_hosted_agent.py creates it after the image is pushed — Terraform stops at the infra.

resource "azurerm_cognitive_account" "foundry" {
  name                          = local.names.foundry_account
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  kind                          = "AIServices"
  sku_name                      = "S0"
  project_management_enabled    = true
  custom_subdomain_name         = local.names.foundry_account
  public_network_access_enabled = true # PoC: public access; harden with network_acls / private endpoints later
  local_auth_enabled            = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_cognitive_account_project" "main" {
  name                 = local.names.foundry_project
  cognitive_account_id = azurerm_cognitive_account.foundry.id
  location             = azurerm_resource_group.main.location
  display_name         = "log-agent-hosted"
  description          = "Comparison: hosted agent running the OpenCode harness against the same MCP tools + logs as the prompt-agent PoC"

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_cognitive_deployment" "model" {
  name                 = local.names.model_deployment
  cognitive_account_id = azurerm_cognitive_account.foundry.id

  model {
    format  = "OpenAI"
    name    = var.model_name
    version = var.model_version
  }

  sku {
    name     = var.model_sku_name
    capacity = var.model_capacity
  }
}
