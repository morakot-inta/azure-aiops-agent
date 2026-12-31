# Container image for the hosted agent (adapter + OpenCode harness, version pinned).
# Basic = cheapest fixed-cost tier; the only always-on bill in this stack (~USD 5/month).
# Hosted agents pull with the PROJECT managed identity (AcrPull in identity.tf), so admin stays off.
# The registry policy azureADAuthenticationAsArmPolicy must be enabled for Entra-token pulls;
# azurerm 4.81 has no argument for it — scripts/build-hosted-image.sh sets it via
# `az acr config authentication-as-arm update --status enabled` (idempotent).

resource "azurerm_container_registry" "agent" {
  name                          = local.names.container_registry
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  sku                           = "Basic"
  admin_enabled                 = false
  public_network_access_enabled = true # PoC; projects created after 2026-06-25 also support private registries

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}
