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
  description = "Azure region where compute resources are deployed."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the existing Resource Group for VM resources."
  type        = string
}

variable "subnet_id" {
  description = "Resource ID of the existing Subnet where the VM NIC will be attached."
  type        = string

  validation {
    condition     = length(trimspace(var.subnet_id)) > 0
    error_message = "subnet_id must be a non-empty subnet resource ID."
  }
}

variable "vm_size" {
  description = "Azure VM size for the Linux API host."
  type        = string
  default     = "Standard_B2ts_v2"
}

variable "admin_username" {
  description = "Administrator SSH username on the Linux VM."
  type        = string
  default     = "azureuser"
}

variable "admin_ssh_public_key" {
  description = "SSH public key (ssh-rsa or ssh-ed25519) for VM admin access."
  type        = string

  validation {
    condition     = can(regex("^(ssh-rsa|ssh-ed25519) ", var.admin_ssh_public_key))
    error_message = "admin_ssh_public_key must be a valid ssh-rsa or ssh-ed25519 public key."
  }
}

variable "tags" {
  description = "Common tags to apply to all resources in this module."
  type        = map(string)
  default     = {}
}
