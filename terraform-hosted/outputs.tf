output "resource_group_name" {
  description = "Resource group holding every hosted-agent resource (make destroy ENV=hosted removes it all)."
  value       = azurerm_resource_group.main.name
}

output "foundry_account_id" {
  description = "ARM id of the Foundry account (scope for the agent identity's OpenAI User role)."
  value       = azurerm_cognitive_account.foundry.id
}

output "foundry_project_id" {
  description = "ARM id of the Foundry project (scope for caller Foundry Agent Consumer role)."
  value       = azurerm_cognitive_account_project.main.id
}

output "foundry_project_endpoint" {
  description = "Foundry project endpoint for SDK / REST calls."
  value       = "https://${azurerm_cognitive_account.foundry.custom_subdomain_name}.services.ai.azure.com/api/projects/${azurerm_cognitive_account_project.main.name}"
}

output "model_deployment_name" {
  description = "Model deployment name the harness calls (same model as the PoC)."
  value       = azurerm_cognitive_deployment.model.name
}

output "model_openai_base_url" {
  description = "Account-level OpenAI-compatible v1 endpoint the OpenCode provider points at (Entra agent identity, no API key)."
  value       = "https://${azurerm_cognitive_account.foundry.custom_subdomain_name}.openai.azure.com/openai/v1"
}

output "container_registry_name" {
  description = "ACR name (az acr build / az acr config authentication-as-arm)."
  value       = azurerm_container_registry.agent.name
}

output "container_registry_login_server" {
  description = "ACR login server = image prefix."
  value       = azurerm_container_registry.agent.login_server
}

output "agent_image_repository" {
  description = "Repository the build script pushes the hosted-agent image to."
  value       = "log-agent-hosted"
}

output "mcp_server_url" {
  description = "Shared MCP endpoint (PoC function app) the harness connects to as a remote MCP server."
  value       = "https://${data.azurerm_function_app.mcp.default_hostname}/runtime/webhooks/mcp"
}

output "log_workspace_id" {
  description = "Hosted-agent TRACING workspace ID (not the demo log source)."
  value       = azurerm_log_analytics_workspace.tracing.workspace_id
}

output "app_insights_app_id" {
  description = "App Insights app id for the project connection (create_hosted_agent.py)."
  value       = azurerm_application_insights.tracing.app_id
}

output "app_insights_connection_string" {
  description = "App Insights connection string for the project tracing connection."
  value       = azurerm_application_insights.tracing.connection_string
  sensitive   = true
}
