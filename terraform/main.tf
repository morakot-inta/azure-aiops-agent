data "azurerm_client_config" "current" {}

# The deployer laptop is signed in to several customer tenants — fail loudly on the wrong one.
check "tenant" {
  assert {
    condition     = data.azurerm_client_config.current.tenant_id == var.tenant_id
    error_message = "Wrong tenant (${data.azurerm_client_config.current.tenant_id}). Run: az login --tenant ${var.tenant_id}"
  }
}

resource "azurerm_resource_group" "main" {
  name     = local.names.resource_group
  location = var.location
  tags     = local.common_tags
}
