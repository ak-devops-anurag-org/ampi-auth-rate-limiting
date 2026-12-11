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
  description = "Azure region where networking resources are deployed."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the existing Resource Group for networking resources."
  type        = string
}

variable "vnet_address_space" {
  description = "CIDR block(s) for the Virtual Network."
  type        = list(string)
}

variable "vm_subnet_name" {
  description = "Optional custom name for the VM subnet. Defaults to <project>-<environment>-vm-snet."
  type        = string
  default     = null
}

variable "vm_subnet_address_prefixes" {
  description = "CIDR block(s) for the VM subnet."
  type        = list(string)
}

variable "allowed_ssh_cidr" {
  description = "Source CIDR or Azure service tag allowed for inbound SSH (TCP 22)."
  type        = string
  default     = "0.0.0.0/0"
}

variable "allowed_api_cidr" {
  description = "Source CIDR or Azure service tag allowed for inbound Node.js API traffic."
  type        = string
  default     = "0.0.0.0/0"
}

variable "api_port" {
  description = "TCP port exposed by the backend Node.js API on the VM."
  type        = number
  default     = 3000

  validation {
    condition     = var.api_port >= 1 && var.api_port <= 65535
    error_message = "api_port must be between 1 and 65535."
  }
}

variable "tags" {
  description = "Common tags to apply to all resources in this module."
  type        = map(string)
  default     = {}
}
