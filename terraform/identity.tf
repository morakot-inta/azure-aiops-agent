# Least privilege:
# - function identity reads logs (Log Analytics Reader), nothing else
# - deployer gets the Foundry data-plane role so agent/create_agent.py can create agents
# The agent's own Entra identity is created at agent-creation time (data plane, not Terraform);
# it only needs to reach the MCP endpoint, which is key-auth in this PoC.

resource "azurerm_role_assignment" "func_log_reader_demo" {
  scope                = azurerm_log_analytics_workspace.demo.id
  role_definition_name = "Log Analytics Reader"
  principal_id         = azurerm_function_app_flex_consumption.mcp.identity[0].principal_id
}

resource "azurerm_role_assignment" "func_log_reader_extra" {
  for_each             = toset(var.additional_log_workspace_ids)
  scope                = each.value
  role_definition_name = "Log Analytics Reader"
  principal_id         = azurerm_function_app_flex_consumption.mcp.identity[0].principal_id
}

resource "azurerm_role_assignment" "deployer_foundry" {
  scope                = azurerm_cognitive_account.foundry.id
  role_definition_name = var.foundry_data_plane_role
  principal_id         = data.azurerm_client_config.current.object_id
}
