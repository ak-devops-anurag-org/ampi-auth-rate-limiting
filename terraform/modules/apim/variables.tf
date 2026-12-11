variable "project" {
  description = "Project/system name, used as a naming prefix."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region where the API Management service is deployed."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the Resource Group for the API Management service."
  type        = string
}

variable "apim_name" {
  description = "Globally unique name for the Azure API Management service."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{0,48}[a-zA-Z0-9]$", var.apim_name))
    error_message = "apim_name must be 2-50 chars, start with a letter, end with alphanumeric, and contain only letters, numbers, and hyphens."
  }
}

variable "apim_sku_name" {
  description = "Azure APIM SKU name and capacity (e.g., Consumption_0, BasicV2_1, Developer_1). Note: Consumption_0 uses <rate-limit> because <rate-limit-by-key> requires non-Consumption SKUs."
  type        = string
  default     = "Consumption_0"

  validation {
    condition     = can(regex("^(Consumption_0|(Developer|Basic|BasicV2|Standard|StandardV2|Premium|PremiumV2)_[1-9][0-9]*)$", var.apim_sku_name))
    error_message = "apim_sku_name must be Consumption_0 or <Tier>_<Capacity> (e.g., BasicV2_1, Developer_1)."
  }
}

variable "publisher_name" {
  description = "Publisher organization name displayed by Azure APIM."
  type        = string
}

variable "publisher_email" {
  description = "Publisher contact email address for Azure APIM."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.publisher_email))
    error_message = "publisher_email must be a valid email address."
  }
}

variable "backend_service_url" {
  description = "Backend HTTP endpoint URL for the API (e.g., http://<vm_public_ip>:3000)."
  type        = string

  validation {
    condition     = can(regex("^https?://", var.backend_service_url))
    error_message = "backend_service_url must start with http:// or https://."
  }
}

variable "api_path" {
  description = "Relative URL path prefix for the API on the APIM gateway (empty string exposes operations at gateway root)."
  type        = string
  default     = ""
}

variable "jwt_signing_key_base64" {
  description = "Base64-encoded symmetric signing key (HS256) used by APIM validate-jwt policy."
  type        = string
  sensitive   = true

  validation {
    condition     = length(trimspace(var.jwt_signing_key_base64)) >= 32
    error_message = "jwt_signing_key_base64 must be at least 32 characters (256-bit base64-encoded secret recommended for HS256)."
  }
}

variable "jwt_issuer" {
  description = "Expected JWT issuer (iss claim) validated by APIM validate-jwt policy."
  type        = string
}

variable "jwt_audience" {
  description = "Expected JWT audience (aud claim) validated by APIM validate-jwt policy. Leave empty to skip audience check."
  type        = string
  default     = ""
}

variable "rate_limit_calls" {
  description = "Maximum number of calls allowed per client IP within rate_limit_renewal_period."
  type        = number
  default     = 5

  validation {
    condition     = var.rate_limit_calls >= 1
    error_message = "rate_limit_calls must be at least 1."
  }
}

variable "rate_limit_renewal_period" {
  description = "Rate-limit sliding/fixed renewal window in seconds."
  type        = number
  default     = 10

  validation {
    condition     = var.rate_limit_renewal_period >= 1
    error_message = "rate_limit_renewal_period must be at least 1 second."
  }
}

variable "tags" {
  description = "Common tags to apply to all resources in this module."
  type        = map(string)
  default     = {}
}
