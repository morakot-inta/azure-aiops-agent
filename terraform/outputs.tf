output "resource_group_name" {
  description = "Resource group holding every PoC resource."
  value       = azurerm_resource_group.main.name
}

output "foundry_project_endpoint" {
  description = "Foundry project endpoint for SDK / REST calls."
  value       = "https://${azurerm_cognitive_account.foundry.custom_subdomain_name}.services.ai.azure.com/api/projects/${azurerm_cognitive_account_project.main.name}"
}

output "model_deployment_name" {
  description = "Model deployment name used by the agent."
  value       = azurerm_cognitive_deployment.model.name
}

output "function_app_name" {
  description = "MCP function app name (for func publish / az keys list)."
  value       = azurerm_function_app_flex_consumption.mcp.name
}

output "mcp_server_url" {
  description = "Remote MCP endpoint the agent connects to."
  value       = "https://${azurerm_function_app_flex_consumption.mcp.default_hostname}/runtime/webhooks/mcp"
}

output "function_app_demo_name" {
  description = "Demo log seeder function app name (solution-neutral log source)."
  value       = azurerm_function_app_flex_consumption.demo.name
}

output "demo_logs_url" {
  description = "Seed endpoint: POST here (function key) to emit demo errors into the workspace."
  value       = "https://${azurerm_function_app_flex_consumption.demo.default_hostname}/api/demo-logs"
}

output "log_workspace_id" {
  description = "Demo Log Analytics workspace ID (customer ID for query API)."
  value       = azurerm_log_analytics_workspace.demo.workspace_id
}

output "log_workspace_resource_id" {
  description = "Demo Log Analytics workspace ARM resource ID."
  value       = azurerm_log_analytics_workspace.demo.id
}

output "app_insights_connection_string" {
  description = "App Insights connection string (demo telemetry source)."
  value       = azurerm_application_insights.demo.connection_string
  sensitive   = true
}
