# Least privilege per the hosted-agent permissions reference (concepts/hosted-agent-permissions):
# - project MI: Foundry User on the account (model inference), AcrPull on the registry (image pull),
#   Log Analytics Data Reader on the tracing workspace (evaluations)
# - deployer: Foundry Project Manager at project scope (create versions/connections/role assignments),
#   Container Registry Tasks Contributor + AcrPush on the registry (az acr build schedules a run,
#   then pushes; Tasks Contributor is the exact remote-build role for RBAC-mode registries)
# The AGENT identity (created with the first agent version, data plane) additionally needs
# Cognitive Services OpenAI User on the account for the harness's direct /openai/v1 calls —
# its principal id only exists after creation, so create_hosted_agent.py assigns that role via ARM.

resource "azurerm_role_assignment" "project_foundry_user" {
  scope                = azurerm_cognitive_account.foundry.id
  role_definition_name = var.foundry_project_role
  principal_id         = azurerm_cognitive_account_project.main.identity[0].principal_id
}

resource "azurerm_role_assignment" "project_acr_pull" {
  scope                = azurerm_container_registry.agent.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_cognitive_account_project.main.identity[0].principal_id
}

resource "azurerm_role_assignment" "project_log_reader" {
  scope                = azurerm_log_analytics_workspace.tracing.id
  role_definition_name = "Log Analytics Data Reader"
  principal_id         = azurerm_cognitive_account_project.main.identity[0].principal_id
}

resource "azurerm_role_assignment" "deployer_project_manager" {
  scope                = azurerm_cognitive_account_project.main.id
  role_definition_name = var.foundry_project_manager_role
  principal_id         = data.azurerm_client_config.current.object_id
}

# Tasks Contributor covers scheduleRun + listBuildSourceUploadUrl + runs (everything az acr build
# touches on an RBAC-mode registry); AcrPush covers the data-plane push. Both scoped to this registry only.
resource "azurerm_role_assignment" "deployer_acr_build" {
  scope                = azurerm_container_registry.agent.id
  role_definition_name = "Container Registry Tasks Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "deployer_acr_push" {
  scope                = azurerm_container_registry.agent.id
  role_definition_name = "AcrPush"
  principal_id         = data.azurerm_client_config.current.object_id
}
