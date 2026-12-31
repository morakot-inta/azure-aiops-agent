# Demo log seeder: a SEPARATE function app so the log source is solution-neutral.
# The OpenCode hosted-agent comparison solution queries the same LAW; nothing here
# depends on the Foundry/MCP side. Telemetry: own App Insights -> same demo workspace.
# Own Flex Consumption plan: the SKU allows only ONE function app per plan.

resource "azurerm_service_plan" "flex_demo" {
  name                = local.names.service_plan_demo
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = local.common_tags
}

resource "azurerm_storage_account" "demo" {
  name                     = local.names.storage_demo
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  shared_access_key_enabled       = true
  allow_nested_items_to_be_public = false

  lifecycle {
    precondition {
      condition     = can(regex("^[a-z0-9]{3,24}$", local.names.storage_demo))
      error_message = "storage account name ${local.names.storage_demo} must be 3-24 lowercase alphanumeric"
    }
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "demo_deployments" {
  name                  = local.names.storage_container
  storage_account_id    = azurerm_storage_account.demo.id
  container_access_type = "private"
}

resource "azurerm_function_app_flex_consumption" "demo" {
  name                = local.names.function_app_demo
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.flex_demo.id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.demo.primary_blob_endpoint}${azurerm_storage_container.demo_deployments.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.demo.primary_access_key

  runtime_name           = "node"
  runtime_version        = "24"
  maximum_instance_count = var.func_max_instances
  instance_memory_in_mb  = 2048
  https_only             = true

  site_config {}

  identity {
    type = "SystemAssigned"
  }

  app_settings = {
    AzureWebJobsStorage                   = azurerm_storage_account.demo.primary_connection_string
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.demo_seeder.connection_string
  }

  lifecycle {
    precondition {
      condition     = length(local.names.function_app_demo) <= 60
      error_message = "function app name ${local.names.function_app_demo} must be <= 60 characters"
    }
  }

  tags = local.common_tags
}
