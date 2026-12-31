# Shared with the prompt-agent PoC: the SAME MCP tool server (and behind it the same demo logs).
# Referenced read-only from the PoC resource group — deliberately NOT recreated here, so both
# solutions answer from identical tooling and identical log rows (fair comparison).
# The mcp_extension system key is not exposed by Terraform; create_hosted_agent.py fetches it
# with `az functionapp keys list` and passes it to the container as MCP_KEY.
#
# azurerm_function_app is deprecated (removed in provider v5) but kept deliberately: the
# replacement azurerm_linux_function_app data source does not accept the Flex Consumption
# site kind. We pin ~> 4.81, so the deprecation is cosmetic; revisit when moving to v5.

data "azurerm_function_app" "mcp" {
  name                = var.poc_function_app_name
  resource_group_name = var.poc_resource_group_name
}
