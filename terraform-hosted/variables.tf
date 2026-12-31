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
  description = "Environment token. hosted = the hosted-agent comparison stack (own RG + state)."
  type        = string
  validation {
    condition     = contains(["prod", "nprd", "dev", "uat", "poc", "share", "hosted"], var.environment)
    error_message = "environment must be one of: prod, nprd, dev, uat, poc, share, hosted."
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

variable "model_name" {
  description = "Foundry model to deploy (deployment name = model name). Same model as the PoC for a fair comparison."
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
  description = "Hosted-agent tracing workspace retention."
  type        = number
  default     = 30
}

variable "foundry_project_role" {
  description = "Role for the PROJECT managed identity on the Foundry account (model inference via project endpoint). Renamed Azure AI User -> Foundry User."
  type        = string
  default     = "Foundry User"
}

variable "foundry_project_manager_role" {
  description = "Data-plane role for the deployer at PROJECT scope: create hosted agent versions + connections + role assignments. Renamed Azure AI Project Manager -> Foundry Project Manager."
  type        = string
  default     = "Foundry Project Manager"
}

variable "poc_resource_group_name" {
  description = "RG of the prompt-agent PoC whose MCP function server this solution reuses (shared tool endpoint)."
  type        = string
  default     = "rg-acme-aiops-poc-sea"
}

variable "poc_function_app_name" {
  description = "MCP function app of the PoC (shared tool endpoint; its key is fetched at agent-creation time)."
  type        = string
  default     = "func-acme-aiops-poc-sea"
}

variable "tags" {
  description = "Resource tags (lowercase snake keys)."
  type        = map(string)
}
