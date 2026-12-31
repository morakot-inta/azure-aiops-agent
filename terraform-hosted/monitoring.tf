# Hosted-agent TRACING only (quickstart prerequisite: App Insights connected to the project).
# This is NOT the demo log source: the logs the agent answers from stay in the PoC workspace
# (law-acme-aiops-poc-sea), reached through the shared MCP function server.
# The project->AppInsights connection is created by agent/create_hosted_agent.py (ARM PUT),
# same pattern as the PoC's CustomKeys MCP connection.

resource "azurerm_log_analytics_workspace" "tracing" {
  name                = local.names.log_analytics
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "tracing" {
  name                = local.names.app_insights
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.tracing.id
  tags                = local.common_tags
}
