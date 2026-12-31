variable "tenant_id" {
  description = "Entra tenant ID."
  type        = string
}

variable "subscription_id" {
  description = "Target subscription ID."
  type        = string
}

variable "company" {
  description = "Company short code."
  type        = string
  validation {
    condition     = can(regex("^[a-z]{2,10}$", var.company))
    error_message = "company must be 2-10 lowercase letters."
  }
}

variable "project_name" {
  description = "Project code, 1-5 lowercase alphanumeric, beginning with a letter."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,4}$", var.project_name))
    error_message = "project_name must be 1-5 lowercase alphanumeric characters, beginning with a letter."
  }
}

variable "environment" {
  description = "Environment token."
  type        = string
  validation {
    condition     = contains(["prod", "nprd", "dev", "uat", "poc", "share"], var.environment)
    error_message = "environment must be one of: prod, nprd, dev, uat, poc, share."
  }
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
}

variable "region_code" {
  description = "Short region code used in names (e.g. sea)."
  type        = string
  validation {
    condition     = can(regex("^[a-z]{2,5}$", var.region_code))
    error_message = "region_code must be 2-5 lowercase letters."
  }
}

variable "storage_suffix" {
  description = "Explicit suffix for the globally-unique storage account name (no random strings)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{1,6}$", var.storage_suffix))
    error_message = "storage_suffix must be 1-6 lowercase alphanumeric characters."
  }
}

variable "storage_suffix_demo" {
  description = "Explicit suffix for the demo seeder's globally-unique storage account name."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{1,6}$", var.storage_suffix_demo))
    error_message = "storage_suffix_demo must be 1-6 lowercase alphanumeric characters."
  }
}

variable "model_name" {
  description = "Foundry model to deploy (deployment name = model name)."
  type        = string
}

variable "model_version" {
  description = "Model version, e.g. 2025-04-14 for gpt-4.1."
  type        = string
}

variable "model_sku_name" {
  description = "Deployment SKU."
  type        = string
  default     = "GlobalStandard"
  validation {
    condition     = contains(["Standard", "GlobalStandard"], var.model_sku_name)
    error_message = "model_sku_name must be Standard or GlobalStandard."
  }
}

variable "model_capacity" {
  description = "Deployment capacity in thousands of tokens per minute."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "Demo Log Analytics workspace retention."
  type        = number
  default     = 30
}

variable "additional_log_workspace_ids" {
  description = "Optional real Log Analytics workspace resource IDs the MCP tool may also read (Log Analytics Reader is granted per workspace)."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for id in var.additional_log_workspace_ids : can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.OperationalInsights/workspaces/[^/]+$", id))])
    error_message = "Each entry must be a full Microsoft.OperationalInsights/workspaces resource ID."
  }
}

variable "foundry_data_plane_role" {
  description = "Data-plane role for the deployer on the Foundry account (needed to create agents via SDK). Built-in role was renamed Azure AI User -> Foundry User; if the old name fails in this tenant, set the new one in tfvars."
  type        = string
  default     = "Azure AI User"
}

variable "func_max_instances" {
  description = "Flex Consumption maximum instance count (cost cap for the PoC)."
  type        = number
  default     = 5
}

variable "tags" {
  description = "Resource tags (lowercase snake keys)."
  type        = map(string)
}
