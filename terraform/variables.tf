variable "subscription_id" {
  description = "Optional Azure Subscription ID. Leave null to read from ARM_SUBSCRIPTION_ID or Azure CLI context."
  type        = string
  default     = null
}

variable "project" {
  description = "Project/system name used as a resource naming prefix."
  type        = string
  default     = "apim-poc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}[a-z0-9]$", var.project))
    error_message = "project must be 3-20 lowercase alphanumeric/hyphen characters, starting with a letter and ending with alphanumeric."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "owner" {
  description = "Owner or team tag applied to all Azure resources."
  type        = string
  default     = "platform-team"
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "Central India"
}

variable "vnet_address_space" {
  description = "CIDR address space for the Virtual Network."
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "vm_subnet_address_prefixes" {
  description = "CIDR prefix(es) for the VM subnet."
  type        = list(string)
  default     = ["10.10.1.0/24"]
}

variable "vm_size" {
  description = "Low-cost burstable Azure VM size (e.g., Standard_B2ts_v2 or Standard_B1s)."
  type        = string
  default     = "Standard_B2ts_v2"

  validation {
    condition     = can(regex("^Standard_B", var.vm_size))
    error_message = "vm_size should use a cost-optimized burstable Standard_B* SKU for this PoC."
  }
}

variable "admin_username" {
  description = "Admin SSH username for the Linux Virtual Machine."
  type        = string
  default     = "azureuser"
}

variable "admin_ssh_public_key" {
  description = "SSH public key (ssh-rsa or ssh-ed25519) used to authenticate to the Linux VM."
  type        = string

  validation {
    condition     = can(regex("^(ssh-rsa|ssh-ed25519) ", var.admin_ssh_public_key))
    error_message = "admin_ssh_public_key must be a valid ssh-rsa or ssh-ed25519 public key."
  }
}

variable "allowed_ssh_cidr" {
  description = "Source CIDR allowed for inbound SSH (port 22). Restrict to your operator IP/32 in terraform.tfvars."
  type        = string
  default     = "0.0.0.0/0"
}

variable "allowed_api_cidr" {
  description = "Source CIDR allowed to reach the backend Node.js API port. APIM Consumption uses dynamic outbound IPs."
  type        = string
  default     = "0.0.0.0/0"
}

variable "api_port" {
  description = "TCP port where the backend Node.js API listens on the VM."
  type        = number
  default     = 3000

  validation {
    condition     = var.api_port >= 1 && var.api_port <= 65535
    error_message = "api_port must be between 1 and 65535."
  }
}

variable "apim_name" {
  description = "Globally unique Azure API Management service name. Defaults to <project>-<environment>-apim."
  type        = string
  default     = null
}

variable "apim_sku_name" {
  description = "Azure APIM SKU name and capacity (e.g., Consumption_0, BasicV2_1, Developer_1). Consumption_0 uses <rate-limit>; non-Consumption SKUs use IP-based <rate-limit-by-key>."
  type        = string
  default     = "Consumption_0"

  validation {
    condition     = can(regex("^(Consumption_0|(Developer|Basic|BasicV2|Standard|StandardV2|Premium|PremiumV2)_[1-9][0-9]*)$", var.apim_sku_name))
    error_message = "apim_sku_name must be Consumption_0 or <Tier>_<Capacity> (e.g., BasicV2_1, Developer_1)."
  }
}

variable "apim_publisher_name" {
  description = "Publisher organization name for Azure API Management."
  type        = string
  default     = "APIM Rate Limiting PoC"
}

variable "apim_publisher_email" {
  description = "Publisher contact email address for Azure API Management."
  type        = string
  default     = "platform@example.com"

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.apim_publisher_email))
    error_message = "apim_publisher_email must be a valid email address."
  }
}

variable "api_path" {
  description = "Relative URL path prefix for the API on the APIM gateway (empty exposes /health and /api/* at root)."
  type        = string
  default     = ""
}

variable "jwt_signing_key_base64" {
  description = "Base64-encoded HS256 symmetric signing key used by APIM <validate-jwt>."
  type        = string
  sensitive   = true

  validation {
    condition     = length(trimspace(var.jwt_signing_key_base64)) >= 32
    error_message = "jwt_signing_key_base64 must be at least 32 characters (256-bit base64-encoded secret recommended)."
  }
}

variable "jwt_issuer" {
  description = "Expected JWT issuer (iss claim) verified by APIM <validate-jwt>."
  type        = string
  default     = "https://apim-poc.local"
}

variable "jwt_audience" {
  description = "Expected JWT audience (aud claim) verified by APIM <validate-jwt>. Set empty string to disable audience check."
  type        = string
  default     = "apim-poc-api"
}

variable "rate_limit_calls" {
  description = "Maximum requests allowed per client IP per renewal period."
  type        = number
  default     = 5

  validation {
    condition     = var.rate_limit_calls >= 1
    error_message = "rate_limit_calls must be at least 1."
  }
}

variable "rate_limit_renewal_period" {
  description = "Rate-limit renewal window in seconds."
  type        = number
  default     = 10

  validation {
    condition     = var.rate_limit_renewal_period >= 1
    error_message = "rate_limit_renewal_period must be at least 1 second."
  }
}
