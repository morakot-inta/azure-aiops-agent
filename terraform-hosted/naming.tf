locals {
  base    = "${var.company}-${var.project_name}-${var.environment}-${var.region_code}"
  compact = replace(local.base, "-", "")

  names = {
    resource_group     = "rg-${local.base}"
    foundry_account    = "aif-${local.base}"
    foundry_project    = "proj-${local.base}"
    model_deployment   = var.model_name
    container_registry = "cr${local.compact}" # ACR: alphanumeric only, 5-50 chars
    log_analytics      = "law-${local.base}"  # hosted-agent tracing, NOT the demo log source
    app_insights       = "appi-${local.base}"
  }

  name_limit_assertions = {
    container_registry = {
      condition = can(regex("^[a-zA-Z0-9]{5,50}$", local.names.container_registry))
      message   = "ACR name ${local.names.container_registry} must be 5-50 alphanumeric characters"
    }
  }

  common_tags = merge(var.tags, {
    company     = var.company
    project     = var.project_name
    environment = var.environment
    region      = var.region_code
  })
}
