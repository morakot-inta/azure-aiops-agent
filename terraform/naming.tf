locals {
  base    = "${var.company}-${var.project_name}-${var.environment}-${var.region_code}"
  compact = replace(local.base, "-", "")

  names = {
    resource_group    = "rg-${local.base}"
    foundry_account   = "aif-${local.base}"
    foundry_project   = "proj-${local.base}"
    model_deployment  = var.model_name
    service_plan      = "plan-${local.base}"
    service_plan_demo = "plan-${local.base}-demo" # Flex Consumption allows ONE app per plan
    function_app      = "func-${local.base}"      # Flex hostname = <name>-<hash>.<region>-01.azurewebsites.net (see default_hostname); bare <name>.azurewebsites.net does not exist
    function_app_demo = "func-${local.base}-demo" # role token, not a uniqueness suffix
    storage           = "st${local.compact}${var.storage_suffix}"
    storage_demo      = "st${local.compact}${var.storage_suffix_demo}"
    storage_container = "deployments"
    log_analytics     = "law-${local.base}" # no suffix: unique within the resource group
    app_insights      = "appi-${local.base}"
    app_insights_demo = "appi-${local.base}-demo"
  }

  name_limit_assertions = {
    storage_account = {
      condition = can(regex("^[a-z0-9]{3,24}$", local.names.storage))
      message   = "storage account name ${local.names.storage} must be 3-24 lowercase alphanumeric"
    }
    function_app = {
      condition = length(local.names.function_app) <= 60
      message   = "function app name ${local.names.function_app} must be <= 60 characters"
    }
  }

  common_tags = merge(var.tags, {
    company     = var.company
    project     = var.project_name
    environment = var.environment
    region      = var.region_code
  })
}
