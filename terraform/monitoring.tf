# Demo log source: the MCP function app's own App Insights lands in this workspace,
# so the PoC has real telemetry to query without touching any customer workspace.
# Point additional_log_workspace_ids at real workspaces when ready.

resource "azurerm_log_analytics_workspace" "demo" {
  name                = local.names.log_analytics
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "demo" {
  name                = local.names.app_insights
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.demo.id
  tags                = local.common_tags
}

# The seeder gets its own App Insights component in the SAME workspace, so demo
# workload traces are distinguishable from MCP-server telemetry by AppRoleName.
resource "azurerm_application_insights" "demo_seeder" {
  name                = local.names.app_insights_demo
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.demo.id
  tags                = local.common_tags
}
