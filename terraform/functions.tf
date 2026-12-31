# MCP server hosting: Flex Consumption function app (Node 24), system-assigned identity.
# The agent reaches it at https://<default_hostname>/runtime/webhooks/mcp with the mcp_extension system key
# (Flex Consumption default_hostname = <name>-<hash>.<region>-01.azurewebsites.net, NOT <name>.azurewebsites.net).
# The key only exists after the MCP function code is deployed (see scripts/deploy-function.sh).

resource "azurerm_storage_account" "func" {
  name                     = local.names.storage
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  # PoC uses connection-string auth for host + deployment storage (simplest on Flex Consumption).
  # Hardening path: storage_authentication_type = SystemAssignedIdentity + Storage Blob Data Owner.
  shared_access_key_enabled       = true
  allow_nested_items_to_be_public = false

  lifecycle {
    precondition {
      condition     = local.name_limit_assertions.storage_account.condition
      error_message = local.name_limit_assertions.storage_account.message
    }
  }

  tags = local.common_tags
}

resource "azurerm_storage_container" "deployments" {
  name                  = local.names.storage_container
  storage_account_id    = azurerm_storage_account.func.id
  container_access_type = "private"
}

resource "azurerm_service_plan" "flex" {
  name                = local.names.service_plan
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = local.common_tags
}

resource "azurerm_function_app_flex_consumption" "mcp" {
  name                = local.names.function_app
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.flex.id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.func.primary_blob_endpoint}${azurerm_storage_container.deployments.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.func.primary_access_key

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
    AzureWebJobsStorage                   = azurerm_storage_account.func.primary_connection_string
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.demo.connection_string
    LOG_WORKSPACE_ID                      = azurerm_log_analytics_workspace.demo.workspace_id
    LOG_WORKSPACE_RESOURCE_ID             = azurerm_log_analytics_workspace.demo.id
  }

  lifecycle {
    precondition {
      condition     = local.name_limit_assertions.function_app.condition
      error_message = local.name_limit_assertions.function_app.message
    }
  }

  tags = local.common_tags
}
